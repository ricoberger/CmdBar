import Foundation

nonisolated struct ParsedColor: Equatable, Sendable {
    let red: Double   // 0...1
    let green: Double // 0...1
    let blue: Double  // 0...1
    let alpha: Double // 0...1

    init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
        self.alpha = min(max(alpha, 0), 1)
    }

    var hasAlpha: Bool { alpha < 0.9995 }

    var rByte: Int { Int((red * 255.0).rounded()) }
    var gByte: Int { Int((green * 255.0).rounded()) }
    var bByte: Int { Int((blue * 255.0).rounded()) }
    var aByte: Int { Int((alpha * 255.0).rounded()) }

    var hexString: String {
        if hasAlpha {
            return String(format: "#%02X%02X%02X%02X", rByte, gByte, bByte, aByte)
        }
        return String(format: "#%02X%02X%02X", rByte, gByte, bByte)
    }

    var rgbString: String {
        if hasAlpha {
            return "rgba(\(rByte), \(gByte), \(bByte), \(Self.formatAlpha(alpha)))"
        }
        return "rgb(\(rByte), \(gByte), \(bByte))"
    }

    var hsl: (h: Double, s: Double, l: Double) {
        let maxC = max(red, green, blue)
        let minC = min(red, green, blue)
        let delta = maxC - minC
        let l = (maxC + minC) / 2.0

        guard delta > 1e-9 else { return (0, 0, l) }

        let s = delta / (1.0 - abs(2.0 * l - 1.0))
        var h: Double
        if maxC == red {
            h = ((green - blue) / delta).truncatingRemainder(dividingBy: 6.0)
        } else if maxC == green {
            h = ((blue - red) / delta) + 2.0
        } else {
            h = ((red - green) / delta) + 4.0
        }
        h *= 60.0
        if h < 0 { h += 360.0 }
        return (h, s, l)
    }

    var hslString: String {
        let (h, s, l) = hsl
        let hInt = Int(h.rounded()) % 360
        let sInt = Int((s * 100.0).rounded())
        let lInt = Int((l * 100.0).rounded())
        if hasAlpha {
            return "hsla(\(hInt), \(sInt)%, \(lInt)%, \(Self.formatAlpha(alpha)))"
        }
        return "hsl(\(hInt), \(sInt)%, \(lInt)%)"
    }

    var hsb: (h: Double, s: Double, b: Double) {
        let maxC = max(red, green, blue)
        let minC = min(red, green, blue)
        let delta = maxC - minC
        let b = maxC
        let s = maxC > 1e-9 ? delta / maxC : 0
        guard delta > 1e-9 else { return (0, 0, b) }

        var h: Double
        if maxC == red {
            h = ((green - blue) / delta).truncatingRemainder(dividingBy: 6.0)
        } else if maxC == green {
            h = ((blue - red) / delta) + 2.0
        } else {
            h = ((red - green) / delta) + 4.0
        }
        h *= 60.0
        if h < 0 { h += 360.0 }
        return (h, s, b)
    }

    var hsbString: String {
        let (h, s, b) = hsb
        let hInt = Int(h.rounded()) % 360
        let sInt = Int((s * 100.0).rounded())
        let bInt = Int((b * 100.0).rounded())
        return "hsb(\(hInt), \(sInt)%, \(bInt)%)"
    }

    var oklch: (l: Double, c: Double, h: Double) {
        let lr = Self.srgbToLinear(red)
        let lg = Self.srgbToLinear(green)
        let lb = Self.srgbToLinear(blue)

        let l = 0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb
        let m = 0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb
        let s = 0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb

        let l_ = cbrt(l)
        let m_ = cbrt(m)
        let s_ = cbrt(s)

        let okL = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_
        let okA = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_
        let okB = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_

        let c = sqrt(okA * okA + okB * okB)
        var h = atan2(okB, okA) * 180.0 / .pi
        if h < 0 { h += 360.0 }
        if c < 1e-6 { h = 0 }
        return (max(0, min(1, okL)), max(0, c), h)
    }

    var oklchString: String {
        let (l, c, h) = oklch
        let base = String(format: "%.3f %.3f %.1f", l, c, h)
        if hasAlpha {
            return "oklch(\(base) / \(Self.formatAlpha(alpha)))"
        }
        return "oklch(\(base))"
    }

    var cmyk: (c: Double, m: Double, y: Double, k: Double) {
        let k = 1.0 - max(red, green, blue)
        guard k < 0.999999 else { return (0, 0, 0, 1) }
        let c = (1.0 - red - k) / (1.0 - k)
        let m = (1.0 - green - k) / (1.0 - k)
        let y = (1.0 - blue - k) / (1.0 - k)
        return (c, m, y, k)
    }

    var cmykString: String {
        let (c, m, y, k) = cmyk
        return "cmyk(\(Int((c * 100).rounded()))%, \(Int((m * 100).rounded()))%, \(Int((y * 100).rounded()))%, \(Int((k * 100).rounded()))%)"
    }

    var swiftUIString: String {
        let base = String(format: "red: %.3f, green: %.3f, blue: %.3f", red, green, blue)
        if hasAlpha {
            return "Color(\(base), opacity: \(Self.formatAlpha(alpha)))"
        }
        return "Color(\(base))"
    }

    var flutterString: String {
        String(format: "Color(0x%02X%02X%02X%02X)", aByte, rByte, gByte, bByte)
    }

    /// WCAG 2.1 relative luminance (for opaque color; alpha is composited over white/black when computing contrast).
    func contrastRatio(against background: ParsedColor) -> Double {
        let compR = red * alpha + background.red * (1.0 - alpha)
        let compG = green * alpha + background.green * (1.0 - alpha)
        let compB = blue * alpha + background.blue * (1.0 - alpha)
        let l1 = Self.relativeLuminance(r: compR, g: compG, b: compB)
        let l2 = Self.relativeLuminance(r: background.red, g: background.green, b: background.blue)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    var contrastOnWhite: Double {
        contrastRatio(against: ParsedColor(red: 1, green: 1, blue: 1))
    }

    var contrastOnBlack: Double {
        contrastRatio(against: ParsedColor(red: 0, green: 0, blue: 0))
    }

    static func wcagBadge(for ratio: Double) -> String {
        if ratio >= 7.0 { return "AAA" }
        if ratio >= 4.5 { return "AA" }
        if ratio >= 3.0 { return "AA Large" }
        return "Fail"
    }

    private static func relativeLuminance(r: Double, g: Double, b: Double) -> Double {
        0.2126 * srgbToLinear(r) + 0.7152 * srgbToLinear(g) + 0.0722 * srgbToLinear(b)
    }

    static func srgbToLinear(_ c: Double) -> Double {
        c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    static func linearToSRGB(_ c: Double) -> Double {
        let clamped = min(max(c, 0), 1)
        return clamped <= 0.0031308 ? 12.92 * clamped : 1.055 * pow(clamped, 1.0 / 2.4) - 0.055
    }

    private static func formatAlpha(_ a: Double) -> String {
        let rounded = (a * 100.0).rounded() / 100.0
        if rounded == 1.0 { return "1" }
        if rounded == 0.0 { return "0" }
        let formatted = String(format: "%.2f", rounded)
        return formatted.hasSuffix("0") ? String(formatted.dropLast()) : formatted
    }
}

nonisolated struct ColorFormatItem: Identifiable, Equatable, Sendable {
    let id: String
    let label: String
    let value: String
}

nonisolated struct ColorConversionOutput: Equatable, Sendable {
    let color: ParsedColor
    let cssName: String?
    let items: [ColorFormatItem]
}

nonisolated enum ColorConverter {
    static let title = "Color Converter"
    static let subtitle = "Convert HEX, RGB, HSL, HSB, OKLCH, CMYK, SwiftUI, and pick screen colors"
    static let symbolName = "paintpalette"
    static let searchPlaceholder = "Color (e.g. #3B82F6, rgb(59, 130, 246), coral)…"
    static let keywords = [
        "color", "colour", "hex", "rgb", "rgba", "hsl", "hsla", "hsb", "hsv",
        "oklch", "cmyk", "picker", "eyedropper", "swatch", "wcag", "contrast",
    ]

    static func parse(_ input: String) -> ParsedColor? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let lower = trimmed.lowercased()

        if let hex = cssNamedColors[lower], let color = parseHex(hex) {
            return color
        }
        if let color = parseHex(trimmed) {
            return color
        }
        if let color = parseFunctional(lower) {
            return color
        }
        return nil
    }

    static func convert(_ input: String) -> ColorConversionOutput? {
        guard let color = parse(input) else { return nil }
        let exactName = cssName(for: color)
        let items: [ColorFormatItem] = [
            ColorFormatItem(id: "color-hex", label: "HEX", value: color.hexString),
            ColorFormatItem(id: "color-rgb", label: "RGB", value: color.rgbString),
            ColorFormatItem(id: "color-hsl", label: "HSL", value: color.hslString),
            ColorFormatItem(id: "color-hsb", label: "HSB / HSV", value: color.hsbString),
            ColorFormatItem(id: "color-oklch", label: "OKLCH", value: color.oklchString),
            ColorFormatItem(id: "color-cmyk", label: "CMYK", value: color.cmykString),
            ColorFormatItem(id: "color-swiftui", label: "SwiftUI", value: color.swiftUIString),
            ColorFormatItem(id: "color-flutter", label: "Flutter", value: color.flutterString),
        ]
        return ColorConversionOutput(color: color, cssName: exactName, items: items)
    }

    static func cssName(for color: ParsedColor) -> String? {
        guard !color.hasAlpha else { return nil }
        let hex = color.hexString.lowercased()
        return cssNamedColors.first { $0.value == hex }?.key
    }

    // MARK: - HEX Parsing

    private static func parseHex(_ raw: String) -> ParsedColor? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") {
            s.removeFirst()
        } else if s.lowercased().hasPrefix("0x") {
            s.removeFirst(2)
        }

        guard [3, 4, 6, 8].contains(s.count),
              s.allSatisfy({ $0.isHexDigit })
        else { return nil }

        let chars = Array(s)
        func byte(_ h1: Character, _ h2: Character) -> Double? {
            guard let val = Int(String([h1, h2]), radix: 16) else { return nil }
            return Double(val) / 255.0
        }

        switch chars.count {
        case 3:
            guard let r = byte(chars[0], chars[0]),
                  let g = byte(chars[1], chars[1]),
                  let b = byte(chars[2], chars[2])
            else { return nil }
            return ParsedColor(red: r, green: g, blue: b)
        case 4:
            guard let r = byte(chars[0], chars[0]),
                  let g = byte(chars[1], chars[1]),
                  let b = byte(chars[2], chars[2]),
                  let a = byte(chars[3], chars[3])
            else { return nil }
            return ParsedColor(red: r, green: g, blue: b, alpha: a)
        case 6:
            guard let r = byte(chars[0], chars[1]),
                  let g = byte(chars[2], chars[3]),
                  let b = byte(chars[4], chars[5])
            else { return nil }
            return ParsedColor(red: r, green: g, blue: b)
        case 8:
            guard let r = byte(chars[0], chars[1]),
                  let g = byte(chars[2], chars[3]),
                  let b = byte(chars[4], chars[5]),
                  let a = byte(chars[6], chars[7])
            else { return nil }
            return ParsedColor(red: r, green: g, blue: b, alpha: a)
        default:
            return nil
        }
    }

    // MARK: - Functional CSS / Color Parsing

    private static func parseFunctional(_ lower: String) -> ParsedColor? {
        guard let openIdx = lower.firstIndex(of: "("), lower.hasSuffix(")") else { return nil }
        let fn = String(lower[..<openIdx]).trimmingCharacters(in: .whitespaces)
        let inner = String(lower[lower.index(after: openIdx)..<lower.index(before: lower.endIndex)])

        // Split by commas, spaces, or `/`
        let normalized = inner
            .replacingOccurrences(of: "/", with: " ")
            .replacingOccurrences(of: ",", with: " ")
        let tokens = normalized.split(whereSeparator: \.isWhitespace).map(String.init)

        switch fn {
        case "rgb", "rgba":
            guard tokens.count == 3 || tokens.count == 4,
                  let r = parseRGBComponent(tokens[0]),
                  let g = parseRGBComponent(tokens[1]),
                  let b = parseRGBComponent(tokens[2])
            else { return nil }
            let a = tokens.count == 4 ? parseAlphaComponent(tokens[3]) : 1.0
            guard let a else { return nil }
            return ParsedColor(red: r, green: g, blue: b, alpha: a)

        case "hsl", "hsla":
            guard tokens.count == 3 || tokens.count == 4,
                  let h = parseAngle(tokens[0]),
                  let s = parsePercentOrUnit(tokens[1]),
                  let l = parsePercentOrUnit(tokens[2])
            else { return nil }
            let a = tokens.count == 4 ? parseAlphaComponent(tokens[3]) : 1.0
            guard let a else { return nil }
            return fromHSL(h: h, s: s, l: l, a: a)

        case "hsb", "hsv", "hsba", "hsva":
            guard tokens.count == 3 || tokens.count == 4,
                  let h = parseAngle(tokens[0]),
                  let s = parsePercentOrUnit(tokens[1]),
                  let b = parsePercentOrUnit(tokens[2])
            else { return nil }
            let a = tokens.count == 4 ? parseAlphaComponent(tokens[3]) : 1.0
            guard let a else { return nil }
            return fromHSB(h: h, s: s, b: b, a: a)

        case "oklch":
            guard tokens.count == 3 || tokens.count == 4,
                  let l = parsePercentOrUnit(tokens[0]),
                  let c = Double(tokens[1]), c >= 0,
                  let h = parseAngle(tokens[2])
            else { return nil }
            let a = tokens.count == 4 ? parseAlphaComponent(tokens[3]) : 1.0
            guard let a else { return nil }
            return fromOKLCH(l: l, c: c, h: h, a: a)

        case "cmyk":
            guard tokens.count == 4,
                  let c = parsePercentOrUnit(tokens[0]),
                  let m = parsePercentOrUnit(tokens[1]),
                  let y = parsePercentOrUnit(tokens[2]),
                  let k = parsePercentOrUnit(tokens[3])
            else { return nil }
            let r = (1.0 - c) * (1.0 - k)
            let g = (1.0 - m) * (1.0 - k)
            let b = (1.0 - y) * (1.0 - k)
            return ParsedColor(red: r, green: g, blue: b)

        default:
            return nil
        }
    }

    private static func parseRGBComponent(_ token: String) -> Double? {
        if token.hasSuffix("%"), let val = Double(token.dropLast()) {
            guard val >= 0 && val <= 100 else { return nil }
            return val / 100.0
        }
        guard let val = Double(token), val >= 0 && val <= 255 else { return nil }
        return val / 255.0
    }

    private static func parseAlphaComponent(_ token: String) -> Double? {
        if token.hasSuffix("%"), let val = Double(token.dropLast()) {
            guard val >= 0 && val <= 100 else { return nil }
            return val / 100.0
        }
        guard let val = Double(token), val >= 0 && val <= 1 else { return nil }
        return val
    }

    private static func parsePercentOrUnit(_ token: String) -> Double? {
        if token.hasSuffix("%"), let val = Double(token.dropLast()) {
            guard val >= 0 && val <= 100 else { return nil }
            return val / 100.0
        }
        guard let val = Double(token), val >= 0 && val <= 100 else { return nil }
        return val > 1.0 ? val / 100.0 : val
    }

    private static func parseAngle(_ token: String) -> Double? {
        if token.hasSuffix("deg"), let v = Double(token.dropLast(3)) { return v }
        if token.hasSuffix("rad"), let v = Double(token.dropLast(3)) { return v * 180.0 / .pi }
        if token.hasSuffix("turn"), let v = Double(token.dropLast(4)) { return v * 360.0 }
        return Double(token)
    }

    private static func fromHSL(h: Double, s: Double, l: Double, a: Double) -> ParsedColor {
        let hue = ((h.truncatingRemainder(dividingBy: 360.0)) + 360.0).truncatingRemainder(dividingBy: 360.0)
        let c = (1.0 - abs(2.0 * l - 1.0)) * s
        let x = c * (1.0 - abs((hue / 60.0).truncatingRemainder(dividingBy: 2.0) - 1.0))
        let m = l - c / 2.0
        let (r1, g1, b1): (Double, Double, Double)
        switch hue {
        case 0..<60: (r1, g1, b1) = (c, x, 0)
        case 60..<120: (r1, g1, b1) = (x, c, 0)
        case 120..<180: (r1, g1, b1) = (0, c, x)
        case 180..<240: (r1, g1, b1) = (0, x, c)
        case 240..<300: (r1, g1, b1) = (x, 0, c)
        default: (r1, g1, b1) = (c, 0, x)
        }
        return ParsedColor(red: r1 + m, green: g1 + m, blue: b1 + m, alpha: a)
    }

    private static func fromHSB(h: Double, s: Double, b: Double, a: Double) -> ParsedColor {
        let hue = ((h.truncatingRemainder(dividingBy: 360.0)) + 360.0).truncatingRemainder(dividingBy: 360.0)
        let c = b * s
        let x = c * (1.0 - abs((hue / 60.0).truncatingRemainder(dividingBy: 2.0) - 1.0))
        let m = b - c
        let (r1, g1, b1): (Double, Double, Double)
        switch hue {
        case 0..<60: (r1, g1, b1) = (c, x, 0)
        case 60..<120: (r1, g1, b1) = (x, c, 0)
        case 120..<180: (r1, g1, b1) = (0, c, x)
        case 180..<240: (r1, g1, b1) = (0, x, c)
        case 240..<300: (r1, g1, b1) = (x, 0, c)
        default: (r1, g1, b1) = (c, 0, x)
        }
        return ParsedColor(red: r1 + m, green: g1 + m, blue: b1 + m, alpha: a)
    }

    private static func fromOKLCH(l: Double, c: Double, h: Double, a: Double) -> ParsedColor {
        let hRad = h * .pi / 180.0
        let okA = c * cos(hRad)
        let okB = c * sin(hRad)

        let l_ = l + 0.3963377774 * okA + 0.2158037573 * okB
        let m_ = l - 0.1055613458 * okA - 0.0638541728 * okB
        let s_ = l - 0.0894841775 * okA - 1.2914855480 * okB

        let l3 = l_ * l_ * l_
        let m3 = m_ * m_ * m_
        let s3 = s_ * s_ * s_

        let lr = +4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3
        let lg = -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3
        let lb = -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3

        return ParsedColor(
            red: ParsedColor.linearToSRGB(lr),
            green: ParsedColor.linearToSRGB(lg),
            blue: ParsedColor.linearToSRGB(lb),
            alpha: a
        )
    }

    // MARK: - CSS Named Colors (W3C CSS Color Module Level 4)

    static let cssNamedColors: [String: String] = [
        "aliceblue": "#f0f8ff", "antiquewhite": "#faebd7", "aqua": "#00ffff", "aquamarine": "#7fffd4",
        "azure": "#f0ffff", "beige": "#f5f5dc", "bisque": "#ffe4c4", "black": "#000000",
        "blanchedalmond": "#ffebcd", "blue": "#0000ff", "blueviolet": "#8a2be2", "brown": "#a52a2a",
        "burlywood": "#deb887", "cadetblue": "#5f9ea0", "chartreuse": "#7fff00", "chocolate": "#d2691e",
        "coral": "#ff7f50", "cornflowerblue": "#6495ed", "cornsilk": "#fff8dc", "crimson": "#dc143c",
        "cyan": "#00ffff", "darkblue": "#00008b", "darkcyan": "#008b8b", "darkgoldenrod": "#b8860b",
        "darkgray": "#a9a9a9", "darkgreen": "#006400", "darkgrey": "#a9a9a9", "darkkhaki": "#bdb76b",
        "darkmagenta": "#8b008b", "darkolivegreen": "#556b2f", "darkorange": "#ff8c00", "darkorchid": "#9932cc",
        "darkred": "#8b0000", "darksalmon": "#e9967a", "darkseagreen": "#8fbc8f", "darkslateblue": "#483d8b",
        "darkslategray": "#2f4f4f", "darkslategrey": "#2f4f4f", "darkturquoise": "#00ced1", "darkviolet": "#9400d3",
        "deeppink": "#ff1493", "deepskyblue": "#00bfff", "dimgray": "#696969", "dimgrey": "#696969",
        "dodgerblue": "#1e90ff", "firebrick": "#b22222", "floralwhite": "#fffaf0", "forestgreen": "#228b22",
        "fuchsia": "#ff00ff", "gainsboro": "#dcdcdc", "ghostwhite": "#f8f8ff", "gold": "#ffd700",
        "goldenrod": "#daa520", "gray": "#808080", "green": "#008000", "greenyellow": "#adff2f",
        "grey": "#808080", "honeydew": "#f0fff0", "hotpink": "#ff69b4", "indianred": "#cd5c5c",
        "indigo": "#4b0082", "ivory": "#fffff0", "khaki": "#f0e68c", "lavender": "#e6e6fa",
        "lavenderblush": "#fff0f5", "lawngreen": "#7cfc00", "lemonchiffon": "#fffacd", "lightblue": "#add8e6",
        "lightcoral": "#f08080", "lightcyan": "#e0ffff", "lightgoldenrodyellow": "#fafad2", "lightgray": "#d3d3d3",
        "lightgreen": "#90ee90", "lightgrey": "#d3d3d3", "lightpink": "#ffb6c1", "lightsalmon": "#ffa07a",
        "lightseagreen": "#20b2aa", "lightskyblue": "#87cefa", "lightslategray": "#778899", "lightslategrey": "#778899",
        "lightsteelblue": "#b0c4de", "lightyellow": "#ffffe0", "lime": "#00ff00", "limegreen": "#32cd32",
        "linen": "#faf0e6", "magenta": "#ff00ff", "maroon": "#800000", "mediumaquamarine": "#66cdaa",
        "mediumblue": "#0000cd", "mediumorchid": "#ba55d3", "mediumpurple": "#9370db", "mediumseagreen": "#3cb371",
        "mediumslateblue": "#7b68ee", "mediumspringgreen": "#00fa9a", "mediumturquoise": "#48d1cc", "mediumvioletred": "#c71585",
        "midnightblue": "#191970", "mintcream": "#f5fffa", "mistyrose": "#ffe4e1", "moccasin": "#ffe4b5",
        "navajowhite": "#ffdead", "navy": "#000080", "oldlace": "#fdf5e6", "olive": "#808000",
        "olivedrab": "#6b8e23", "orange": "#ffa500", "orangered": "#ff4500", "orchid": "#da70d6",
        "palegoldenrod": "#eee8aa", "palegreen": "#98fb98", "paleturquoise": "#afeeee", "palevioletred": "#db7093",
        "papayawhip": "#ffefd5", "peachpuff": "#ffdab9", "peru": "#cd853f", "pink": "#ffc0cb",
        "plum": "#dda0dd", "powderblue": "#b0e0e6", "purple": "#800080", "rebeccapurple": "#663399",
        "red": "#ff0000", "rosybrown": "#bc8f8f", "royalblue": "#4169e1", "saddlebrown": "#8b4513",
        "salmon": "#fa8072", "sandybrown": "#f4a460", "seagreen": "#2e8b57", "seashell": "#fff5ee",
        "sienna": "#a0522d", "silver": "#c0c0c0", "skyblue": "#87ceeb", "slateblue": "#6a5acd",
        "slategray": "#708090", "slategrey": "#708090", "snow": "#fffafa", "springgreen": "#00ff7f",
        "steelblue": "#4682b4", "tan": "#d2b48c", "teal": "#008080", "thistle": "#d8bfd8",
        "tomato": "#ff6347", "turquoise": "#40e0d0", "violet": "#ee82ee", "wheat": "#f5deb3",
        "white": "#ffffff", "whitesmoke": "#f5f5f5", "yellow": "#ffff00", "yellowgreen": "#9acd32",
    ]
}
