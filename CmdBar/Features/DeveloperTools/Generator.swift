import Foundation
import Security

nonisolated enum UUIDVersion: String, CaseIterable, Identifiable, Sendable {
    case v4
    case v7

    var id: String { rawValue }

    var title: String {
        switch self {
        case .v4: return "UUID v4"
        case .v7: return "UUID v7"
        }
    }
}

nonisolated enum GeneratorSubcommand: String, CaseIterable, Identifiable, Sendable {
    case string
    case pin
    case uuid
    case hex
    case lorem

    var id: String { rawValue }

    var title: String {
        switch self {
        case .string: return "Generate String"
        case .pin: return "Generate PIN"
        case .uuid: return "Generate UUID"
        case .hex: return "Generate Hex"
        case .lorem: return "Lorem Ipsum"
        }
    }

    var subtitle: String {
        switch self {
        case .string: return "Generate a secure random string"
        case .pin: return "Generate a numeric PIN"
        case .uuid: return "Generate a UUID (v4 or v7)"
        case .hex: return "Generate a random hexadecimal string"
        case .lorem: return "Generate placeholder Lorem Ipsum text"
        }
    }

    var symbolName: String {
        switch self {
        case .string: return "key"
        case .pin: return "number"
        case .uuid: return "barcode"
        case .hex: return "number.square"
        case .lorem: return "text.alignleft"
        }
    }

    var keywords: [String] {
        switch self {
        case .string: return ["random", "string", "password", "pw", "pass", "token", "rand", "generate", "generator"]
        case .pin: return ["pin", "code", "digits", "number", "numeric", "generate", "generator"]
        case .uuid: return ["uuid", "uuid4", "uuid7", "v4", "v7", "guid", "id", "generate", "generator"]
        case .hex: return ["hex", "hexadecimal", "hash", "generate", "generator"]
        case .lorem: return ["lorem", "ipsum", "text", "placeholder", "dummy", "words", "generate", "generator"]
        }
    }

    var acceptsLength: Bool {
        self != .uuid
    }

    var supportsRegenerate: Bool {
        self != .lorem
    }

    var maxLength: Int {
        self == .lorem ? Generator.maxLoremWords : Generator.maxLength
    }

    func defaultLength(from options: GeneratorOptions) -> Int {
        switch self {
        case .string: return options.stringLength
        case .pin: return options.pinLength
        case .hex: return options.hexLength
        case .lorem: return options.loremWords
        case .uuid: return 36
        }
    }

    func generate(
        lengthOverride: Int? = nil,
        uuidVersion: UUIDVersion = .v4,
        options: GeneratorOptions
    ) -> String {
        switch self {
        case .string:
            return Generator.generateString(options: options, lengthOverride: lengthOverride)
        case .pin:
            return Generator.generatePIN(length: lengthOverride ?? options.pinLength)
        case .uuid:
            return Generator.generateUUID(version: uuidVersion)
        case .hex:
            return Generator.generateHex(length: lengthOverride ?? options.hexLength)
        case .lorem:
            return Generator.generateLoremIpsum(words: lengthOverride ?? options.loremWords)
        }
    }
}

