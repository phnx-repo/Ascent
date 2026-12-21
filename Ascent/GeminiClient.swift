import Foundation

/// Talks to Google's free Gemini API. Sends one request and returns the AI's text.
/// The app checks that text with CoachParser (in AscentCore) before using any of it.
struct GeminiClient {
    let apiKey: String
    let model: String

    enum Failure: LocalizedError {
        case noInternet, rateLimited, badKey, other(String)
        var errorDescription: String? {
            switch self {
            case .noInternet: return "No internet connection."
            case .rateLimited: return "The free AI limit is used up for now. Try again later."
            case .badKey: return "Google didn't accept the API key. Check it in Settings."
            case .other(let text): return text
            }
        }
    }

    /// Asks Gemini and returns its answer text (asked to be JSON).
    func ask(system: String, prompt: String) async throws -> String {
        let safeModel = model.filter { $0.isLetter || $0.isNumber || "-._".contains($0) }
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(safeModel):generateContent") else {
            throw Failure.other("Bad model name.")
        }
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // The key goes in a header, never in the web address.
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        let body: [String: Any] = [
            "systemInstruction": ["parts": [["text": system]]],
            "contents": [["role": "user", "parts": [["text": prompt]]]],
            "generationConfig": ["responseMimeType": "application/json", "temperature": 0.7],
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw Failure.noInternet
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200: break
        case 429: throw Failure.rateLimited
        case 400, 401, 403: throw Failure.badKey
        default: throw Failure.other("The AI service had a problem (code \(status)).")
        }
        // Answer shape: {"candidates":[{"content":{"parts":[{"text":"..."}]}}]}
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            throw Failure.other("The AI gave an empty answer.")
        }
        let text = parts.compactMap { $0["text"] as? String }.joined()
        guard !text.isEmpty else { throw Failure.other("The AI gave an empty answer.") }
        return text
    }
}
