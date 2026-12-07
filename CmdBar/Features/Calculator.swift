import Foundation

nonisolated struct CalculatorResult: Equatable, Sendable {
    let expression: String
    let value: Double
    let formattedValue: String
}

/// Safe, pure-Swift recursive-descent math expression evaluator.
nonisolated struct Calculator {
    static func evaluate(_ input: String) -> CalculatorResult? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let normalized = normalizePercentageOf(trimmed)
        guard let tokens = tokenize(normalized), !tokens.isEmpty else { return nil }

        // Require at least one operator, function, percentage, or constant-with-operation
        // so plain numbers like "2026" don't show up as calculator results.
        let hasComputation = tokens.contains { token in
            switch token {
            case .plus, .minus, .multiply, .divide, .power, .percent, .function:
                return true
            case .number, .constant, .leftParen, .rightParen:
                return false
            }
        }
        guard hasComputation else { return nil }

        var parser = Parser(tokens: tokens)
        guard let value = parser.parseExpression(),
              parser.isAtEnd,
              value.isFinite
        else { return nil }

        let formatted = formatResult(value)
        return CalculatorResult(expression: trimmed, value: value, formattedValue: formatted)
    }

    static func formatResult(_ value: Double) -> String {
        // Normalize -0.0 and tiny floating-point dust around integers
        let cleaned = abs(value) < 1e-12 ? 0.0 : value

        if abs(cleaned) >= 1e15 || (abs(cleaned) > 0 && abs(cleaned) < 1e-9) {
            return String(format: "%.6g", cleaned)
        }

        // Round to 10 significant fractional digits to eliminate IEEE-754 noise like 0.1 + 0.2 = 0.30000000000000004
        let rounded = (cleaned * 1e10).rounded() / 1e10
        let finalValue = abs(rounded) < 1e-12 ? 0.0 : rounded

        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 10

        return formatter.string(from: NSNumber(value: finalValue)) ?? String(finalValue)
    }

    // MARK: - Preprocessing ("15% of 200")

    private static func normalizePercentageOf(_ input: String) -> String {
        // Convert "<lhs>% of <rhs>" into "(<lhs>%) * (<rhs>)"
        guard let range = input.range(of: #"\s+of\s+"#, options: [.regularExpression, .caseInsensitive]) else {
            return input
        }
        let lhs = String(input[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
        let rhs = String(input[range.upperBound...]).trimmingCharacters(in: .whitespaces)
        guard lhs.hasSuffix("%"), !rhs.isEmpty else { return input }
        return "(\(lhs)) * (\(rhs))"
    }

    // MARK: - Tokenizer

    private enum Token: Equatable {
        case number(Double)
        case constant(Double)
        case function(String)
        case plus
        case minus
        case multiply
        case divide
        case power
        case percent
        case leftParen
        case rightParen
    }

    private static let constants: [String: Double] = [
        "pi": Double.pi,
        "π": Double.pi,
        "e": M_E,
    ]

    private static let functions: Set<String> = [
        "sqrt", "abs", "round", "floor", "ceil",
        "sin", "cos", "tan", "log", "ln",
    ]

    private static func tokenize(_ input: String) -> [Token]? {
        var tokens: [Token] = []
        let chars = Array(input)
        var i = 0

        while i < chars.count {
            let c = chars[i]

            if c.isWhitespace {
                i += 1
                continue
            }

            // Number literal
            if c.isNumber || (c == "." && i + 1 < chars.count && chars[i + 1].isNumber) {
                let start = i
                var dotCount = 0
                while i < chars.count && (chars[i].isNumber || chars[i] == ".") {
                    if chars[i] == "." {
                        dotCount += 1
                        if dotCount > 1 { return nil }
                    }
                    i += 1
                }
                let raw = String(chars[start..<i])
                guard let num = Double(raw) else { return nil }
                tokens.append(.number(num))
                continue
            }

            // Identifiers (functions / constants)
            if c.isLetter || c == "π" {
                let start = i
                while i < chars.count && (chars[i].isLetter || chars[i] == "π") {
                    i += 1
                }
                let word = String(chars[start..<i]).lowercased()
                if let constVal = constants[word] {
                    tokens.append(.constant(constVal))
                } else if functions.contains(word) {
                    tokens.append(.function(word))
                } else {
                    return nil
                }
                continue
            }

            // Operators & delimiters
            switch c {
            case "+": tokens.append(.plus)
            case "-", "−": tokens.append(.minus)
            case "*", "×": tokens.append(.multiply)
            case "/", "÷": tokens.append(.divide)
            case "^": tokens.append(.power)
            case "%": tokens.append(.percent)
            case "(": tokens.append(.leftParen)
            case ")": tokens.append(.rightParen)
            default:
                return nil
            }
            i += 1
        }

        return tokens
    }

    // MARK: - Recursive Descent Parser

    private struct Parser {
        let tokens: [Token]
        var index: Int = 0

        var isAtEnd: Bool { index >= tokens.count }
        var current: Token? { index < tokens.count ? tokens[index] : nil }

        mutating func advance() {
            index += 1
        }

        mutating func parseExpression() -> Double? {
            guard var lhs = parseTerm() else { return nil }
            while let token = current {
                switch token {
                case .plus:
                    advance()
                    guard let rhs = parseTerm() else { return nil }
                    lhs += rhs
                case .minus:
                    advance()
                    guard let rhs = parseTerm() else { return nil }
                    lhs -= rhs
                default:
                    return lhs
                }
            }
            return lhs
        }

        mutating func parseTerm() -> Double? {
            guard var lhs = parseUnary() else { return nil }
            while let token = current {
                switch token {
                case .multiply:
                    advance()
                    guard let rhs = parseUnary() else { return nil }
                    lhs *= rhs
                case .divide:
                    advance()
                    guard let rhs = parseUnary(), rhs != 0 else { return nil }
                    lhs /= rhs
                case .leftParen, .constant, .function:
                    // Implicit multiplication: e.g., 2(3+4), 2pi, 2sqrt(9)
                    guard let rhs = parseUnary() else { return nil }
                    lhs *= rhs
                default:
                    return lhs
                }
            }
            return lhs
        }

        mutating func parseUnary() -> Double? {
            if let token = current {
                switch token {
                case .plus:
                    advance()
                    return parseUnary()
                case .minus:
                    advance()
                    guard let val = parseUnary() else { return nil }
                    return -val
                default:
                    break
                }
            }
            return parsePower()
        }

        mutating func parsePower() -> Double? {
            guard var base = parsePostfix() else { return nil }
            if current == .power {
                advance()
                // Right-associative power: 2^3^2 == 2^(3^2) == 512
                guard let exponent = parseUnary() else { return nil }
                base = Foundation.pow(base, exponent)
            }
            return base
        }

        mutating func parsePostfix() -> Double? {
            guard var val = parsePrimary() else { return nil }
            while current == .percent {
                advance()
                val /= 100.0
            }
            return val
        }

        mutating func parsePrimary() -> Double? {
            guard let token = current else { return nil }

            switch token {
            case .number(let n):
                advance()
                return n

            case .constant(let c):
                advance()
                return c

            case .leftParen:
                advance()
                guard let inner = parseExpression(), current == .rightParen else { return nil }
                advance()
                return inner

            case .function(let name):
                advance()
                guard current == .leftParen else { return nil }
                advance()
                guard let arg = parseExpression(), current == .rightParen else { return nil }
                advance()
                return applyFunction(name, to: arg)

            default:
                return nil
            }
        }

        private func applyFunction(_ name: String, to x: Double) -> Double? {
            switch name {
            case "sqrt": return x >= 0 ? Foundation.sqrt(x) : nil
            case "abs": return Swift.abs(x)
            case "round": return Foundation.round(x)
            case "floor": return Foundation.floor(x)
            case "ceil": return Foundation.ceil(x)
            case "sin": return Foundation.sin(x)
            case "cos": return Foundation.cos(x)
            case "tan": return Foundation.tan(x)
            case "log": return x > 0 ? Foundation.log10(x) : nil
            case "ln": return x > 0 ? Foundation.log(x) : nil
            default: return nil
            }
        }
    }
}
