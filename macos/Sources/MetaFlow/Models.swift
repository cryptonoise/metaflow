import Foundation
import AppKit

enum MediaKind { case photo, video }

enum Field { case title, description, keywords }

enum Limits {
    static let defaultTitle = 100
    static let defaultDescription = 200
    static let defaultKeywords = 49
    static let supportedExtensions: Set<String> = ["jpg", "jpeg", "mov", "mp4"]
}

struct MetaValues: Equatable {
    var title = ""
    var description = ""
    var keywords: [String] = []
}

/// Убирает пустые слова и дубликаты (без учёта регистра), сохраняя порядок.
func cleanKeywords(_ list: [String]) -> [String] {
    var seen = Set<String>()
    var result: [String] = []
    for raw in list {
        let k = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !k.isEmpty else { continue }
        if seen.insert(k.lowercased()).inserted { result.append(k) }
    }
    return result
}

final class MediaItem: ObservableObject, Identifiable {
    let id = UUID()
    let url: URL
    let kind: MediaKind
    @Published var values = MetaValues()
    @Published var saved = MetaValues()
    @Published var saveError: String?
    /// Метаданные помечены на очистку: в файле будут удалены все поля заголовка, описания, слов и copyright при сохранении
    @Published var pendingClear = false
    /// Имя папки, где лежит файл (для режима «Все файлы»)
    var folderName = ""
    /// Пропорция превью (ширина / высота); известна после загрузки миниатюры
    var aspect: CGFloat?
    @Published var label = 0 { didSet { Labels.set(url.path, label) } }
    /// Время изменения файла на диске, которое известно программе
    var diskStamp: Date?

    /// Copyright, который программа уже записала в этот файл (nil — берётся общий записанный из настроек)
    var writtenCopyright: String?

    /// Включённый Copyright, которого в файле ещё нет (добавлен, изменён или очищен в настройках): это изменение метаданных
    var copyrightPending: Bool {
        let s = AppSettings.shared
        guard let now = s.activeCopyright else { return false }   // тумблер выключен — файлы не трогаем
        return now != (writtenCopyright ?? s.copyrightBase)
    }

    var isModified: Bool { values != saved || pendingClear || copyrightPending }

    init(url: URL) {
        self.url = url
        self.label = Labels.get(url.path)
        self.diskStamp = FileStamp.mtime(url)
        let ext = url.pathExtension.lowercased()
        self.kind = (ext == "mov" || ext == "mp4") ? .video : .photo
    }
}

struct FolderRef: Identifiable, Hashable {
    /// Коллекция отдельно добавленных файлов из одной папки: путь = префикс + путь папки
    static let looseFilesPrefix = "::files::"
    static func looseFiles(parent: URL) -> FolderRef {
        FolderRef(path: looseFilesPrefix + parent.standardizedFileURL.path)
    }

    let path: String
    var id: String { path }
    var isLooseFiles: Bool { path.hasPrefix(FolderRef.looseFilesPrefix) }
    /// Настоящий путь папки (для коллекции файлов это папка, где лежат файлы)
    var realPath: String { isLooseFiles ? String(path.dropFirst(FolderRef.looseFilesPrefix.count)) : path }
    var url: URL { URL(fileURLWithPath: realPath, isDirectory: true) }
    var name: String { FileManager.default.displayName(atPath: realPath) }

    init(url: URL) { self.path = url.standardizedFileURL.path }
    init(path: String) { self.path = path }
}
