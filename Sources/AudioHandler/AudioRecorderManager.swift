import Foundation
#if os(iOS)
import AVFoundation
import Combine
#endif

#if os(iOS)
public enum RecordingState {
    case idle
    case recording
    case paused
    case stopped
}

@available(iOS 13.0, *)
public class AudioRecorderManager: NSObject, ObservableObject {
    @Published public var recordingState: RecordingState = .idle
    @Published public var duration: TimeInterval = 0
    @Published public var audioLevels: [Float] = []
    @Published public var currentAudioLevel: Float = 0.0
    
    private var audioRecorder: AVAudioRecorder?
    private var audioSession = AVAudioSession.sharedInstance()
    private var timer: Timer?
    private var levelTimer: Timer?
    private var recordingURL: URL?
    
    public var isRecording: Bool {
        recordingState == .recording
    }
    
    public var isPaused: Bool {
        recordingState == .paused
    }
    
    public var formattedDuration: String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    public override init() {
        super.init()
        setupAudioSession()
    }
    
    private func setupAudioSession() {
        do {
            print("AudioRecorderManager: Setting up audio session")
            try audioSession.setCategory(.playAndRecord, mode: .default)
            try audioSession.setActive(true)
            print("AudioRecorderManager: Audio session setup successful")
        } catch {
            print("AudioRecorderManager: Failed to setup audio session: \(error)")
        }
    }
    
    public func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            audioSession.requestRecordPermission { granted in
                print("AudioRecorderManager: Microphone permission granted: \(granted)")
                continuation.resume(returning: granted)
            }
        }
    }
    
    public func startRecording() {
        print("AudioRecorderManager: startRecording called")
        
        // Immediately set recording state to show UI updates
        recordingState = .recording
        
        Task {
            let hasPermission = await requestMicrophonePermission()
            guard hasPermission else {
                print("AudioRecorderManager: Microphone permission denied")
                await MainActor.run {
                    recordingState = .idle
                }
                return
            }
            
            await MainActor.run {
                print("AudioRecorderManager: Setting up recorder")
                setupRecorder()
                audioRecorder?.record()
                startTimers()
                print("AudioRecorderManager: Recording started")
            }
        }
    }
    
    public func pauseRecording() {
        audioRecorder?.pause()
        recordingState = .paused
        stopTimers()
    }
    
    public func resumeRecording() {
        audioRecorder?.record()
        recordingState = .recording
        startTimers()
    }
    
    public func stopRecording() {
        print("AudioRecorderManager: stopRecording called")
        audioRecorder?.stop()
        recordingState = .stopped
        stopTimers()
        print("AudioRecorderManager: Recording stopped, state: \(recordingState)")
    }
    
    public func cancelRecording() {
        audioRecorder?.stop()
        recordingState = .idle
        stopTimers()
        deleteCurrentRecording()
    }
    
    private func setupRecorder() {
        print("AudioRecorderManager: setupRecorder called")
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let audioFilename = documentsPath.appendingPathComponent("recording_\(Date().timeIntervalSince1970).m4a")
        recordingURL = audioFilename
        print("AudioRecorderManager: Recording URL set to: \(recordingURL?.absoluteString ?? "nil")")
        
        let settings = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]
        
        do {
            audioRecorder = try AVAudioRecorder(url: audioFilename, settings: settings)
            audioRecorder?.delegate = self
            audioRecorder?.isMeteringEnabled = true
            audioRecorder?.prepareToRecord()
            print("AudioRecorderManager: AVAudioRecorder created successfully")
        } catch {
            print("AudioRecorderManager: Could not create audio recorder: \(error)")
        }
    }
    
    private func startTimers() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            guard let recorder = self.audioRecorder else { return }
            self.duration = recorder.currentTime
        }
        
        levelTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            guard let recorder = self.audioRecorder else { return }
            recorder.updateMeters()
            let level = recorder.averagePower(forChannel: 0)
            let normalizedLevel = self.normalizeAudioLevel(level)
            self.currentAudioLevel = normalizedLevel
            self.audioLevels.append(normalizedLevel)
            if self.audioLevels.count > 100 {
                self.audioLevels.removeFirst()
            }
        }
    }
    
    private func stopTimers() {
        timer?.invalidate()
        timer = nil
        levelTimer?.invalidate()
        levelTimer = nil
    }
    
    private func normalizeAudioLevel(_ level: Float) -> Float {
        let minDb: Float = -80.0
        let maxDb: Float = 0.0
        let clampedLevel = max(minDb, min(maxDb, level))
        return (clampedLevel - minDb) / (maxDb - minDb)
    }
    
    public func getRecordingURL() -> URL? {
        print("AudioRecorderManager: getRecordingURL called, URL: \(recordingURL?.absoluteString ?? "nil")")
        return recordingURL
    }
    
    private func deleteCurrentRecording() {
        guard let url = recordingURL else { return }
        try? FileManager.default.removeItem(at: url)
        recordingURL = nil
        duration = 0
        audioLevels.removeAll()
        currentAudioLevel = 0.0
    }
    
    public func saveNote(with comment: String, transcriptionHandler: @escaping () -> Void) {
        transcriptionHandler()
    }
}

extension AudioRecorderManager: AVAudioRecorderDelegate {
    public func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        print("AudioRecorderManager: Recording finished, successful: \(flag)")
        if !flag {
            recordingState = .idle
        }
    }
    
    public func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        print("AudioRecorderManager: Audio recorder error: \(error?.localizedDescription ?? "Unknown error")")
        recordingState = .idle
    }
}
#endif