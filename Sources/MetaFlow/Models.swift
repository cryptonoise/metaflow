import Foundation
import AppKit

enum MediaKind { case photo, video }

enum Field { case title, description, keywords }

enum Limits {
    static let title = 100
    static let description = 200
    static let keywords = 49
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

    var isModified: Bool { values != saved }

    init(url: URL) {
        self.url = url
        let ext = url.pathExtension.lowercased()
        self.kind = (ext == "mov" || ext == "mp4") ? .video : .photo
    }
}

struct FolderRef: Identifiable, Hashable {
    let path: String
    var id: String { path }
    var url: URL { URL(fileURLWithPath: path, isDirectory: true) }
    var name: String { FileManager.default.displayName(atPath: path) }

    init(url: URL) { self.path = url.standardizedFileURL.path }
    init(path: String) { self.path = path }
}
