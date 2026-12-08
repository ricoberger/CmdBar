import Foundation
import Security

nonisolated enum GeneratorSubcommand: String, CaseIterable, Identifiable, Sendable {
    case string
    case pin
    case uuid
    case hex
    case lorem

    var id: String { rawValue }

    var title: String {
        switch self {
        case .string: return "Generator: String"
        case .pin: return "Generator: PIN"
        case .uuid: return "Generator: UUID"
        case .hex: return "Generator: Hex"
        case .lorem: return "Generator: Lorem Ipsum"
        }
    }

    var subtitle: String {
        switch self {
        case .string: return "Generate a secure random string"
        case .pin: return "Generate a numeric PIN"
        case .uuid: return "Generate a UUID v4"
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
        case .string: return ["random", "string", "password", "pw", "pass", "token", "rand", "generate"]
        case .pin: return ["pin", "code", "digits", "number", "numeric", "generate"]
        case .uuid: return ["uuid", "guid", "id", "generate"]
        case .hex: return ["hex", "hexadecimal", "hash", "generate"]
        case .lorem: return ["lorem", "ipsum", "text", "placeholder", "dummy", "words", "generate"]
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

    static func generateUUID() -> String {
        UUID().uuidString.lowercased()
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
