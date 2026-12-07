import Foundation
import Security

nonisolated enum RandomStringSubcommand: String, CaseIterable, Identifiable, Sendable {
    case randomString
    case pin
    case uuid
    case hex

    var id: String { rawValue }

    var title: String {
        switch self {
        case .randomString: return "Generate String"
        case .pin: return "Generate PIN"
        case .uuid: return "Generate UUID"
        case .hex: return "Generate Hex"
        }
    }

    var subtitle: String {
        switch self {
        case .randomString: return "Generate a secure random string"
        case .pin: return "Generate a numeric PIN"
        case .uuid: return "Generate a UUID v4"
        case .hex: return "Generate a random hexadecimal string"
        }
    }

    var symbolName: String {
        switch self {
        case .randomString: return "key.fill"
        case .pin: return "number"
        case .uuid: return "barcode"
        case .hex: return "number.square"
        }
    }

    var keywords: [String] {
        switch self {
        case .randomString: return ["random", "string", "password", "pw", "pass", "token", "rand"]
        case .pin: return ["pin", "code", "digits", "number", "numeric"]
        case .uuid: return ["uuid", "guid", "id"]
        case .hex: return ["hex", "hexadecimal", "hash"]
        }
    }

    var acceptsLength: Bool {
        self != .uuid
    }

    func defaultLength(from options: RandomStringOptions) -> Int {
        switch self {
        case .randomString: return options.length
        case .pin: return options.pinLength
        case .hex: return options.hexLength
        case .uuid: return 36
        }
    }

    func generate(lengthOverride: Int? = nil, options: RandomStringOptions) -> String {
        switch self {
        case .randomString:
            return RandomStringGenerator.generate(options: options, lengthOverride: lengthOverride)
        case .pin:
            return RandomStringGenerator.generatePIN(length: lengthOverride ?? options.pinLength)
        case .uuid:
            return RandomStringGenerator.generateUUID()
        case .hex:
            return RandomStringGenerator.generateHex(length: lengthOverride ?? options.hexLength)
        }
    }
}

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
}
