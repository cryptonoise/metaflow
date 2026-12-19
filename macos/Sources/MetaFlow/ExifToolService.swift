import Foundation

struct WriteJob {
    let id: UUID
    let url: URL
    let kind: MediaKind
    let values: MetaValues
    /// Сначала очистить все поля заголовка/описания/слов/copyright, затем записать значения
    var clearFirst = false
}

/// Одно поле из полного списка метаданных файла
struct MetaRow: Identifiable {
    let id = UUID()
    let group: String
    let name: String
    let value: String
}

enum ExifToolError: LocalizedError {
    case missing
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .missing: return AppSettings.shared.t("exiftoolMissing")
        case .failed(let m): return m
        }
    }
}

/// Какие теги ExifTool читаем и пишем. Меняется в одном месте.
enum MetadataMapping {

    // MARK: Чтение (по приоритету: берётся первое непустое значение)

    static let titleRead = [
        "XMP-dc:Title", "ItemList:Title", "XMP-photoshop:Headline", "IPTC:Headline",
        "IPTC:ObjectName", "IFD0:XPTitle", "UserData:Title", "Keys:Title",
    ]
    static let descriptionRead = [
        "XMP-dc:Description", "ItemList:Description", "IPTC:Caption-Abstract", "IFD0:ImageDescription",
        "IFD0:XPSubject", "UserData:Description", "Keys:Description", "XMP-iptcCore:Description",
    ]
    static let keywordsRead = [
        "XMP-dc:Subject", "IPTC:Keywords", "ItemList:Keyword", "ItemList:Keywords", "IFD0:XPKeywords",
        "UserData:Keywords", "Keys:Keywords", "XMP-lr:HierarchicalSubject", "XMP-microsoft:LastKeywordXMP",
    ]

    /// Поля, в которых все ключевые слова лежат одной строкой через разделитель
    static let splitKeywordKeys: Set<String> = [
        "IFD0:XPKeywords", "ItemList:Keyword", "ItemList:Keywords", "UserData:Keywords", "Keys:Keywords",
    ]
    /// Иерархические теги вида «a|b|c» — берём последний элемент
    static let hierarchicalKeys: Set<String> = ["XMP-lr:HierarchicalSubject"]

    // MARK: Запись (эталонный набор)

    static func writeArgs(for job: WriteJob, copyright: String?) -> [String] {
        let v = job.values
        let title = oneLine(v.title)
        let desc = oneLine(v.description)
        let keywords = cleanKeywords(v.keywords)
        var a: [String] = []

        func list(_ tag: String, _ items: [String]) {
            if items.isEmpty { a.append("-\(tag)=") }
            // повторное «=» дописывает элементы списка; «+=» после «=» не очищает старые значения
            for k in items { a.append("-\(tag)=\(k)") }
        }

        if job.kind == .photo {
            // Заголовок
            a.append("-XMP-dc:Title=\(title)")
            a.append("-XMP-photoshop:Headline=\(title)")
            a.append("-IPTC:Headline=\(String(title.prefix(256)))")
            a.append("-IPTC:ObjectName=\(String(title.prefix(64)))")        // лимит IPTC — 64
            a.append("-IFD0:XPTitle=\(title)")
            // Описание
            a.append("-XMP-dc:Description=\(desc)")
            a.append("-IPTC:Caption-Abstract=\(String(desc.prefix(2000)))")
            a.append("-IFD0:ImageDescription=\(desc)")
            a.append("-IFD0:XPSubject=\(desc)")
            // Ключевые слова
            list("XMP-dc:Subject", keywords)
            list("IPTC:Keywords", keywords.map { String($0.prefix(64)) })
            a.append("-IFD0:XPKeywords=\(keywords.joined(separator: ";"))")
            // Copyright
            if let c = copyright.map(oneLine) {
                a.append("-IFD0:Copyright=\(c)")
                a.append("-XMP-dc:Rights=\(c)")
                a.append("-IPTC:CopyrightNotice=\(String(c.prefix(128)))")
                a.append("-IFD0:Artist=\(c)")
                a.append("-XMP-dc:Creator=\(c)")
                a.append("-IPTC:By-line=\(String(c.prefix(32)))")           // лимит IPTC — 32
            }
            a.append("-IPTC:CodedCharacterSet=UTF8")
        } else {
            // Заголовок
            a.append("-ItemList:Title=\(title)")
            a.append("-XMP-dc:Title=\(title)")
            a.append("-XMP-photoshop:Headline=\(title)")
            // Описание
            a.append("-ItemList:Description=\(desc)")
            a.append("-XMP-dc:Description=\(desc)")
            // Ключевые слова (в ItemList это одна строка через запятую)
            a.append("-ItemList:Keyword=\(keywords.joined(separator: ", "))")
            list("XMP-dc:Subject", keywords)
            // Copyright и автор
            if let c = copyright.map(oneLine) {
                a.append("-ItemList:Copyright=\(c)")
                a.append("-XMP-dc:Rights=\(c)")
                a.append("-ItemList:Artist=\(c)")
                a.append("-XMP-dc:Creator=\(c)")
            }
        }
        return a
    }

