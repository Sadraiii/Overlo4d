// CryptoKit is Apple-only, so this and its tests build on the Mac and the iPhone, not on Linux.
#if canImport(CryptoKit)
import CryptoKit
import Foundation

/// End-to-end encryption for synced records: AES-GCM with a key that never reaches the server.
public struct SealedSyncCipher: SyncCipher {
    private let encryptionKey: SymmetricKey
    private let nameKey: SymmetricKey

    public init?(key: Data) {
        guard key.count == RecoveryCode.keyLength else { return nil }
        let master = SymmetricKey(data: key)
        func derive(_ purpose: String) -> SymmetricKey {
            HKDF<SHA256>.deriveKey(inputKeyMaterial: master, info: Data(purpose.utf8), outputByteCount: 32)
        }
        encryptionKey = derive("overlo4d.sync.records")
        nameKey = derive("overlo4d.sync.names")
    }

    public static func newKey() -> Data {
        SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
    }

    /// A keyed hash, so the server can match a record without learning its file or date.
    public func recordID(for key: String) -> String {
        HMAC<SHA256>.authenticationCode(for: Data(key.utf8), using: nameKey)
            .map { String(format: "%02x", $0) }
            .joined()
    }

    /// The record's ID is authenticated too, so the server can't swap one record's contents for another's.
    public func seal(_ data: Data, id: String) throws -> Data {
        // `combined` is only nil for nonce sizes other than the default used here.
        try AES.GCM.seal(data, using: encryptionKey, authenticating: Data(id.utf8)).combined!
    }

    public func open(_ data: Data, id: String) throws -> Data {
        try AES.GCM.open(AES.GCM.SealedBox(combined: data), using: encryptionKey, authenticating: Data(id.utf8))
    }
}
#endif
