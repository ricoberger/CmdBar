import CryptoKit
import Foundation

nonisolated enum HashAlgorithm: String, CaseIterable, Identifiable, Sendable {
    case md5
    case sha1
    case sha256
    case sha384
    case sha512

    var id: String { rawValue }

    var label: String {
        switch self {
        case .md5: return "MD5"
        case .sha1: return "SHA-1"
        case .sha256: return "SHA-256"
        case .sha384: return "SHA-384"
        case .sha512: return "SHA-512"
        }
    }

    func displayLabel(isHMAC: Bool) -> String {
        isHMAC ? "HMAC-\(label)" : label
    }
}

nonisolated struct HashDigestItem: Identifiable, Equatable, Sendable {
    let id: String
    let algorithm: HashAlgorithm
    let label: String
    let value: String
    let isMatch: Bool
}

nonisolated enum HashCompareStatus: Equatable, Sendable {
    case none
    case matched(HashAlgorithm)
    case mismatch
}

nonisolated struct HashComputationResult: Equatable, Sendable {
    let items: [HashDigestItem]
    let compareStatus: HashCompareStatus
    let isHMAC: Bool

    static let empty = HashComputationResult(items: [], compareStatus: .none, isHMAC: false)
}

nonisolated enum HashGenerator {
    static let title = "Hash"
    static let subtitle = "Compute MD5, SHA-1, SHA-256, SHA-384, SHA-512, HMAC, and file hashes"
    static let symbolName = "number.circle"
    static let searchPlaceholder = "Text to hash or drop a file…"
    static let maxAutoFillLength = 4_000
    static let keywords = [
        "hash", "digest", "checksum", "hmac", "md5",
        "sha", "sha1", "sha-1", "sha256", "sha-256",
        "sha384", "sha-384", "sha512", "sha-512",
        "file hash", "verify", "compare",
    ]

    private static let chunkSize = 1_048_576 // 1 MiB

    /// Computes all 5 digests for UTF-8 text (with optional HMAC key and checksum comparison).
    static func compute(
        text: String,
        hmacKey: String = "",
        compareHash: String = ""
    ) -> HashComputationResult {
        guard !text.isEmpty else { return .empty }
        return compute(data: Data(text.utf8), hmacKey: hmacKey, compareHash: compareHash)
    }

    /// Computes all 5 digests for in-memory `Data`.
    static func compute(
        data: Data,
        hmacKey: String = "",
        compareHash: String = ""
    ) -> HashComputationResult {
        let isHMAC = !hmacKey.isEmpty
        let digests: [(HashAlgorithm, String)]

        if isHMAC {
            let key = SymmetricKey(data: Data(hmacKey.utf8))
            digests = [
                (.md5, hexString(HMAC<Insecure.MD5>.authenticationCode(for: data, using: key))),
                (.sha1, hexString(HMAC<Insecure.SHA1>.authenticationCode(for: data, using: key))),
                (.sha256, hexString(HMAC<SHA256>.authenticationCode(for: data, using: key))),
                (.sha384, hexString(HMAC<SHA384>.authenticationCode(for: data, using: key))),
                (.sha512, hexString(HMAC<SHA512>.authenticationCode(for: data, using: key))),
            ]
        } else {
            digests = [
                (.md5, hexString(Insecure.MD5.hash(data: data))),
                (.sha1, hexString(Insecure.SHA1.hash(data: data))),
                (.sha256, hexString(SHA256.hash(data: data))),
                (.sha384, hexString(SHA384.hash(data: data))),
                (.sha512, hexString(SHA512.hash(data: data))),
            ]
        }

        return buildResult(digests: digests, isHMAC: isHMAC, compareHash: compareHash)
    }

    /// Streams a file in 1 MiB chunks and computes all 5 digests in a single pass.
    static func computeFile(
        at url: URL,
        hmacKey: String = "",
        compareHash: String = ""
    ) throws -> HashComputationResult {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        let isHMAC = !hmacKey.isEmpty
        let digests: [(HashAlgorithm, String)]

        if isHMAC {
            let key = SymmetricKey(data: Data(hmacKey.utf8))
            var md5 = HMAC<Insecure.MD5>(key: key)
            var sha1 = HMAC<Insecure.SHA1>(key: key)
            var sha256 = HMAC<SHA256>(key: key)
            var sha384 = HMAC<SHA384>(key: key)
            var sha512 = HMAC<SHA512>(key: key)

            while true {
                let chunk = try handle.read(upToCount: chunkSize) ?? Data()
                if chunk.isEmpty { break }
                md5.update(data: chunk)
                sha1.update(data: chunk)
                sha256.update(data: chunk)
                sha384.update(data: chunk)
                sha512.update(data: chunk)
            }

            digests = [
                (.md5, hexString(md5.finalize())),
                (.sha1, hexString(sha1.finalize())),
                (.sha256, hexString(sha256.finalize())),
                (.sha384, hexString(sha384.finalize())),
                (.sha512, hexString(sha512.finalize())),
            ]
        } else {
            var md5 = Insecure.MD5()
            var sha1 = Insecure.SHA1()
            var sha256 = SHA256()
            var sha384 = SHA384()
            var sha512 = SHA512()

            while true {
                let chunk = try handle.read(upToCount: chunkSize) ?? Data()
                if chunk.isEmpty { break }
                md5.update(data: chunk)
                sha1.update(data: chunk)
                sha256.update(data: chunk)
                sha384.update(data: chunk)
                sha512.update(data: chunk)
            }

            digests = [
                (.md5, hexString(md5.finalize())),
                (.sha1, hexString(sha1.finalize())),
                (.sha256, hexString(sha256.finalize())),
                (.sha384, hexString(sha384.finalize())),
                (.sha512, hexString(sha512.finalize())),
            ]
        }

        return buildResult(digests: digests, isHMAC: isHMAC, compareHash: compareHash)
    }

    /// Re-evaluates `compareHash` against already-computed items without re-hashing
    /// (useful when updating the Compare field for a large hashed file).
    static func applyComparison(
        to result: HashComputationResult,
        compareHash: String
    ) -> HashComputationResult {
        guard !result.items.isEmpty else { return .empty }
        let digests = result.items.map { ($0.algorithm, $0.value) }
        return buildResult(digests: digests, isHMAC: result.isHMAC, compareHash: compareHash)
    }

    static func sanitizedAutoFill(_ raw: String) -> String? {
        guard !raw.isEmpty, raw.count <= maxAutoFillLength else { return nil }
        return raw
    }

    private static func buildResult(
        digests: [(HashAlgorithm, String)],
        isHMAC: Bool,
        compareHash: String
    ) -> HashComputationResult {
        let normalizedCompare = compareHash
            .filter { !$0.isWhitespace && !$0.isNewline }
            .lowercased()

        var matchedAlgorithm: HashAlgorithm?
        let items: [HashDigestItem] = digests.map { algorithm, value in
            let isMatch = !normalizedCompare.isEmpty && value == normalizedCompare
            if isMatch {
                matchedAlgorithm = algorithm
            }
            return HashDigestItem(
                id: "hash-\(algorithm.rawValue)",
                algorithm: algorithm,
                label: algorithm.displayLabel(isHMAC: isHMAC),
                value: value,
                isMatch: isMatch
            )
        }

        let status: HashCompareStatus
        if normalizedCompare.isEmpty {
            status = .none
        } else if let matched = matchedAlgorithm {
            status = .matched(matched)
        } else {
            status = .mismatch
        }

        return HashComputationResult(items: items, compareStatus: status, isHMAC: isHMAC)
    }

    private static func hexString<S: Sequence>(_ bytes: S) -> String where S.Element == UInt8 {
        bytes.map { String(format: "%02x", $0) }.joined()
    }
}
