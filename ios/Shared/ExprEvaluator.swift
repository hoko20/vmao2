/// Safe arithmetic evaluator for the numbers panel ("1+1=2 / 2").
/// Hand-written tokenizer + recursive descent — deliberately NOT
/// NSExpression(format:), which raises ObjC exceptions on malformed
/// input and would crash the keyboard extension sandbox.
enum ExprEvaluator {

    static func evaluate(_ raw: String) -> Double? {
        let sanitized = raw
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "－", with: "-")
            .replacingOccurrences(of: "＋", with: "+")
        var parser = Parser(text: sanitized)
        let value = parser.parseExpression()
        guard !parser.failed, parser.finished(),
              let v = value, v.isFinite else { return nil }
        return v
    }

    /// Renders the result the way the candidate bar shows it:
    /// integral values without a decimal tail, otherwise trimmed.
    static func format(_ value: Double) -> String {
        if value == value.rounded(), abs(value) < 1e12 {
            return String(Int64(value))
        }
        return String(format: "%.6g", value)
    }

    private struct Lexer {
        let scalars: [Unicode.Scalar]
        var index = 0

        init(_ text: String) {
            scalars = Array(text.unicodeScalars)
        }

        var atEnd: Bool { index >= scalars.count }

        mutating func peek() -> Unicode.Scalar? {
            index < scalars.count ? scalars[index] : nil
        }

        mutating func advance() {
            index += 1
        }

        mutating func skipSpaces() {
            while let c = peek(), c == " " { advance() }
        }
    }

    private struct Parser {
        var lexer: Lexer
        var failed = false

        init(text: String) {
            lexer = Lexer(text)
        }

        /// Expression fully consumed (ignoring trailing spaces)?
        mutating func finished() -> Bool {
            lexer.skipSpaces()
            return lexer.atEnd
        }

        private mutating func fail() -> Double? {
            failed = true
            return nil
        }

        /// expr := term (('+' | '-') term)*
        mutating func parseExpression() -> Double? {
            guard var left = parseTerm() else { return fail() }
            while true {
                lexer.skipSpaces()
                guard let c = lexer.peek(), c == "+" || c == "-" else { break }
                lexer.advance()
                guard let right = parseTerm() else { return fail() }
                left = c == "+" ? left + right : left - right
            }
            return left
        }

        /// term := unary (('*' | '/' | '%') unary)*   ('%' = modulo)
        private mutating func parseTerm() -> Double? {
            guard var left = parseUnary() else { return nil }
            while true {
                lexer.skipSpaces()
                guard let c = lexer.peek(),
                      c == "*" || c == "/" || c == "%" else { break }
                lexer.advance()
                guard let right = parseUnary() else { return nil }
                switch c {
                case "*": left = left * right
                case "/":
                    guard right != 0 else { return fail() }
                    left = left / right
                default:
                    guard right != 0 else { return fail() }
                    left = left.truncatingRemainder(dividingBy: right)
                }
            }
            return left
        }

        /// unary := ('-' | '+')* primary
        private mutating func parseUnary() -> Double? {
            lexer.skipSpaces()
            if let c = lexer.peek(), c == "-" {
                lexer.advance()
                guard let v = parseUnary() else { return nil }
                return -v
            }
            if let c = lexer.peek(), c == "+" {
                lexer.advance()
                return parseUnary()
            }
            return parsePrimary()
        }

        /// primary := number | '(' expr ')'
        private mutating func parsePrimary() -> Double? {
            lexer.skipSpaces()
            guard let c = lexer.peek() else { return fail() }
            if c == "(" {
                lexer.advance()
                guard let v = parseExpression() else { return nil }
                lexer.skipSpaces()
                guard let close = lexer.peek(), close == ")" else { return fail() }
                lexer.advance()
                return v
            }
            // Number: digits with at most one dot, at least one digit.
            var text = ""
            var dotCount = 0
            var digitCount = 0
            while let s = lexer.peek(),
                  (s >= "0" && s <= "9") || s == "." {
                if s == "." {
                    dotCount += 1
                    if dotCount > 1 { return fail() }
                } else {
                    digitCount += 1
                }
                text.unicodeScalars.append(s)
                lexer.advance()
            }
            guard digitCount > 0, dotCount <= 1, let v = Double(text) else {
                return fail()
            }
            return v
        }
    }
}
