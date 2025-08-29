import Foundation

#if os(iOS)
public class APIHandler {
    private let apiKey: String
    private let session = URLSession.shared
    
    public init(apiKey: String) {
        self.apiKey = apiKey
    }
    
    @available(iOS 15.0, *)
    public func postRequest<T: Codable>(
        url: URL,
        headers: [String: String] = [:],
        body: Data? = nil,
        responseType: T.Type,
        timeout: TimeInterval = 60.0
    ) async throws -> T {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.httpBody = body
        
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        
        guard 200...299 ~= httpResponse.statusCode else {
            let responseString = String(data: data, encoding: .utf8) ?? "Unable to decode response"
            print("APIHandler: HTTP Error \(httpResponse.statusCode): \(responseString)")
            throw APIError.httpError(httpResponse.statusCode, data)
        }
        
        do {
            // Log raw response for debugging
            if let responseString = String(data: data, encoding: .utf8) {
                print("APIHandler: Raw API response: \(responseString)")
            }
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            print("APIHandler: Decoding error: \(error)")
            throw APIError.decodingError(error)
        }
    }
    
    public func readAudioFile(at path: String) throws -> Data {
        let url: URL
        
        if path.hasPrefix("/") {
            url = URL(fileURLWithPath: path)
        } else {
            url = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent(path)
        }
        
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw APIError.fileNotFound(path)
        }
        
        do {
            return try Data(contentsOf: url)
        } catch {
            throw APIError.fileReadError(error.localizedDescription)
        }
    }
    
    public func getMimeType(for filePath: String) -> String {
        let fileExtension = URL(fileURLWithPath: filePath).pathExtension.lowercased()
        
        switch fileExtension {
        case "wav":
            return "audio/wav"
        case "mp3":
            return "audio/mpeg"
        case "m4a":
            return "audio/mp4"
        case "aac":
            return "audio/aac"
        case "ogg":
            return "audio/ogg"
        case "flac":
            return "audio/flac"
        case "webm":
            return "audio/webm"
        default:
            return "audio/wav"
        }
    }
    
    public func createMultipartFormData(
        boundary: String,
        fields: [String: String],
        files: [String: (data: Data, filename: String, mimeType: String)]
    ) -> Data {
        var body = Data()
        
        for (key, value) in fields {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(key)\"\r\n\r\n".data(using: .utf8)!)
            body.append(value.data(using: .utf8)!)
            body.append("\r\n".data(using: .utf8)!)
        }
        
        for (key, file) in files {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(key)\"; filename=\"\(file.filename)\"\r\n".data(using: .utf8)!)
            body.append("Content-Type: \(file.mimeType)\r\n\r\n".data(using: .utf8)!)
            body.append(file.data)
            body.append("\r\n".data(using: .utf8)!)
        }
        
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        
        return body
    }
    
    // MARK: - ElevenLabs Speech-to-Text
    @available(iOS 15.0, *)
    public func transcribeAudio(request: ElevenLabsSpeechToTextRequest) async throws -> ElevenLabsSpeechToTextResponse {
        print("APIHandler: transcribeAudio starting with model: \(request.modelId)")
        guard let url = URL(string: "https://api.elevenlabs.io/v1/speech-to-text") else {
            print("APIHandler: Error - Invalid URL")
            throw APIError.invalidURL
        }
        
        let boundary = "Boundary-\(UUID().uuidString)"
        let headers = [
            "xi-api-key": apiKey,
            "Content-Type": "multipart/form-data; boundary=\(boundary)"
        ]
        
        print("APIHandler: Creating multipart form data")
        let body = createMultipartFormData(
            boundary: boundary,
            fields: [
                "model_id": request.modelId,
                "response_format": request.responseFormat,
                "diarize": "true"
            ],
            files: [
                "file": (
                    data: request.audioData,
                    filename: "audio.m4a",
                    mimeType: "audio/mp4"
                )
            ]
        )
        
        print("APIHandler: Making POST request to ElevenLabs API, body size: \(body.count) bytes")
        let response = try await postRequest(
            url: url,
            headers: headers,
            body: body,
            responseType: ElevenLabsSpeechToTextResponse.self
        )
        print("APIHandler: POST request completed successfully")
        return response
    }
    
    @available(iOS 15.0, *)
    public func transcribeAudioFile(at path: String, model: ElevenLabsSTTModel = .scribeV1) async throws -> String {
        let audioData = try readAudioFile(at: path)
        let request = ElevenLabsSpeechToTextRequest(audioData: audioData, modelId: model)
        let response = try await transcribeAudio(request: request)
        return response.text ?? "No transcription available"
    }
    
    @available(iOS 15.0, *)
    public func transcribeAudioData(_ audioData: Data, model: ElevenLabsSTTModel = .scribeV1) async throws -> ElevenLabsSpeechToTextResponse {
        print("APIHandler: transcribeAudioData called with \(audioData.count) bytes, model: \(model.rawValue)")
        let request = ElevenLabsSpeechToTextRequest(audioData: audioData, modelId: model)
        print("APIHandler: Making transcribeAudio request")
        let response = try await transcribeAudio(request: request)
        print("APIHandler: Response received with text length: \(response.text?.count ?? 0)")
        return response
    }
}
#endif