import Foundation
import Security

nonisolated struct RandomStringGenerator {
    static let minLength = 1
    static let maxLength = 256

    /// Cryptographically secure random string using rejection sampling to avoid modulo bias.
    static func generate(length: Int, characters: String) -> String {
        let clampedLength = min(max(length, minLength), maxLength)
        let pool = Array(characters)
        guard !pool.isEmpty else { return "" }

        let poolCount = pool.count
        let maxUnbiased = (256 / poolCount) * poolCount

        var result: [Character] = []
        result.reserveCapacity(clampedLength)

        var buffer = [UInt8](repeating: 0, count: 64)
        while result.count < clampedLength {
            let status = SecRandomCopyBytes(kSecRandomDefault, buffer.count, &buffer)
            guard status == errSecSuccess else {
                // Fallback to SystemRandomNumberGenerator if SecRandomCopyBytes fails
                var rng = SystemRandomNumberGenerator()
                while result.count < clampedLength {
                    result.append(pool[Int.random(in: 0..<poolCount, using: &rng)])
                }
                break
            }

            for byte in buffer {
                if Int(byte) < maxUnbiased {
                    result.append(pool[Int(byte) % poolCount])
                    if result.count == clampedLength {
                        break
                    }
                }
            }
        }

        return String(result)
    }

    static func generate(options: RandomStringOptions, lengthOverride: Int? = nil) -> String {
        let length = lengthOverride ?? options.length
        return generate(length: length, characters: options.effectiveCharacterSet)
    }

    static func generateUUID() -> String {
        UUID().uuidString.lowercased()
    }

    static func generateHex(length: Int = 32) -> String {
        generate(length: length, characters: "0123456789abcdef")
    }

    static func generatePIN(length: Int = 6) -> String {
        generate(length: length, characters: "0123456789")
    }

    /// Parses inline launcher commands like:
    /// - `rand`, `rand 32`, `rand 16 symbols`, `rand 20 alpha`, `rand 12 digits`, `rand 24 hex`
    /// - `random`, `pw`, `password`
    /// - `uuid`
    /// - `hex`, `hex 16`
    /// - `pin`, `pin 6`
    static func preview(forQuery query: String, defaults: RandomStringOptions) -> RandomStringPreview? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let tokens = trimmed.lowercased().split(separator: " ").map(String.init)
        guard let command = tokens.first else { return nil }

        switch command {
        case "uuid":
            return RandomStringPreview(
                id: "gen-uuid",
                value: generateUUID(),
                label: "UUID v4",
                subtitle: "Press ↩ to paste/copy · ⌘R to regenerate"
            )

        case "hex":
            let length = parseLength(from: tokens.dropFirst()) ?? 32
            return RandomStringPreview(
                id: "gen-hex-\(length)",
                value: generateHex(length: length),
                label: "Random Hex (\(length))",
                subtitle: "Press ↩ to paste/copy · ⌘R to regenerate"
            )

        case "pin":
            let length = parseLength(from: tokens.dropFirst()) ?? 6
            return RandomStringPreview(
                id: "gen-pin-\(length)",
                value: generatePIN(length: length),
                label: "Random PIN (\(length))",
                subtitle: "Press ↩ to paste/copy · ⌘R to regenerate"
            )

        case "rand", "random", "pw", "password", "pass":
            var opts = defaults
            var lengthOverride: Int?

            for token in tokens.dropFirst() {
                if let parsed = Int(token) {
                    lengthOverride = min(max(parsed, minLength), maxLength)
                } else {
                    switch token {
                    case "sym", "symbols", "special":
                        opts.includeSymbols = true
                    case "nosym", "nosymbols", "alnum":
                        opts.includeSymbols = false
                    case "alpha", "letters":
                        opts.includeLowercase = true
                        opts.includeUppercase = true
                        opts.includeDigits = false
                        opts.includeSymbols = false
                    case "lower":
                        opts.includeLowercase = true
                        opts.includeUppercase = false
                        opts.includeDigits = false
                        opts.includeSymbols = false
                    case "digits", "num", "numbers":
                        opts.includeLowercase = false
                        opts.includeUppercase = false
                        opts.includeDigits = true
                        opts.includeSymbols = false
                    case "hex":
                        let len = lengthOverride ?? defaults.length
                        return RandomStringPreview(
                            id: "gen-rand-hex-\(len)",
                            value: generateHex(length: len),
                            label: "Random Hex (\(len))",
                            subtitle: "Press ↩ to paste/copy · ⌘R to regenerate"
                        )
                    default:
                        break
                    }
                }
            }

            let finalLength = lengthOverride ?? opts.length
            let value = generate(options: opts, lengthOverride: finalLength)
            return RandomStringPreview(
                id: "gen-rand-\(finalLength)-\(opts.includeSymbols)",
                value: value,
                label: "Random String (\(finalLength))",
                subtitle: "Press ↩ to paste/copy · ⌘R to regenerate"
            )

        default:
            return nil
        }
    }

    private static func parseLength(from tokens: ArraySlice<String>) -> Int? {
        for token in tokens {
            if let value = Int(token) {
                return min(max(value, minLength), maxLength)
            }
        }
        return nil
    }
}