    /// Очистка: заголовок, описание, ключевые слова и copyright во всех полях, которые программа читает/пишет.
    /// Остальные метаданные не затрагиваются.
    static func clearArgs(kind: MediaKind) -> [String] {
        var tags = [
            "XMP-dc:Title", "XMP-photoshop:Headline", "XMP-dc:Description", "XMP-dc:Subject",
            "XMP-lr:HierarchicalSubject", "XMP-dc:Rights", "XMP-dc:Creator",
        ]
        if kind == .photo {
            tags += [
                "IPTC:Headline", "IPTC:ObjectName", "IFD0:XPTitle",
                "IPTC:Caption-Abstract", "IFD0:ImageDescription", "IFD0:XPSubject",
                "IPTC:Keywords", "IFD0:XPKeywords",
                "IFD0:Copyright", "IPTC:CopyrightNotice", "IFD0:Artist", "IPTC:By-line",
            ]
        } else {
            tags += [
                "ItemList:Title", "UserData:Title", "Keys:Title",
                "ItemList:Description", "UserData:Description", "Keys:Description",
                "ItemList:Keyword", "Keys:Keywords",
                "ItemList:Copyright", "ItemList:Artist",
            ]
        }
        return tags.map { "-\($0)=" }
    }

    static func oneLine(_ s: String) -> String {
        s.replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }
}

enum ExifToolService {

    // MARK: Поиск exiftool

    static var scriptURL: URL? {
        let fm = FileManager.default
        var candidates: [URL] = []
        if let env = ProcessInfo.processInfo.environment["METAFLOW_EXIFTOOL"] {
            candidates.append(URL(fileURLWithPath: env))
        }
        if let res = Bundle.main.resourceURL {
            candidates.append(res.appendingPathComponent("exiftool/exiftool"))
        }
        // Запуск из Xcode / swift run: берём из папки проекта
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        candidates.append(root.appendingPathComponent("Resources/exiftool/exiftool"))
        return candidates.first { fm.fileExists(atPath: $0.path) }
    }

    // MARK: Запуск

    private final class Box { var data = Data() }

    private static func runSync(_ lines: [String]) throws -> (stdout: Data, stderr: String) {
        guard let script = scriptURL else { throw ExifToolError.missing }
        let argURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("metaflow-\(UUID().uuidString).args")
        try (lines.joined(separator: "\n") + "\n").write(to: argURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: argURL) }

        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        p.arguments = [script.path, "-@", argURL.path]
        let out = Pipe()
        let err = Pipe()
        p.standardOutput = out
        p.standardError = err
        try p.run()

        let errBox = Box()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global().async {
            errBox.data = err.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        let outData = out.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        p.waitUntilExit()
        return (outData, String(decoding: errBox.data, as: UTF8.self))
    }

    // MARK: Чтение

    /// Возвращает метаданные по ключу — нормализованный путь файла.
    static func read(urls: [URL]) async throws -> [String: MetaValues] {
        try await Task.detached(priority: .userInitiated) { () throws -> [String: MetaValues] in
            var result: [String: MetaValues] = [:]
            let tags = (MetadataMapping.titleRead + MetadataMapping.descriptionRead + MetadataMapping.keywordsRead)
                .map { "-" + $0 }

            for chunk in urls.chunked(into: 200) {
                var lines = ["-j", "-G1", "-charset", "filename=utf8", "-charset", "iptc=utf8",
                             "-charset", "exif=utf8", "-charset", "quicktime=utf8"]
                lines += tags
                lines += chunk.map { $0.path }
                let (data, _) = try runSync(lines)
                guard !data.isEmpty,
                      let json = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { continue }

                for d in json {
                    guard let src = d["SourceFile"] as? String else { continue }
                    var v = MetaValues()
                    v.title = firstString(d, MetadataMapping.titleRead)
                    v.description = firstString(d, MetadataMapping.descriptionRead)
                    v.keywords = cleanKeywords(firstKeywords(d))
                    result[normalize(src)] = v
                }
            }
            return result
        }.value
    }

    /// Полные метаданные файла (аналог команды `exiftool файл`), в порядке вывода ExifTool
    static func readAll(url: URL) async throws -> [MetaRow] {
        try await Task.detached(priority: .userInitiated) { () throws -> [MetaRow] in
            let lines = ["-a", "-G1", "-s", "-t", "-u",
                         "-charset", "filename=utf8", "-charset", "iptc=utf8",
                         "-charset", "exif=utf8", "-charset", "quicktime=utf8",
                         "-api", "LargeFileSupport=1", url.path]
            let (data, stderr) = try runSync(lines)
            let text = String(decoding: data, as: UTF8.self)
            var rows: [MetaRow] = []
            for sub in text.split(separator: "\n", omittingEmptySubsequences: true) {
                let line = String(sub)
                let parts = line.components(separatedBy: "\t")
                if parts.count >= 3 {
                    var group = parts[0]
                    if group.hasPrefix("[") && group.hasSuffix("]") { group = String(group.dropFirst().dropLast()) }
                    rows.append(MetaRow(group: group, name: parts[1],
                                        value: parts[2...].joined(separator: "\t")))
                } else if let last = rows.popLast() {
                    // продолжение многострочного значения
                    rows.append(MetaRow(group: last.group, name: last.name, value: last.value + "\n" + line))
                }
            }
            if rows.isEmpty {
                let msg = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                throw ExifToolError.failed(msg.isEmpty ? "ExifTool: нет данных" : msg)
            }
            return rows
        }.value
    }

