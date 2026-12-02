import XCTest

/// Garde-fou de la rédaction : chaque littéral de chaîne des trois dossiers
/// de sources (`Companion/`, `HealthCheck/`, `HealthCheckShared/`) est relu à
/// la recherche des variantes écartées — « VO2max » sans indice, « HRV »
/// (l'app dit « VFC »), et le tutoiement (l'app vouvoie partout).
///
/// Lu depuis le dépôt via `#filePath` : les tests macOS tournent hors bac à
/// sable (`CODE_SIGNING_ALLOWED=NO`).
final class UIStringLintTests: XCTestCase {
    struct Violation: Equatable, CustomStringConvertible {
        let file: String
        let line: Int
        let rule: String
        let text: String
        var description: String { "\(file):\(line) [\(rule)] « \(text) »" }
    }

    /// Une règle : un nom lisible et l'expression qui la viole.
    static let rules: [(name: String, pattern: NSRegularExpression)] = [
        ("VO₂max s'écrit avec l'indice et sans espace",
         try! NSRegularExpression(pattern: #"VO2 ?max|VO₂ +max"#)),
        ("la variabilité cardiaque s'appelle VFC",
         try! NSRegularExpression(pattern: #"\bHRV\b"#)),
        // Ni « variabilité cardiaque » : la forme longue est « variabilité de
        // la fréquence cardiaque », la courte « VFC ».
        ("la variabilité cardiaque s'appelle VFC",
         try! NSRegularExpression(pattern: #"variabilité cardiaque"#, options: [.caseInsensitive])),
        // Pronoms et possessifs de la deuxième personne du singulier. Un mot
        // isolé : « tes » dans « Testez » ou « ta » dans « data » ne comptent
        // pas. Les échappements `\u{…}` sont retirés avant la lecture.
        ("vouvoiement : pas de tu / te / ton / ta / tes / toi",
         try! NSRegularExpression(pattern: #"(?<![\p{L}'’])(tu|te|t'|t’|ton|ta|tes|toi|tien|tienne)(?![\p{L}])"#,
                                  options: [.caseInsensitive])),
        // Impératifs à la deuxième personne du singulier en tête de phrase.
        // Liste fermée : une terminaison en -e est aussi une troisième
        // personne (« le plan garde… »), seule la position en tête de phrase
        // les distingue, et seulement pour ces verbes-là.
        ("vouvoiement : pas d'impératif singulier",
         try! NSRegularExpression(
            pattern: #"(?:^|[.!?:—–]\s+)(Vérifie|Regarde|Pense|Garde|Vise|Essaie|Bois|Dors|Repose|Lève|Prends|Reste|Écoute|Ralentis|Profite|Ajoute|Ouvre|Choisis|Saisis|Attends|Relance|Bouge|Fais|Va|Note|Allège|Hydrate)\b"#)),
    ]

    /// Les littéraux de chaîne d'une ligne de Swift, commentaires exclus.
    /// Les chaînes multilignes `"""` sont traitées ligne à ligne par
    /// l'appelant.
    static func literals(in line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inString = false
        var escaped = false
        var previous: Character = " "
        for character in line {
            if inString {
                if escaped {
                    escaped = false
                    current.append(character)
                } else if character == "\\" {
                    escaped = true
                    current.append(character)
                } else if character == "\"" {
                    result.append(current)
                    current = ""
                    inString = false
                } else {
                    current.append(character)
                }
            } else {
                if character == "/" && previous == "/" { break }
                if character == "\"" { inString = true }
            }
            previous = character
        }
        return result
    }

    /// Retire les échappements `\u{…}` et les interpolations `\(…)` : ni
    /// l'un ni l'autre n'est du texte affiché tel quel.
    static func readable(_ literal: String) -> String {
        var text = literal.replacingOccurrences(of: #"\\u\{[0-9A-Fa-f]+\}"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\\\([^)]*\)"#, with: " ", options: .regularExpression)
        return text
    }

    static func violations(inSource source: String, file: String) -> [Violation] {
        var found: [Violation] = []
        var inMultiline = false
        for (index, rawLine) in source.components(separatedBy: "\n").enumerated() {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            var texts: [String] = []
            let tripleQuotes = rawLine.components(separatedBy: "\"\"\"").count - 1
            if inMultiline {
                texts = [rawLine]
                if tripleQuotes % 2 == 1 { inMultiline = false }
            } else if tripleQuotes % 2 == 1 {
                inMultiline = true
            } else if !trimmed.hasPrefix("//") && !trimmed.hasPrefix("///") && !trimmed.hasPrefix("*") {
                texts = literals(in: rawLine)
            }
            for literal in texts {
                let text = readable(literal)
                let range = NSRange(text.startIndex..., in: text)
                for rule in rules where rule.pattern.firstMatch(in: text, range: range) != nil {
                    found.append(Violation(file: file, line: index + 1, rule: rule.name, text: text))
                }
            }
        }
        return found
    }

    private var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    func test_uiStrings_useTheChosenWording() throws {
        var violations: [Violation] = []
        var scanned = 0
        for directory in ["Companion", "HealthCheck", "HealthCheckShared"] {
            let root = repositoryRoot.appendingPathComponent(directory)
            let enumerator = try XCTUnwrap(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
            for case let url as URL in enumerator where url.pathExtension == "swift" {
                let source = try String(contentsOf: url, encoding: .utf8)
                scanned += 1
                violations += Self.violations(inSource: source, file: "\(directory)/\(url.lastPathComponent)")
            }
        }
        XCTAssertGreaterThan(scanned, 100, "le dépôt n'a pas été trouvé depuis \(repositoryRoot.path)")
        XCTAssertEqual(violations, [], violations.map(\.description).joined(separator: "\n"))
    }

    // MARK: - Le lecteur lui-même

    func test_reader_catchesEachRule_andIgnoresCommentsAndFalseFriends() {
        let source = """
        let a = "VO2max : en hausse"
        let b = "Mieux dormir améliore-t-il ta HRV ?"
        let c = "Bonne nuit. Vérifie que tout va bien."
        // let d = "commentaire avec ta HRV"
        let e = "VO₂max en hausse, VFC stable, Testez la data"
        let f = "Requ\\u{ea}te ignorée"
        let g = "Le plan garde sa date ; le reste de la semaine est facile."
        """
        let found = Self.violations(inSource: source, file: "x.swift")
        XCTAssertEqual(found.map(\.line), [1, 2, 2, 3])
    }
}
