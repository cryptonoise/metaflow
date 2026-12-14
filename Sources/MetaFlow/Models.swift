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

    var isModified: Bool { values != saved || pendingClear }

    init(url: URL) {
        self.url = url
        let ext = url.pathExtension.lowercased()
        self.kind = (ext == "mov" || ext == "mp4") ? .video : .photo
    }
}

struct FolderRef: Identifiable, Hashable {
    /// Служебный путь: коллекция отдельно добавленных файлов
    static let looseFilesPath = "::metaflow-files::"
    static var looseFiles: FolderRef { FolderRef(path: looseFilesPath) }

    let path: String
    var id: String { path }
    var isLooseFiles: Bool { path == FolderRef.looseFilesPath }
    var url: URL { URL(fileURLWithPath: path, isDirectory: true) }
    var name: String {
        isLooseFiles ? AppSettings.shared.t("looseFiles") : FileManager.default.displayName(atPath: path)
    }

    init(url: URL) { self.path = url.standardizedFileURL.path }
    init(path: String) { self.path = path }
}
