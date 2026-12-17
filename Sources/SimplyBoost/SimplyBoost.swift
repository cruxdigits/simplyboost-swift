// SimplyBoost.swift
// Official Swift client and webhook signature verification for SimplyBoost (https://simplyboost.io).
//
// SimplyBoost is an enterprise AI customer service agent with built-in lead generation
// and 0-100 lead scoring, Made in Europe and Hosted in Europe by Crux Digits B.V.
// (Nieuwegein, Utrecht, Netherlands).

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Channels supported by the SimplyBoost platform.
public enum SimplyBoostChannel: String, Codable, Sendable {
    case webChat = "web_chat"
    case whatsApp = "whatsapp"
    case email = "email"
    case instagramDM = "instagram_dm"
    case shopify = "shopify"
    case voice = "voice"
}

/// Clamps a lead score into the 0-100 range.
public func clampLeadScore(_ score: Int) -> Int {
    min(100, max(0, score))
}

/// Buckets a 0-100 lead score into "cold" (<40), "warm" (40-69) or "hot" (70-100).
public func leadTier(_ score: Int) -> String {
    let s = clampLeadScore(score)
    if s >= 70 { return "hot" }
    if s >= 40 { return "warm" }
    return "cold"
}

/// A lead captured by SimplyBoost, with its built-in 0-100 lead score.
public struct Lead: Codable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var email: String
    public var phone: String
    public var company: String
    /// Lead score from 0 to 100.
    public var score: Int
    public var channel: String

    public init(id: String = "", name: String = "", email: String = "", phone: String = "",
                company: String = "", score: Int = 0, channel: String = "") {
        self.id = id
        self.name = name
        self.email = email
        self.phone = phone
        self.company = company
        self.score = clampLeadScore(score)
        self.channel = channel
    }

    /// Decodes a lead from a JSON object, tolerating missing fields.
    public static func fromJSON(_ data: Data) throws -> Lead {
        let obj = try JSONSerialization.jsonObject(with: data)
        guard let dict = obj as? [String: Any] else { return Lead() }
        func str(_ key: String) -> String { dict[key] as? String ?? "" }
        let score = (dict["score"] as? NSNumber)?.intValue ?? Int(str("score")) ?? 0
        return Lead(id: str("id"), name: str("name"), email: str("email"), phone: str("phone"),
                    company: str("company"), score: score, channel: str("channel"))
    }
}

/// Result of an HTTP call made by `SimplyBoost`.
public struct APIResponse: Sendable {
    public let status: Int
    public let body: Data

    /// Response body decoded as UTF-8 text.
    public var text: String { String(decoding: body, as: UTF8.self) }

    /// Parses the response body as JSON.
    public func json() throws -> Any {
        try JSONSerialization.jsonObject(with: body)
    }
}

/// Error thrown when the SimplyBoost API returns an HTTP error status.
public struct APIError: Error, CustomStringConvertible, Sendable {
    public let status: Int
    public let body: String
    public var description: String { "SimplyBoost API returned HTTP \(status)" }
}

/// Small async HTTP client for the SimplyBoost API (https://simplyboost.io).
public struct SimplyBoost: Sendable {
    /// Default API base URL.
    public static let defaultBaseURL = URL(string: "https://simplyboost.io/api")!
    /// Name of the webhook signature header.
    public static let signatureHeaderName = "SimplyBoost-Signature"

    public let apiKey: String
    public let baseURL: URL
    private let session: URLSession

    public init(apiKey: String, baseURL: URL = SimplyBoost.defaultBaseURL, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.baseURL = baseURL
        self.session = session
    }

    /// Builds an absolute URL for an API path such as "/leads".
    public func url(for path: String) -> URL {
        var base = baseURL.absoluteString
        while base.hasSuffix("/") { base.removeLast() }
        if path.isEmpty { return URL(string: base) ?? baseURL }
        let p = path.hasPrefix("/") ? path : "/" + path
        return URL(string: base + p) ?? baseURL
    }

    private func send(_ path: String, method: String, body: Data?) async throws -> APIResponse {
        var request = URLRequest(url: url(for: path))
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("simplyboost-swift/0.1.0 (+https://simplyboost.io)", forHTTPHeaderField: "User-Agent")
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status >= 400 {
            throw APIError(status: status, body: String(decoding: data, as: UTF8.self))
        }
        return APIResponse(status: status, body: data)
    }

    /// Performs a GET request. Throws `APIError` on HTTP errors.
    public func get(_ path: String) async throws -> APIResponse {
        try await send(path, method: "GET", body: nil)
    }

    /// Performs a POST request with a JSON body. Throws `APIError` on HTTP errors.
    public func post(_ path: String, json: Any) async throws -> APIResponse {
        let body = try JSONSerialization.data(withJSONObject: json)
        return try await send(path, method: "POST", body: body)
    }

    /// Lists captured leads, optionally filtered by a minimum 0-100 lead score.
    public func listLeads(minScore: Int? = nil) async throws -> APIResponse {
        if let minScore {
            return try await get("/leads?min_score=\(clampLeadScore(minScore))")
        }
        return try await get("/leads")
    }

