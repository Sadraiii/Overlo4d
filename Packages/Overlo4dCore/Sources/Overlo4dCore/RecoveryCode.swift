import Foundation

/// The sync key written out for a person to keep: base-32 in groups of four, with a check group that
/// catches typing mistakes. Letters that look like digits (I, L, O) are read as those digits.
public enum RecoveryCode {
    public static let keyLength = 32

    private static let alphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")
    private static let checkLength = 4

    public static func string(for key: Data) -> String {
        let text = encode(key) + check(key)
        return stride(from: 0, to: text.count, by: 4)
            .map { String(Array(text)[$0..<min($0 + 4, text.count)]) }
            .joined(separator: "-")
    }

    /// The key in a typed code, or nil when the code is incomplete or mistyped.
    public static func key(from code: String) -> Data? {
        let cleaned = code.uppercased()
            .filter { !$0.isWhitespace && $0 != "-" }
            .map { character -> Character in
                switch character {
                case "O": "0"
                case "I", "L": "1"
                default: character
                }
            }
        let bodyLength = (keyLength * 8 + 4) / 5
        guard cleaned.count == bodyLength + checkLength,
              let key = decode(cleaned.prefix(bodyLength)),
              String(cleaned.suffix(checkLength)) == check(key) else { return nil }
        return key
    }

    private static func encode(_ data: Data) -> String {
        var buffer = 0
        var bits = 0
        var result = ""
        for byte in data {
            buffer = (buffer << 8) | Int(byte)
            bits += 8
            while bits >= 5 {
                bits -= 5
                result.append(alphabet[(buffer >> bits) & 31])
            }
            buffer &= (1 << bits) - 1
        }
        if bits > 0 { result.append(alphabet[(buffer << (5 - bits)) & 31]) }
        return result
    }

    private static func decode(_ text: some Sequence<Character>) -> Data? {
        var buffer = 0
        var bits = 0
        var result = Data()
        for character in text {
            guard let value = alphabet.firstIndex(of: character) else { return nil }
            buffer = (buffer << 5) | value
            bits += 5
            if bits >= 8 {
                bits -= 8
                result.append(UInt8((buffer >> bits) & 255))
            }
            buffer &= (1 << bits) - 1
        }
        // The last character only carries padding, which must be zero.
        return result.count == keyLength && buffer == 0 ? result : nil
    }

    /// Twenty bits of an FNV-1a hash: a typo check, not a secret.
    private static func check(_ key: Data) -> String {
        var hash: UInt32 = 0x811c_9dc5
        for byte in key {
            hash ^= UInt32(byte)
            hash &*= 0x0100_0193
        }
        return String((0..<checkLength).map { alphabet[Int((hash >> ($0 * 5)) & 31)] })
    }
}
