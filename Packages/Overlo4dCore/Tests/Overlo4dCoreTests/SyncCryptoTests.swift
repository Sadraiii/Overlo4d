import Foundation
import Testing
@testable import Overlo4dCore

private let key = Data((0..<32).map { UInt8(truncatingIfNeeded: $0 &* 37 &+ 5) })

@Suite struct RecoveryCodeTests {
    @Test func aCodeGivesBackItsKey() {
        for key in [key, Data(repeating: 0, count: 32), Data(repeating: 255, count: 32)] {
            #expect(RecoveryCode.key(from: RecoveryCode.string(for: key)) == key)
        }
    }

    @Test func typingItLooselyStillWorks() {
        let typed = RecoveryCode.string(for: Data(repeating: 0, count: 32)).lowercased()
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "0", with: "o")
        #expect(RecoveryCode.key(from: typed) == Data(repeating: 0, count: 32))
    }

    @Test func mistakesAreCaught() {
        let code = RecoveryCode.string(for: key)
        let wrongFirst = (code.first == "A" ? "B" : "A") + code.dropFirst()
        #expect(RecoveryCode.key(from: wrongFirst) == nil)
        #expect(RecoveryCode.key(from: String(code.dropLast())) == nil)
        #expect(RecoveryCode.key(from: "") == nil)
    }
}

#if canImport(CryptoKit)
@Suite struct SealedSyncCipherTests {
    @Test func opensOnlyWithTheSameKeyAndID() throws {
        let cipher = try #require(SealedSyncCipher(key: key))
        let sealed = try cipher.seal(Data("squat".utf8), id: "a")
        #expect(try cipher.open(sealed, id: "a") == Data("squat".utf8))
        #expect(throws: (any Error).self) { try cipher.open(sealed, id: "b") }
        let other = try #require(SealedSyncCipher(key: SealedSyncCipher.newKey()))
        #expect(throws: (any Error).self) { try other.open(sealed, id: "a") }
    }

    @Test func recordNamesAreStableAndRevealNothing() throws {
        let cipher = try #require(SealedSyncCipher(key: key))
        let name = cipher.recordID(for: "food.json/water/2026-12-01")
        #expect(name == cipher.recordID(for: "food.json/water/2026-12-01"))
        #expect(name.count == 64)
        #expect(!name.contains("water"))
    }

    @Test func aWrongSizedKeyIsRejected() {
        #expect(SealedSyncCipher(key: Data([1, 2, 3])) == nil)
    }
}
#endif
