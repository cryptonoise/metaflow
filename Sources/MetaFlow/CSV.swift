import Foundation

enum CSV {
    /// Определяет разделитель по первой строке: запятая, точка с запятой или табуляция.
    static func detectDelimiter(_ text: String) -> Unicode.Scalar {
        var counts: [Unicode.Scalar: Int] = [",": 0, ";": 0, "\t": 0]
        var inQuotes = false
        for c in text.unicodeScalars {
            if c == "\"" { inQuotes.toggle() }
            else if !inQuotes {
                if c == "\n" || c == "\r" { break }
                if counts[c] != nil { counts[c]! += 1 }
            }
        }
        let best = counts.max { $0.value < $1.value }
        return (best?.value ?? 0) > 0 ? best!.key : ","
    }

    static func parse(_ input: String, delimiter: Unicode.Scalar) -> [[String]] {
        let scalars = Array(input.unicodeScalars)
        var rows: [[String]] = []
        var row: [String] = []
        var field = String.UnicodeScalarView()
        var inQuotes = false
        var i = 0

        while i < scalars.count {
            let c = scalars[i]
            if inQuotes {
                if c == "\"" {
                    if i + 1 < scalars.count && scalars[i + 1] == "\"" {
                        field.append("\"")
                        i += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(c)
                }
            } else {
                if c == "\"" {
                    inQuotes = true
                } else if c == delimiter {
                    row.append(String(field))
                    field = String.UnicodeScalarView()
                } else if c == "\n" || c == "\r" {
                    if c == "\r", i + 1 < scalars.count, scalars[i + 1] == "\n" { i += 1 }
                    row.append(String(field))
                    field = String.UnicodeScalarView()
                    rows.append(row)
                    row = []
                } else {
                    field.append(c)
                }
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(String(field))
            rows.append(row)
        }
        return rows.filter { !($0.count == 1 && $0[0].trimmingCharacters(in: .whitespaces).isEmpty) }
    }

    static func encode(_ rows: [[String]], delimiter: String = ",") -> String {
        func esc(_ s: String) -> String {
            let needs = s.contains(delimiter) || s.contains("\"") || s.contains("\n") || s.contains("\r")
                || s.hasPrefix(" ") || s.hasSuffix(" ")
            return needs ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s
        }
        return rows.map { $0.map(esc).joined(separator: delimiter) }.joined(separator: "\r\n") + "\r\n"
    }

    /// Читает файл: UTF-8 (с BOM или без), иначе Windows-1251.
    static func readFile(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        var text = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .windowsCP1251)
            ?? String(decoding: data, as: UTF8.self)
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        return text
    }
}

/// Столбцы CSV, которые понимает импорт (названия без учёта регистра).
enum CSVColumns {
    static let filename = ["filename", "file name", "file", "name", "имя файла", "файл", "имя"]
    static let title = ["title", "заголовок", "название"]
    static let description = ["description", "описание", "caption"]
    static let keywords = ["keywords", "keyword", "tags", "ключевые слова", "ключевые_слова", "теги"]

    static func index(of names: [String], in header: [String]) -> Int? {
        header.firstIndex { names.contains($0.trimmingCharacters(in: .whitespaces).lowercased()) }
    }
}
