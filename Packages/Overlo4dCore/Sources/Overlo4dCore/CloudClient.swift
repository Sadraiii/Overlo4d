import Foundation

/// Where the account server is. The key is the project's public one, safe to ship: access is decided
/// by the database's per-user rules.
public struct CloudServer: Equatable, Sendable {
    public var url: URL
    public var publicKey: String

    public init(url: URL, publicKey: String) {
        self.url = url
        self.publicKey = publicKey
    }
}

/// A signed-in account. Kept in the Keychain.
public struct CloudSession: Codable, Equatable, Sendable {
    public var accessToken: String
    public var refreshToken: String
    public var expiresAt: Date
    public var userID: String
    public var email: String?
}

public enum CloudError: Error, Equatable {
    /// The server said no; the text is its own explanation.
    case refused(String)
    case signedOut
    case offline
    case unexpectedReply
}

/// The account server's API (Supabase's sign-in and database endpoints).
public actor CloudClient: SyncTransport {
    /// Sends a request and returns the body and status. The app passes `URLSession`; tests pass a fake.
    public typealias Send = @Sendable (CloudRequest) async throws -> (Data, Int)

    public private(set) var session: CloudSession?
    private let server: CloudServer
    private let send: Send
    private let sessionChanged: @Sendable (CloudSession?) -> Void
    private let pageSize = 500

    public init(server: CloudServer, session: CloudSession?, send: @escaping Send,
                sessionChanged: @escaping @Sendable (CloudSession?) -> Void) {
        self.server = server
        self.session = session
        self.send = send
        self.sessionChanged = sessionChanged
    }

    // MARK: Signing in

    /// Creates an account. The server emails a code, to be passed to `confirm`.
    public func signUp(email: String, password: String) async throws {
        _ = try await request("auth/v1/signup", body: ["email": email, "password": password])
    }

    public func confirm(email: String, code: String) async throws {
        try await start(request("auth/v1/verify", body: ["type": "signup", "email": email, "token": code]))
    }

    public func signIn(email: String, password: String) async throws {
        try await start(request("auth/v1/token", query: "grant_type=password",
                                body: ["email": email, "password": password]))
    }

    /// Sign in with Apple: `nonce` is the unhashed value whose hash was given to Apple.
    public func signInWithApple(identityToken: String, nonce: String) async throws {
        try await start(request("auth/v1/token", query: "grant_type=id_token",
                                body: ["provider": "apple", "id_token": identityToken, "nonce": nonce]))
    }

    /// Emails a code for choosing a new password.
    public func requestPasswordReset(email: String) async throws {
        _ = try await request("auth/v1/recover", body: ["email": email])
    }

    public func resetPassword(email: String, code: String, newPassword: String) async throws {
        try await start(request("auth/v1/verify", body: ["type": "recovery", "email": email, "token": code]))
        _ = try await authorized("auth/v1/user", method: "PUT", body: ["password": newPassword])
    }

    public func signOut() async {
        // Signing out here must work even when the server can't be reached.
        _ = try? await authorized("auth/v1/logout", body: [String: String]())
        store(nil)
    }

    /// Removes the account and everything it holds on the server.
    public func deleteAccount() async throws {
        _ = try await authorized("rest/v1/rpc/delete_account", body: [String: String]())
        store(nil)
    }

    // MARK: Records

    private struct Row: Codable {
        var id: String
        var version: Int
        var data: Data?
    }

    private struct PullArguments: Encodable {
        var after_version: Int
        var page_size: Int
    }

    private struct PushArguments: Encodable {
        struct Change: Encodable {
            var id: String
            var base_version: Int
            var data: Data
        }
        var changes: [Change]
    }

    public func pull(after version: Int) async throws -> [SealedRecord] {
        let data = try await authorized("rest/v1/rpc/pull_records",
                                        body: PullArguments(after_version: version, page_size: pageSize))
        return try decode([Row].self, data).map { row in
            guard let contents = row.data else { throw CloudError.unexpectedReply }
            return SealedRecord(id: row.id, version: row.version, data: contents)
        }
    }

    public func push(_ changes: [SyncPush]) async throws -> [String: Int] {
        let arguments = PushArguments(changes: changes.map { .init(id: $0.id, base_version: $0.baseVersion, data: $0.data) })
        let data = try await authorized("rest/v1/rpc/push_records", body: arguments)
        return Dictionary(try decode([Row].self, data).map { ($0.id, $0.version) }, uniquingKeysWith: { _, last in last })
    }

    // MARK: Requests

    private struct TokenReply: Decodable {
        struct User: Decodable {
            var id: String
            var email: String?
        }
        var access_token: String
        var refresh_token: String
        var expires_in: Double
        var user: User
    }

    private func start(_ reply: Data) throws {
        let token = try decode(TokenReply.self, reply)
        store(CloudSession(accessToken: token.access_token, refreshToken: token.refresh_token,
                           expiresAt: Date.now.addingTimeInterval(token.expires_in),
                           userID: token.user.id, email: token.user.email))
    }

    private func store(_ new: CloudSession?) {
        session = new
        sessionChanged(new)
    }

    private func refresh() async throws {
        guard let old = session else { throw CloudError.signedOut }
        do {
            try await start(request("auth/v1/token", query: "grant_type=refresh_token",
                                    body: ["refresh_token": old.refreshToken]))
        } catch CloudError.refused {
            store(nil)
            throw CloudError.signedOut
        }
    }

    private func authorized(_ path: String, method: String = "POST", body: some Encodable) async throws -> Data {
        guard let current = session else { throw CloudError.signedOut }
        // A minute early, so a token doesn't run out on the way.
        if current.expiresAt < Date.now.addingTimeInterval(60) { try await refresh() }
        return try await request(path, method: method, body: body, token: session?.accessToken)
    }

    private func request(_ path: String, query: String? = nil, method: String = "POST", body: some Encodable,
                         token: String? = nil) async throws -> Data {
        var components = URLComponents(url: server.url.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        components?.query = query
        guard let url = components?.url else { throw CloudError.unexpectedReply }
        var headers = ["apikey": server.publicKey, "Content-Type": "application/json"]
        if let token { headers["Authorization"] = "Bearer \(token)" }
        let sent = CloudRequest(url: url, method: method, headers: headers, body: try JSONEncoder().encode(body))

        let (data, status) = try await send(sent)
        guard (200..<300).contains(status) else { throw CloudError.refused(Self.explanation(data, status: status)) }
        return data
    }

    private func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
        guard let value = try? JSONDecoder().decode(type, from: data) else { throw CloudError.unexpectedReply }
        return value
    }

    /// The sign-in and database endpoints name their message differently.
    private static func explanation(_ data: Data, status: Int) -> String {
        let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        for field in ["msg", "error_description", "message"] {
            if let text = object?[field] as? String, !text.isEmpty { return text }
        }
        return "The server refused the request (\(status))."
    }
}

public struct CloudRequest: Sendable, Equatable {
    public var url: URL
    public var method: String
    public var headers: [String: String]
    public var body: Data
}
