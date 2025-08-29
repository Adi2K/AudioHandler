import Foundation
#if os(iOS)
import AVFoundation
import Speech

public enum TranscriptionState { 
    case idle
    case transcribing 
    case finished
    case failed(Error) 
}

@available(iOS 15.0, *)
public class TranscriptionManager: ObservableObject {
    @Published public var selectedMethod: TranscriptionMethod = .elevenLabs
    @Published public var state: TranscriptionState = .idle
    @Published public var transcript: String?
    
    private let apiHandler: APIHandler?
    private let speechRecognizer = SFSpeechRecognizer()
    
    public init(elevenLabsAPIKey: String? = nil) {
        print("TranscriptionManager: Initializing with API key provided: \(elevenLabsAPIKey != nil)")
        if let apiKey = elevenLabsAPIKey {
            self.apiHandler = APIHandler(apiKey: apiKey)
            print("TranscriptionManager: APIHandler created successfully")
        } else {
            self.apiHandler = nil
            print("TranscriptionManager: No API key provided, ElevenLabs disabled")
        }
        print("TranscriptionManager: Selected method: \(selectedMethod.displayName)")
    }
    
    public func transcribe(url: URL) {
        print("TranscriptionManager: transcribe() called with URL: \(url)")
        Task {
            await MainActor.run {
                print("TranscriptionManager: Setting state to transcribing")
                state = .transcribing
                transcript = nil
            }
            
            do {
                print("TranscriptionManager: Starting transcription with method: \(selectedMethod.displayName)")
                let result: String
                switch selectedMethod {
                case .sfSpeechRecognizer:
                    print("TranscriptionManager: Using SFSpeechRecognizer")
                    result = try await transcribeWithSFSpeechRecognizer(url: url)
                case .elevenLabs:
                    print("TranscriptionManager: Using ElevenLabs API")
                    result = try await transcribeWithElevenLabs(url: url)
                }
                
                print("TranscriptionManager: Transcription completed. Result length: \(result.count) characters")
                await MainActor.run {
                    transcript = result
                    state = .finished
                    print("TranscriptionManager: State set to finished")
                }
            } catch {
                print("TranscriptionManager: Transcription failed with error: \(error)")
                await MainActor.run {
                    state = .failed(error)
                    print("TranscriptionManager: State set to failed")
                }
            }
        }
    }
    
    private func transcribeWithSFSpeechRecognizer(url: URL) async throws -> String {
        guard let speechRecognizer = speechRecognizer, speechRecognizer.isAvailable else {
            throw TranscriptionError.speechRecognitionUnavailable
        }
        
        let authStatus = SFSpeechRecognizer.authorizationStatus()
        switch authStatus {
        case .denied:
            throw TranscriptionError.speechRecognitionDenied
        case .restricted:
            throw TranscriptionError.speechRecognitionRestricted
        case .notDetermined:
            let granted = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { status in
                    continuation.resume(returning: status == .authorized)
                }
            }
            if !granted {
                throw TranscriptionError.speechRecognitionDenied
            }
        case .authorized:
            break
        @unknown default:
            throw TranscriptionError.speechRecognitionUnavailable
        }
        
        return try await withCheckedThrowingContinuation { continuation in
            let request = SFSpeechURLRecognitionRequest(url: url)
            request.shouldReportPartialResults = false
            
            speechRecognizer.recognitionTask(with: request) { result, error in
                if let error = error {
                    continuation.resume(throwing: TranscriptionError.transcriptionFailed(error.localizedDescription))
                    return
                }
                
                if let result = result, result.isFinal {
                    continuation.resume(returning: result.bestTranscription.formattedString)
                }
            }
        }
    }
    
    @available(iOS 15.0, *)
    private func transcribeWithElevenLabs(url: URL) async throws -> String {
        print("TranscriptionManager: transcribeWithElevenLabs starting")
        guard let apiHandler = apiHandler else {
            print("TranscriptionManager: Error - No API handler available")
            throw TranscriptionError.apiKeyMissing
        }
        
        print("TranscriptionManager: Reading audio data from URL")
        let audioData = try Data(contentsOf: url)
        print("TranscriptionManager: Audio data size: \(audioData.count) bytes")
        
        print("TranscriptionManager: Calling ElevenLabs API")
        let response = try await apiHandler.transcribeAudioData(audioData)
        print("TranscriptionManager: API response received: \(response.text?.prefix(100) ?? "nil")")
        
        // Format response with speaker labels if available
        return formatTranscriptionWithSpeakers(response)
    }
    
    private func formatTranscriptionWithSpeakers(_ response: ElevenLabsSpeechToTextResponse) -> String {
        guard let words = response.words, !words.isEmpty else {
            // No word-level data available, return plain text
            return response.text ?? "No transcription available"
        }
        
        print("TranscriptionManager: Found \(words.count) words with speaker information")
        
        // Filter out spacing and only keep words, check for speaker changes
        let wordTokens = words.filter { $0.type == "word" }
        let uniqueSpeakers = Set(wordTokens.map { $0.speakerId })
        
        print("TranscriptionManager: Found \(wordTokens.count) word tokens from \(uniqueSpeakers.count) speakers")
        
        print("TranscriptionManager: Processing speaker labels for \(uniqueSpeakers.count) speaker(s)")
        
        // Group by speaker and format
        var formattedText = ""
        var currentSpeakerId: String? = nil
        var currentSpeakerWords: [String] = []
        
        for word in wordTokens.sorted(by: { $0.start < $1.start }) {
            let speakerId = word.speakerId
            
            if speakerId != currentSpeakerId {
                // Save previous speaker's text
                if let prevSpeakerId = currentSpeakerId, !currentSpeakerWords.isEmpty {
                    let speakerName = prevSpeakerId.replacingOccurrences(of: "speaker_", with: "Speaker ")
                    formattedText += "\(speakerName): \(currentSpeakerWords.joined(separator: " "))\n\n"
                }
                
                // Start new speaker
                currentSpeakerId = speakerId
                currentSpeakerWords = [word.text]
            } else {
                // Continue same speaker
                currentSpeakerWords.append(word.text)
            }
        }
        
        // Add final speaker's text
        if let finalSpeakerId = currentSpeakerId, !currentSpeakerWords.isEmpty {
            let speakerName = finalSpeakerId.replacingOccurrences(of: "speaker_", with: "Speaker ")
            formattedText += "\(speakerName): \(currentSpeakerWords.joined(separator: " "))"
        }
        
        return formattedText.isEmpty ? (response.text ?? "No transcription available") : formattedText
    }
    
}
#endif