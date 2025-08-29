import Foundation

// MARK: - ElevenLabs Models

public struct ElevenLabsSpeechToTextRequest {
    public let audioData: Data
    public let modelId: String
    public let responseFormat: String
    
    public init(audioData: Data, modelId: ElevenLabsSTTModel = .scribeV1, responseFormat: String = "json") {
        self.audioData = audioData
        self.modelId = modelId.rawValue
        self.responseFormat = responseFormat
    }
}

public enum ElevenLabsSTTModel: String, CaseIterable {
    case scribeV1 = "scribe_v1"
    case scribeV1Experimental = "scribe_v1_experimental"
}

public struct ElevenLabsSpeechToTextResponse: Codable {
    public let text: String?
    public let languageCode: String?
    public let languageProbability: Double?
    public let words: [WordWithSpeaker]?
    
    enum CodingKeys: String, CodingKey {
        case text
        case languageCode = "language_code"
        case languageProbability = "language_probability"
        case words
    }
}

public struct WordWithSpeaker: Codable {
    public let text: String
    public let start: Double
    public let end: Double
    public let type: String
    public let speakerId: String
    public let logprob: Double
    
    enum CodingKeys: String, CodingKey {
        case text
        case start
        case end
        case type
        case speakerId = "speaker_id"
        case logprob
    }
}

public struct ElevenLabsErrorResponse: Codable {
    public let detail: ErrorDetail
    
    public struct ErrorDetail: Codable {
        public let status: String?
        public let message: String?
    }
}

// MARK: - Generic API Error Types

public enum APIError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(Int, Data)
    case decodingError(Error)
    case fileNotFound(String)
    case fileReadError(String)
    
    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .invalidResponse:
            return "Invalid response"
        case .httpError(let code, _):
            return "HTTP error with status code: \(code)"
        case .decodingError(let error):
            return "Decoding error: \(error.localizedDescription)"
        case .fileNotFound(let path):
            return "File not found at path: \(path)"
        case .fileReadError(let message):
            return "File read error: \(message)"
        }
    }
}

// MARK: - Transcription Types

public enum TranscriptionMethod: String, CaseIterable {
    case sfSpeechRecognizer = "SFSpeechRecognizer"
    case elevenLabs = "ElevenLabs"
    
    public var displayName: String {
        switch self {
        case .sfSpeechRecognizer:
            return "Apple Speech Recognition"
        case .elevenLabs:
            return "ElevenLabs API"
        }
    }
}

public enum TranscriptionError: Error, LocalizedError {
    case speechRecognitionUnavailable
    case speechRecognitionDenied
    case speechRecognitionRestricted
    case speechRecognitionNotDetermined
    case apiKeyMissing
    case transcriptionFailed(String)
    
    public var errorDescription: String? {
        switch self {
        case .speechRecognitionUnavailable:
            return "Speech recognition is not available on this device"
        case .speechRecognitionDenied:
            return "Speech recognition permission denied"
        case .speechRecognitionRestricted:
            return "Speech recognition is restricted on this device"
        case .speechRecognitionNotDetermined:
            return "Speech recognition permission not determined"
        case .apiKeyMissing:
            return "ElevenLabs API key is missing"
        case .transcriptionFailed(let message):
            return "Transcription failed: \(message)"
        }
    }
}