nonisolated struct Generator {
    static let minLength = 1
    static let maxLength = 256
    static var maxLoremWords: Int { loremOriginalWords.count }

    private static let loremOriginalWords: [String] = {
        let text = """
        Lorem ipsum dolor sit amet, consetetur sadipscing elitr, sed diam nonumy eirmod tempor invidunt ut labore et dolore magna aliquyam erat, sed diam voluptua. At vero eos et accusam et justo duo dolores et ea rebum. Stet clita kasd gubergren, no sea takimata sanctus est Lorem ipsum dolor sit amet. Lorem ipsum dolor sit amet, consetetur sadipscing elitr, sed diam nonumy eirmod tempor invidunt ut labore et dolore magna aliquyam erat, sed diam voluptua. At vero eos et accusam et justo duo dolores et ea rebum. Stet clita kasd gubergren, no sea takimata sanctus est Lorem ipsum dolor sit amet. Lorem ipsum dolor sit amet, consetetur sadipscing elitr, sed diam nonumy eirmod tempor invidunt ut labore et dolore magna aliquyam erat, sed diam voluptua. At vero eos et accusam et justo duo dolores et ea rebum. Stet clita kasd gubergren, no sea takimata sanctus est Lorem ipsum dolor sit amet.
        Duis autem vel eum iriure dolor in hendrerit in vulputate velit esse molestie consequat, vel illum dolore eu feugiat nulla facilisis at vero eros et accumsan et iusto odio dignissim qui blandit praesent luptatum zzril delenit augue duis dolore te feugait nulla facilisi. Lorem ipsum dolor sit amet, consectetuer adipiscing elit, sed diam nonummy nibh euismod tincidunt ut laoreet dolore magna aliquam erat volutpat.
        Ut wisi enim ad minim veniam, quis nostrud exerci tation ullamcorper suscipit lobortis nisl ut aliquip ex ea commodo consequat. Duis autem vel eum iriure dolor in hendrerit in vulputate velit esse molestie consequat, vel illum dolore eu feugiat nulla facilisis at vero eros et accumsan et iusto odio dignissim qui blandit praesent luptatum zzril delenit augue duis dolore te feugait nulla facilisi.
        Nam liber tempor cum soluta nobis eleifend option congue nihil imperdiet doming id quod mazim placerat facer possim assum. Lorem ipsum dolor sit amet, consectetuer adipiscing elit, sed diam nonummy nibh euismod tincidunt ut laoreet dolore magna aliquam erat volutpat. Ut wisi enim ad minim veniam, quis nostrud exerci tation ullamcorper suscipit lobortis nisl ut aliquip ex ea commodo consequat.
        Duis autem vel eum iriure dolor in hendrerit in vulputate velit esse molestie consequat, vel illum dolore eu feugiat nulla facilisis.
        At vero eos et accusam et justo duo dolores et ea rebum. Stet clita kasd gubergren, no sea takimata sanctus est Lorem ipsum dolor sit amet. Lorem ipsum dolor sit amet, consetetur sadipscing elitr, sed diam nonumy eirmod tempor invidunt ut labore et dolore magna aliquyam erat, sed diam voluptua. At vero eos et accusam et justo duo dolores et ea rebum. Stet clita kasd gubergren, no sea takimata sanctus est Lorem ipsum dolor sit amet. Lorem ipsum dolor sit amet, consetetur sadipscing elitr, At accusam aliquyam diam diam dolore dolores duo eirmod eos erat, et nonumy sed tempor et et invidunt justo labore Stet clita ea et gubergren, kasd magna no rebum. sanctus sea sed takimata ut vero voluptua. est Lorem ipsum dolor sit amet. Lorem ipsum dolor sit amet, consetetur sadipscing elitr, sed diam nonumy eirmod tempor invidunt ut labore et dolore magna aliquyam erat.
        Consetetur sadipscing elitr, sed diam nonumy eirmod tempor invidunt ut labore et dolore magna aliquyam erat, sed diam voluptua. At vero eos et accusam et justo duo dolores et ea rebum. Stet clita kasd gubergren, no sea takimata sanctus est Lorem ipsum dolor sit amet. Lorem ipsum dolor sit amet, consetetur sadipscing elitr, sed diam nonumy eirmod tempor invidunt ut labore et dolore magna aliquyam erat, sed diam voluptua. At vero eos et accusam et justo duo dolores et ea rebum. Stet clita kasd gubergren, no sea takimata sanctus est Lorem ipsum dolor sit amet. Lorem ipsum dolor sit amet, consetetur sadipscing elitr, sed diam nonumy eirmod tempor invidunt ut labore et dolore magna aliquyam erat, sed diam voluptua. At vero eos et accusam et justo duo dolores et ea rebum. Stet clita kasd gubergren, no sea takimata sanctus est Lorem ipsum dolor sit amet.
        """
        return text.split(whereSeparator: \.isWhitespace).map(String.init)
    }()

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

    static func generateUUID(version: UUIDVersion = .v4, timestamp: Date = Date()) -> String {
        switch version {
        case .v4:
            return UUID().uuidString.lowercased()
        case .v7:
            return generateUUIDv7(timestamp: timestamp)
        }
    }

    /// Generates an RFC 9562 UUIDv7 (48-bit Unix epoch milliseconds + 74 bits of cryptographic randomness).
    static func generateUUIDv7(timestamp: Date = Date()) -> String {
        let ms = UInt64(max(0, floor(timestamp.timeIntervalSince1970 * 1000.0)))
        var bytes = [UInt8](repeating: 0, count: 16)

        // 48-bit big-endian Unix timestamp in milliseconds
        bytes[0] = UInt8((ms >> 40) & 0xff)
        bytes[1] = UInt8((ms >> 32) & 0xff)
        bytes[2] = UInt8((ms >> 24) & 0xff)
        bytes[3] = UInt8((ms >> 16) & 0xff)
        bytes[4] = UInt8((ms >> 8) & 0xff)
        bytes[5] = UInt8(ms & 0xff)

        // 80 random bits for rand_a and rand_b (version and variant bits overwritten below)
        var randomBytes = [UInt8](repeating: 0, count: 10)
        let status = SecRandomCopyBytes(kSecRandomDefault, randomBytes.count, &randomBytes)
        if status != errSecSuccess {
            var rng = SystemRandomNumberGenerator()
            for idx in 0..<randomBytes.count {
                randomBytes[idx] = UInt8.random(in: 0...255, using: &rng)
            }
        }
        for idx in 0..<10 {
            bytes[6 + idx] = randomBytes[idx]
        }

        // Version 7 (0111xxxx) and RFC 9562 variant (10xxxxxx)
        bytes[6] = (bytes[6] & 0x0f) | 0x70
        bytes[8] = (bytes[8] & 0x3f) | 0x80

        let uuid = UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
        return uuid.uuidString.lowercased()
    }

    static func generateHex(length: Int = 32) -> String {
        generate(length: length, characters: "0123456789abcdef")
    }

    static func generatePIN(length: Int = 6) -> String {
        generate(length: length, characters: "0123456789")
    }

    static func generateLoremIpsum(words: Int = 50) -> String {
        let clampedCount = min(max(words, minLength), maxLoremWords)
        var selected = Array(loremOriginalWords.prefix(clampedCount))
        guard !selected.isEmpty else { return "" }

        if var last = selected.last {
            if last.hasSuffix(",") {
                last.removeLast()
            }
            if !last.hasSuffix(".") {
                last.append(".")
            }
            selected[selected.count - 1] = last
        }

        return selected.joined(separator: " ")
    }
}
