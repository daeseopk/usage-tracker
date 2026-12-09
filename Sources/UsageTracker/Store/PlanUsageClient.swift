import Foundation
import UsageCore

enum PlanUsageError: Error, Equatable {
    case credentialsNotFound
    case tokenExpired
    case rateLimited(retryAfter: TimeInterval?)
    case unauthorized
    case http(Int)
    case network
    case invalidResponse

    var message: String {
        switch self {
        case .credentialsNotFound: "Claude Code 로그인 정보를 찾을 수 없습니다"
        case .tokenExpired: "토큰 만료 · Claude Code를 실행하면 자동 갱신됩니다"
        case .rateLimited: "요청 한도 초과"
        case .unauthorized: "인증 실패 · Claude Code에서 다시 로그인해 주세요"
        case .http(let status): "서버 오류 (HTTP \(status))"
        case .network: "네트워크 연결 실패"
        case .invalidResponse: "응답 형식이 바뀌었습니다"
        }
    }
}

/// Fetches the official plan usage (the numbers `/usage` shows) with Claude Code's OAuth token.
///
/// The token is read from the Keychain through `/usr/bin/security`, the same way Claude Code
/// stores it, so no extra Keychain prompt appears. It is never refreshed here: refreshing would
/// rotate the refresh token and could sign Claude Code out. An expired token is simply re-read
/// after Claude Code renews it.
actor PlanUsageClient {
    private static let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")
    private static let betaHeader = "oauth-2025-04-20"
    private static let keychainService = "Claude Code-credentials"
    private static let securityTool = URL(fileURLWithPath: "/usr/bin/security")
    private static let requestTimeout: TimeInterval = 15

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func fetch() async throws(PlanUsageError) -> PlanUsage {
        let token = try readAccessToken()
        guard let endpoint = Self.endpoint else { throw .invalidResponse }

        var request = URLRequest(url: endpoint, timeoutInterval: Self.requestTimeout)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(Self.betaHeader, forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw .network
        }
        guard let http = response as? HTTPURLResponse else { throw .invalidResponse }
        switch http.statusCode {
        case 200: break
        case 401, 403: throw .unauthorized
        case 429:
            let retryAfter = http.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init)
            throw .rateLimited(retryAfter: retryAfter)
        default: throw .http(http.statusCode)
        }
        do {
            return try PlanUsageParser.parse(data)
        } catch {
            throw .invalidResponse
        }
    }

    private func readAccessToken() throws(PlanUsageError) -> String {
        let process = Process()
        let output = Pipe()
        process.executableURL = Self.securityTool
        process.arguments = ["find-generic-password", "-s", Self.keychainService, "-w"]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            throw .credentialsNotFound
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let credentials = try? JSONDecoder().decode(StoredCredentials.self, from: data),
              let oauth = credentials.claudeAiOauth
        else { throw .credentialsNotFound }

        if let expiresAt = oauth.expiresAt, Date(timeIntervalSince1970: expiresAt / 1000) <= Date() {
            throw .tokenExpired
        }
        return oauth.accessToken
    }
}

// MARK: - Keychain payload (boundary types; only the fields this app needs)

private struct StoredCredentials: Decodable {
    let claudeAiOauth: OAuthCredentials?
}

private struct OAuthCredentials: Decodable {
    let accessToken: String
    /// Milliseconds since 1970.
    let expiresAt: Double?
}