    static func normalize(_ path: String) -> String {
        path.precomposedStringWithCanonicalMapping
    }

    private static func scalar(_ v: Any) -> String {
        if let s = v as? String { return s }
        if let n = v as? NSNumber { return n.stringValue }
        if let a = v as? [Any] { return a.map(scalar).joined(separator: ", ") }
        return ""
    }

    private static func firstString(_ d: [String: Any], _ keys: [String]) -> String {
        for k in keys {
            if let v = d[k] {
                let s = scalar(v).trimmingCharacters(in: .whitespacesAndNewlines)
                if !s.isEmpty { return s }
            }
        }
        return ""
    }

    private static func firstKeywords(_ d: [String: Any]) -> [String] {
        for k in MetadataMapping.keywordsRead {
            guard let v = d[k] else { continue }
            var list: [String] = (v as? [Any]).map { $0.map(scalar) } ?? [scalar(v)]
            if MetadataMapping.splitKeywordKeys.contains(k) {
                list = list.flatMap { $0.split(whereSeparator: { ",;".contains($0) }).map(String.init) }
            }
            if MetadataMapping.hierarchicalKeys.contains(k) {
                list = list.map { $0.split(separator: "|").last.map(String.init) ?? $0 }
            }
            let cleaned = list.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            if !cleaned.isEmpty { return cleaned }
        }
        return []
    }

    /// Версия встроенного ExifTool
    static func version() async -> String? {
        await Task.detached(priority: .utility) { () -> String? in
            guard let r = try? runSync(["-ver"]) else { return nil }
            let s = String(decoding: r.stdout, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            return s.isEmpty ? nil : s
        }.value
    }

    // MARK: Запись

    struct Command {
        let id: UUID
        let url: URL
        let args: [String]
    }

    /// Возвращает ошибки по id задания. Нет записи — значит файл обработан успешно.
    static func write(jobs: [WriteJob], copyright: String?) async -> [UUID: String] {
        await execute(jobs.map { job in
            var args: [String] = job.clearFirst ? MetadataMapping.clearArgs(kind: job.kind) : []
            args += MetadataMapping.writeArgs(for: job, copyright: copyright)
            return Command(id: job.id, url: job.url, args: args)
        })
    }

    static func clear(files: [(id: UUID, url: URL, kind: MediaKind)]) async -> [UUID: String] {
        await execute(files.map {
            Command(id: $0.id, url: $0.url, args: MetadataMapping.clearArgs(kind: $0.kind))
        })
    }

    static func execute(_ cmds: [Command]) async -> [UUID: String] {
        await Task.detached(priority: .userInitiated) { () -> [UUID: String] in
            var lines: [String] = []
            for (i, c) in cmds.enumerated() {
                lines += ["-charset", "filename=utf8", "-charset", "iptc=utf8",
                          "-charset", "exif=utf8", "-charset", "quicktime=utf8",
                          "-overwrite_original", "-P", "-m", "-api", "LargeFileSupport=1"]
                lines += c.args
                lines += ["-echo4", "MF|\(i)|${status}", c.url.path, "-execute"]
            }

            var errors: [UUID: String] = [:]
            do {
                let (_, stderr) = try runSync(lines)
                var pending: [String] = []
                var done = Set<Int>()
                for line in stderr.split(separator: "\n", omittingEmptySubsequences: true).map(String.init) {
                    if line.hasPrefix("MF|") {
                        let parts = line.split(separator: "|")
                        if parts.count >= 3, let idx = Int(parts[1]), idx < cmds.count {
                            done.insert(idx)
                            let status = Int(parts[2]) ?? 1
                            let errs = pending.filter { $0.hasPrefix("Error") }
                            if status == 1 || !errs.isEmpty {
                                errors[cmds[idx].id] = (errs.first ?? "ExifTool error")
                                    .replacingOccurrences(of: "Error: ", with: "")
                            }
                        }
                        pending = []
                    } else {
                        pending.append(line)
                    }
                }
                for (i, c) in cmds.enumerated() where !done.contains(i) {
                    errors[c.id] = "ExifTool: нет ответа"
                }
            } catch {
                for c in cmds { errors[c.id] = error.localizedDescription }
            }
            return errors
        }.value
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0, !isEmpty else { return [] }
        return stride(from: 0, to: count, by: size).map { Array(self[$0 ..< Swift.min($0 + size, count)]) }
    }
}
