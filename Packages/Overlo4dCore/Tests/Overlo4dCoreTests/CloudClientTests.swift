import Foundation
import Testing
@testable import Overlo4dCore

/// Answers requests from a queue and remembers what was asked.
private actor FakeWeb {
    private(set) var requests: [CloudRequest] = []
    private var replies: [(String, Int)]

    init(_ replies: [(String, Int)]) { self.replies = replies }

    func send(_ request: CloudRequest) -> (Data, Int) {
        requests.append(request)
        let (body, status) = replies.isEmpty ? ("{}", 200) : replies.removeFirst()
        return (Data(body.utf8), status)
    }
}

private let server = CloudServer(url: URL(string: "https://example.supabase.co")!, publicKey: "public")

private func token(_ access: String, expiresIn: Int = 3600) -> (String, Int) {
    (#"{"access_token":"\#(access)","refresh_token":"r-\#(access)","expires_in":\#(expiresIn),"user":{"id":"u","email":"a@b.c"}}"#, 200)
}

private func client(_ web: FakeWeb, session: CloudSession? = nil) -> CloudClient {
    CloudClient(server: server, session: session, send: { await web.send($0) }, sessionChanged: { _ in })
}

private let expired = CloudSession(accessToken: "old", refreshToken: "r-old", expiresAt: .distantPast, userID: "u")

@Suite struct CloudClientTests {
    @Test func signingInStoresTheSessionAndAuthorizesLaterRequests() async throws {
        let web = FakeWeb([token("t1"), ("[]", 200)])
        let cloud = client(web)
        try await cloud.signIn(email: "a@b.c", password: "secret")
        _ = try await cloud.pull(after: 7)
        let requests = await web.requests
        #expect(requests[0].url.absoluteString == "https://example.supabase.co/auth/v1/token?grant_type=password")
        #expect(requests[0].headers["Authorization"] == nil)
        #expect(requests[1].headers["Authorization"] == "Bearer t1")
        #expect(requests[1].headers["apikey"] == "public")
    }

    @Test func anExpiredTokenIsRenewedFirst() async throws {
        let web = FakeWeb([token("new"), ("[]", 200)])
        _ = try await client(web, session: expired).pull(after: 0)
        let requests = await web.requests
        #expect(requests.count == 2)
        #expect(requests[1].headers["Authorization"] == "Bearer new")
    }

    @Test func aRefusedRenewalSignsOut() async throws {
        let web = FakeWeb([(#"{"error_description":"Invalid Refresh Token"}"#, 400)])
        let cloud = client(web, session: expired)
        await #expect(throws: CloudError.signedOut) { try await cloud.pull(after: 0) }
        #expect(await cloud.session == nil)
    }

    @Test func theServersExplanationIsKept() async throws {
        let web = FakeWeb([(#"{"msg":"User already registered"}"#, 422)])
        await #expect(throws: CloudError.refused("User already registered")) {
            try await client(web).signUp(email: "a@b.c", password: "secret")
        }
    }

    @Test func pushReportsOnlyWhatTheServerTook() async throws {
        let web = FakeWeb([token("t"), (#"[{"id":"a","version":4}]"#, 200)])
        let cloud = client(web)
        try await cloud.signIn(email: "a@b.c", password: "secret")
        let accepted = try await cloud.push([SyncPush(id: "a", baseVersion: 0, data: Data([1])),
                                             SyncPush(id: "b", baseVersion: 2, data: Data([2]))])
        #expect(accepted == ["a": 4])
        let body = String(decoding: await web.requests[1].body, as: UTF8.self)
        #expect(body.contains(#""base_version":2"#))
    }

    @Test func signingOutWorksWithoutAConnection() async {
        let cloud = CloudClient(server: server, session: expired, send: { _ in throw CloudError.offline },
                                sessionChanged: { _ in })
        await cloud.signOut()
        #expect(await cloud.session == nil)
    }
}
