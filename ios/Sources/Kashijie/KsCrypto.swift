import Foundation
import Security

/// 请求签名用的 RSA 加密（站方 JS 照抄）。
///
/// 来源：`site/probe/pubkey.pem`（4096 bit RSA 公钥），与主 bundle
/// `index.07914ae8.js` 模块 4f97 `requestEncrypt` 里内嵌的公钥
/// 逐字节一致；加密方式 JSEncrypt 同款：RSA/ECB/PKCS1Padding，
/// 明文 = 参数 JSON 字符串（UTF-8），输出 base64。
/// 2026-12-07 经上海隧道实测：Node crypto.publicEncrypt
/// （RSA_PKCS1_PADDING）对同一公钥加密后调 `POST api/admin/captcha`
/// 返回 code 0——服务端认标准 PKCS#1 v1.5，Swift 的
/// SecKeyCreateEncryptedData(.rsaEncryptionPKCS1) 是同一算法。
///
/// 注意：4096 bit 密钥一次最多加密 501 字节明文（512-11）；
/// 本 App 的签名参数 JSON 都远小于这个值；超长时返回 nil，
/// 调用方按网络错误处理，不静默改算法。
enum KsCrypto {
    /// 站方请求加密公钥（SPKI DER 的 base64，见 site/probe/pubkey.pem）。
    /// 只放公钥——解密用的私钥在服务端，App 不需要也不持有。
    private static let publicKeyDERBase64 =
        "MIICIjANBgkqhkiG9w0BAQEFAAOCAg8AMIICCgKCAgEAwo5nKH5S5/7N1E+XE5U+mccsSVmuVIyABF1NFQcad9kbH92vy4+aS52lfbCwRJ1niBf9QGGzWsMmKwMI2CP8nkWXOAug6Aqud7NrLCiLDMAyYQOaUH6/eBG35Pb1pkSTgQ2mX/7OYe4pI7fHUc8OylS1Gop3jufC6hoB6FXAz2FTBEUhNa7yyl5sKO9YAjrLk7rbSHqS4M+T9CjS0c0ORjR8tPSqgMAdxpNNdPfzpm7h7jxCYQfid/Z+tG6YYluDFtvKJhbG/Y4C/q+jlxZ4DittnGVwGuCXUQ8ZkRKEsCRjLIvpDGycyLJY6S8RvliVG19sc0hYlUw9uzfxvmxqPMLvxxuqN6AOnV2aYGm+Rj1t8zBbq7PBwrEAFagElc+7WYsRrL74kDkQZK+Rg7XbQkwgatErZZmqcENFQhfp7uBqRn7RZvg2pux6W9q3b9qmZD0Wy/QNQfRsluZB/ItHXZVouJaC11tu30E1yLmBhPK/l0ixwEEloOk34gVror+j+7Ta9e6RqOL9p5W7EnN0imytso/Pe307OvNUfsWtgyturSvmFuWtq+uBco0BdqtQiXluqfLUdZ6UChHOTd4ulyb/XE3vmoGr1qP1b7pi83dDTBBPVG+pF3T1auL5AG7Hyu0i1ImAZqr5BwfVSSI34FqLnlluTcJwD66QeBBOyrsCAwEAAQ=="

    private static var cachedKey: SecKey?

    private static func publicKey() -> SecKey? {
        if let cachedKey { return cachedKey }
        guard let der = Data(base64Encoded: publicKeyDERBase64) else { return nil }
        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
            kSecAttrKeyClass as String: kSecAttrKeyClassPublic,
            kSecAttrKeySizeInBits as String: 4096,
        ]
        var error: Unmanaged<CFError>?
        guard let key = SecKeyCreateWithData(der as CFData, attributes as CFDictionary, &error) else {
            return nil
        }
        cachedKey = key
        return key
    }

    /// 对参数 JSON 字符串做 RSA/PKCS#1 v1.5 加密，返回 base64。
    /// JS 的 decodeURI 对 base64 字符是 no-op，这里直接返回 base64。
    static func encryptSign(plaintext: String) -> String? {
        guard let key = publicKey(),
              let plainData = plaintext.data(using: .utf8) else { return nil }
        var error: Unmanaged<CFError>?
        guard let cipher = SecKeyCreateEncryptedData(key, .rsaEncryptionPKCS1, plainData as CFData, &error) else {
            return nil
        }
        return (cipher as Data).base64EncodedString()
    }
}
