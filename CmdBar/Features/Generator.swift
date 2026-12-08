import Foundation
import Security

nonisolated enum GeneratorSubcommand: String, CaseIterable, Identifiable, Sendable {
    case string
    case pin
    case uuid
    case hex

    var id: String { rawValue }

    var title: String {
        switch self {
        case .string: return "Generator: String"
        case .pin: return "Generator: PIN"
        case .uuid: return "Generator: UUID"
        case .hex: return "Generator: Hex"
        }
    }

    var subtitle: String {
        switch self {
        case .string: return "Generate a secure random string"
        case .pin: return "Generate a numeric PIN"
        case .uuid: return "Generate a UUID v4"
        case .hex: return "Generate a random hexadecimal string"
        }
    }

    var symbolName: String {
        switch self {
        case .string: return "key"
        case .pin: return "number"
        case .uuid: return "barcode"
        case .hex: return "number.square"
        }
    }

    var keywords: [String] {
        switch self {
        case .string: return ["random", "string", "password", "pw", "pass", "token", "rand", "generate"]
        case .pin: return ["pin", "code", "digits", "number", "numeric", "generate"]
        case .uuid: return ["uuid", "guid", "id", "generate"]
        case .hex: return ["hex", "hexadecimal", "hash", "generate"]
        }
    }

    var acceptsLength: Bool {
        self != .uuid
    }

    func defaultLength(from options: GeneratorOptions) -> Int {
        switch self {
        case .string: return options.stringLength
        case .pin: return options.pinLength
        case .hex: return options.hexLength
        case .uuid: return 36
        }
    }

    func generate(lengthOverride: Int? = nil, options: GeneratorOptions) -> String {
        switch self {
        case .string:
            return Generator.generateString(options: options, lengthOverride: lengthOverride)
        case .pin:
            return Generator.generatePIN(length: lengthOverride ?? options.pinLength)
        case .uuid:
            return Generator.generateUUID()
        case .hex:
            return Generator.generateHex(length: lengthOverride ?? options.hexLength)
        }
    }
}

nonisolated struct Generator {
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

    static func generateString(options: GeneratorOptions, lengthOverride: Int? = nil) -> String {
        let length = lengthOverride ?? options.stringLength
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
