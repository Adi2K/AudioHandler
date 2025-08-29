import SwiftUI

#if os(iOS)
@available(iOS 13.0, *)
public struct AudioRecorderView: View {
    @StateObject private var audioRecorder = AudioRecorderManager()
    @State private var additionalNote: String = ""
    @Environment(\.dismiss) private var dismiss
    
    private let onSave: (URL) -> Void
    
    public init(onSave: @escaping (URL) -> Void) {
        self.onSave = onSave
    }
    
    public init() {
        self.onSave = { _ in }
    }
    
    @available(iOS 15.0, *)
    public var body: some View {
        VStack(spacing: 0) {
            Spacer()
            
            VStack(spacing: 0) {
                topRow
                middleRow
                bottomRow
            }
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: -5)
        }
        .background(Color.clear)
        .onAppear {
            audioRecorder.startRecording()
        }
    }
    
    private var topRow: some View {
        HStack(spacing: 12) {
            HStack(spacing: 3) {
                let levels = audioRecorder.audioLevels
                let startIndex = max(0, levels.count - 40)
                let endIndex = levels.count
                
                ForEach(startIndex..<endIndex, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 0.5)
                        .fill(Color(red: 0.4, green: 0.4, blue: 1.0))
                        .frame(width: 2, height: max(2, CGFloat(levels[index]) * 30))
                        .animation(.easeInOut(duration: 0.1), value: levels[index])
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            Text(audioRecorder.formattedDuration)
                .font(.system(size: 24, weight: .medium, design: .monospaced))
                .foregroundColor(.primary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color.clear)
    }
    
    
    private var middleRow: some View {
        VStack(spacing: 0) {
            TextField("Write additional note", text: $additionalNote)
                .textFieldStyle(PlainTextFieldStyle())
                .font(.system(size: 16))
                .foregroundColor(.secondary)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .background(Color.clear)
        }
        .frame(maxHeight: .infinity)
    }
    
    @available(iOS 15.0, *)
    private var bottomRow: some View {
        HStack {
            Button(action: {
                audioRecorder.cancelRecording()
                dismiss()
            }) {
                Image(systemName: "trash")
                    .font(.system(size: 24))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if audioRecorder.isRecording {
                Button(action: {
                    audioRecorder.pauseRecording()
                }) {
                    Text("Pause")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.red)
                }
            } else if audioRecorder.isPaused {
                Button(action: {
                    audioRecorder.resumeRecording()
                }) {
                    Text("Resume")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.blue)
                }
            }
            
            Spacer()
            
            Button(action: {
                print("AudioRecorderView: Save Note button tapped")
                audioRecorder.stopRecording()
                print("AudioRecorderView: Recording stopped")
                if let url = audioRecorder.getRecordingURL() {
                    print("AudioRecorderView: Got recording URL: \(url)")
                    print("AudioRecorderView: Calling onSave callback")
                    onSave(url)
                } else {
                    print("AudioRecorderView: Error - No recording URL available")
                }
                dismiss()
            }) {
                HStack {
                    Image(systemName: "arrow.down.square")
                        .font(.system(size: 16, weight: .medium))
                    Text("Save Note")
                        .font(.system(size: 16, weight: .medium))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(Color(red: 0.47, green: 0.42, blue: 0.93))
                .cornerRadius(25)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color.clear)
    }
}

#Preview {
    AudioRecorderView()
}
#endif
