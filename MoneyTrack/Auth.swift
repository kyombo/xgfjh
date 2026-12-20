import Foundation
import CryptoKit
import Security

enum Auth {
    /// PBKDF2-HMAC-SHA256, one 32-byte block.
    static func pbkdf2(password: String, salt: Data, rounds: Int) -> Data {
        let key = SymmetricKey(data: Data(password.utf8))
        var block = salt
        block.append(contentsOf: [0, 0, 0, 1])
        var u = Data(HMAC<SHA256>.authenticationCode(for: block, using: key))
        var result = u
        if rounds > 1 {
            for _ in 1..<rounds {
                u = Data(HMAC<SHA256>.authenticationCode(for: u, using: key))
                for i in 0..<result.count {
                    result[i] = result[i] ^ u[i]
                }
            }
        }
        return result
    }

    static func randomSalt() -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes)
    }

    static let rounds = 20000

    static func make(username: String, password: String) -> Account {
        let salt = randomSalt()
        let h = pbkdf2(password: password, salt: salt, rounds: rounds)
        return Account(username: username, salt: salt.base64EncodedString(), hash: h.base64EncodedString())
    }

    static func verify(_ a: Account, password: String) -> Bool {
        guard let salt = Data(base64Encoded: a.salt) else { return false }
        let h = pbkdf2(password: password, salt: salt, rounds: rounds)
        return h.base64EncodedString() == a.hash
    }
}
