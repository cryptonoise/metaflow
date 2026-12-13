import SwiftUI
import AppKit
import UniformTypeIdentifiers

// Выделение, перезапись, очистка, CSV
extension AppState {

    // MARK: - Выделение

    var selectedItems: [MediaItem] { currentItems.filter { selectedIDs.contains($0.id) } }

    var allSelected: Bool {
        let items = currentItems
        return !items.isEmpty && items.allSatisfy { selectedIDs.contains($0.id) }
    }

    func toggleSelection(_ item: MediaItem) {
        if selectedIDs.contains(item.id) { selectedIDs.remove(item.id) } else { selectedIDs.insert(item.id) }
    }

    func toggleSelectAll() {
        if allSelected { selectedIDs.removeAll() } else { selectedIDs = Set(currentItems.map { $0.id }) }
    }

    // MARK: - Очистка отдельных полей

    func clearField(_ field: Field, of item: MediaItem) {
        switch field {
        case .title: setTitle("", for: item)
        case .description: setDescription("", for: item)
        case .keywords: change(item, .keywords) { $0.keywords = [] }
        }
    }

    // MARK: - Копирование / вставка метаданных

    func copyMetadata(_ item: MediaItem) {
        metaClipboard = item.values
    }

    /// Вставляет в карточку; если карточка входит в выделение из нескольких файлов — во все выбранные.
    func pasteMetadata(onto item: MediaItem) {
        guard let clip = metaClipboard else { return }
        let targets = (selectedIDs.contains(item.id) && selectedIDs.count > 1) ? selectedItems : [item]
        for t in targets {
            setTitle(clip.title, for: t)
            setDescription(clip.description, for: t)
            change(t, .keywords) { $0.keywords = clip.keywords }
        }
    }

    // MARK: - Принудительная запись одного файла

    func rewrite(_ item: MediaItem) {
        guard !isSaving else { return }
        NSApp.keyWindow?.makeFirstResponder(nil)
        Task {
            let r = await writeItems([item])
            flash(r.failed == 0
                  ? settings.t("rewritten", item.url.lastPathComponent)
                  : settings.t("saveFailed", r.failed))
        }
    }

    // MARK: - Очистка метаданных выбранных файлов

    func clearSelectedMetadata() {
        let items = selectedItems
        guard !items.isEmpty, !isSaving else { return }

        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = settings.t("clearConfirmTitle")
        a.informativeText = settings.t("clearConfirmText", items.count)
        a.addButton(withTitle: settings.t("clearAction"))
        a.addButton(withTitle: settings.t("cancel"))
        guard a.runModal() == .alertFirstButtonReturn else { return }

        isSaving = true
        status = settings.t("clearing")
        Task {
            let files = items.map { (id: $0.id, url: $0.url, kind: $0.kind) }
            let errors = await ExifToolService.clear(files: files)
            var ok = 0
            for item in items {
                if let e = errors[item.id] {
                    item.saveError = e
                } else {
                    item.values = MetaValues()
                    item.saved = MetaValues()
                    item.saveError = nil
                    ok += 1
                }
            }
            isSaving = false
            recount()
            flash(settings.t("cleared", ok))
        }
    }

    // MARK: - CSV: импорт

    func importCSV() {
        let items = currentItems
        guard !items.isEmpty else { return }

        let p = NSOpenPanel()
        p.allowedContentTypes = [.commaSeparatedText, .plainText]
        p.canChooseDirectories = false
        p.allowsMultipleSelection = false
        p.prompt = settings.t("choose")
        guard p.runModal() == .OK, let url = p.url else { return }

        let text: String
        do { text = try CSV.readFile(url) } catch {
            flash(settings.t("csvReadError"))
            return
        }
        let rows = CSV.parse(text, delimiter: CSV.detectDelimiter(text))
        guard let header = rows.first,
              let fIdx = CSVColumns.index(of: CSVColumns.filename, in: header) else {
            flash(settings.t("csvNoFilename"))
            return
        }
        let tIdx = CSVColumns.index(of: CSVColumns.title, in: header)
        let dIdx = CSVColumns.index(of: CSVColumns.description, in: header)
        let kIdx = CSVColumns.index(of: CSVColumns.keywords, in: header)

        // Поиск файла: по полному имени, затем по имени без расширения (если однозначно)
        var byName: [String: MediaItem] = [:]
        var byBase: [String: [MediaItem]] = [:]
        for it in items {
            byName[it.url.lastPathComponent.lowercased()] = it
            byBase[it.url.deletingPathExtension().lastPathComponent.lowercased(), default: []].append(it)
        }

        func cell(_ row: [String], _ idx: Int?) -> String? {
            guard let i = idx, i < row.count else { return nil }
            let v = row[i].trimmingCharacters(in: .whitespacesAndNewlines)
            return v.isEmpty ? nil : v
        }

        var imported = 0, missing = 0
        for row in rows.dropFirst() {
            guard let name = cell(row, fIdx)?.lowercased() else { continue }
            var found: MediaItem? = byName[name]
            if found == nil, let list = byBase[name], list.count == 1 { found = list[0] }
            guard let item = found else { missing += 1; continue }

            if let t = cell(row, tIdx) { setTitle(t, for: item) }
            if let d = cell(row, dIdx) { setDescription(d, for: item) }
            if let k = cell(row, kIdx) {
                let list = k.split(whereSeparator: { ",;|\n".contains($0) }).map(String.init)
                let cleaned = Array(cleanKeywords(list).prefix(Limits.keywords))
                change(item, .keywords) { $0.keywords = cleaned }
            }
            imported += 1
        }
        flash(settings.t("csvImported", imported, missing))
    }

    // MARK: - CSV: экспорт

    func exportCSV() {
        let items = selectedIDs.isEmpty ? currentItems : selectedItems
        guard !items.isEmpty else { return }

        let p = NSSavePanel()
        p.allowedContentTypes = [.commaSeparatedText]
        p.nameFieldStringValue = (selected?.name ?? "metadata") + ".csv"
        p.canCreateDirectories = true
        guard p.runModal() == .OK, let url = p.url else { return }

        var rows: [[String]] = [["Filename", "Title", "Description", "Keywords"]]
        for it in items {
            rows.append([it.url.lastPathComponent, it.values.title, it.values.description,
                         it.values.keywords.joined(separator: ", ")])
        }
        // Формат как в примере: разделитель «;», строки CRLF, UTF-8 без BOM
        let text = CSV.encode(rows, delimiter: ";")
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            flash(settings.t("csvExported", items.count))
        } catch {
            flash(error.localizedDescription)
        }
    }
}