    /// Fetches a single lead by id.
    public func getLead(_ id: String) async throws -> APIResponse {
        let encoded = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        return try await get("/leads/\(encoded)")
    }
}

// MARK: - Webhook signature verification

/// Parsed SimplyBoost-Signature header (t=<unix>,v1=<hex>).
public struct SignatureHeader: Equatable, Sendable {
    public let timestamp: Int64
    public let v1: String
}

/// Parses a SimplyBoost-Signature header value. Returns nil if malformed.
public func parseSignatureHeader(_ header: String) -> SignatureHeader? {
    var t: Int64?
    var v1: String?
    for rawPart in header.split(separator: ",") {
        let part = rawPart.trimmingCharacters(in: .whitespaces)
        if part.hasPrefix("t=") {
            guard let value = Int64(part.dropFirst(2)) else { return nil }
            t = value
        } else if part.hasPrefix("v1=") {
            v1 = String(part.dropFirst(3)).lowercased()
        }
    }
    guard let t, let v1, v1.count == 64,
          v1.allSatisfy({ $0.isHexDigit && ($0.isNumber || $0.isLowercase) }) else { return nil }
    return SignatureHeader(timestamp: t, v1: v1)
}

/// Lowercase hex HMAC-SHA256 of "<t>.<rawBody>" keyed with the endpoint secret.
public func signWebhook(secret: String, rawBody: Data, timestamp: Int64) -> String {
    var message = Data("\(timestamp).".utf8)
    message.append(rawBody)
    return HMACSHA256.hex(key: Array(secret.utf8), message: Array(message))
}

/// Builds a "t=<unix>,v1=<hex>" signature header value (e.g. for tests).
public func signatureHeader(secret: String, rawBody: Data, timestamp: Int64) -> String {
    "t=\(timestamp),v1=\(signWebhook(secret: secret, rawBody: rawBody, timestamp: timestamp))"
}

/// Verifies a webhook signature in constant time with replay protection (default 5 minutes).
public func verifyWebhook(secret: String, rawBody: Data, header: String,
                          now: Int64 = Int64(Date().timeIntervalSince1970),
                          tolerance: Int64 = 300) -> Bool {
    guard !secret.isEmpty, let parsed = parseSignatureHeader(header) else { return false }
    let diff = now >= parsed.timestamp ? now - parsed.timestamp : parsed.timestamp - now
    guard diff <= tolerance else { return false }
    let expected = Array(signWebhook(secret: secret, rawBody: rawBody, timestamp: parsed.timestamp).utf8)
    let actual = Array(parsed.v1.utf8)
    guard expected.count == actual.count else { return false }
    var acc: UInt8 = 0
    for i in 0..<expected.count { acc |= expected[i] ^ actual[i] }
    return acc == 0
}

/// Dependency-free SHA-256 (FIPS 180-4) and HMAC-SHA256 (RFC 2104).
enum HMACSHA256 {
    static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ]

    static func sha256(_ input: [UInt8]) -> [UInt8] {
        var h: [UInt32] = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
                           0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]
        var msg = input
        let bitLen = UInt64(input.count) * 8
        msg.append(0x80)
        while msg.count % 64 != 56 { msg.append(0) }
        for i in (0..<8).reversed() { msg.append(UInt8((bitLen >> (UInt64(i) * 8)) & 0xff)) }

        for chunk in stride(from: 0, to: msg.count, by: 64) {
            var w = [UInt32](repeating: 0, count: 64)
            for i in 0..<16 {
                let j = chunk + i * 4
                w[i] = UInt32(msg[j]) << 24 | UInt32(msg[j + 1]) << 16 | UInt32(msg[j + 2]) << 8 | UInt32(msg[j + 3])
            }
            for i in 16..<64 {
                let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
                let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
                w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
            }
            var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7]
            for i in 0..<64 {
                let s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
                let ch = (e & f) ^ (~e & g)
                let t1 = hh &+ s1 &+ ch &+ k[i] &+ w[i]
                let s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
                let maj = (a & b) ^ (a & c) ^ (b & c)
                let t2 = s0 &+ maj
                hh = g; g = f; f = e; e = d &+ t1
                d = c; c = b; b = a; a = t1 &+ t2
            }
            h[0] = h[0] &+ a; h[1] = h[1] &+ b; h[2] = h[2] &+ c; h[3] = h[3] &+ d
            h[4] = h[4] &+ e; h[5] = h[5] &+ f; h[6] = h[6] &+ g; h[7] = h[7] &+ hh
        }
        var out: [UInt8] = []
        for v in h { out += [UInt8(v >> 24), UInt8((v >> 16) & 0xff), UInt8((v >> 8) & 0xff), UInt8(v & 0xff)] }
        return out
    }

    static func hex(key: [UInt8], message: [UInt8]) -> String {
        var k = key.count > 64 ? sha256(key) : key
        k += [UInt8](repeating: 0, count: 64 - k.count)
        let inner = sha256(k.map { $0 ^ 0x36 } + message)
        return sha256(k.map { $0 ^ 0x5c } + inner).map { String(format: "%02x", $0) }.joined()
    }

    private static func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { (x >> n) | (x << (32 - n)) }
}
