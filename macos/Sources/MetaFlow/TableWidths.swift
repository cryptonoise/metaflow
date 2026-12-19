import Foundation
import CoreGraphics

/// Сохранение пользовательской ширины столбцов таблиц между запусками (и в экспорте настроек)
enum TableWidths {
    static let csvKey = "csvColumnWidths"        // «0:320,2:280» — только изменённые столбцы предпросмотра CSV
    static let metaNameKey = "metaTableNameWidth" // ширина первого столбца таблицы метаданных в редакторе

    static func encode(_ d: [Int: CGFloat]) -> String {
        d.sorted { $0.key < $1.key }.map { "\($0.key):\(Int($0.value.rounded()))" }.joined(separator: ",")
    }

    static func decode(_ s: String) -> [Int: CGFloat] {
        var out: [Int: CGFloat] = [:]
        for part in s.split(separator: ",") {
            let kv = part.split(separator: ":")
            if kv.count == 2, let i = Int(kv[0]), let w = Double(kv[1]), (0..<20).contains(i) {
                out[i] = CGFloat(min(600, max(60, w)))
            }
        }
        return out
    }

    static func savedCSV() -> [Int: CGFloat] { decode(UserDefaults.standard.string(forKey: csvKey) ?? "") }
    static func saveCSV(_ d: [Int: CGFloat]) { UserDefaults.standard.set(encode(d), forKey: csvKey) }

    static func savedMetaName() -> CGFloat? {
        let v = UserDefaults.standard.double(forKey: metaNameKey)
        return v > 0 ? CGFloat(min(520, max(70, v))) : nil
    }
    static func saveMetaName(_ w: CGFloat?) {
        if let w { UserDefaults.standard.set(Double(w), forKey: metaNameKey) }
    }
}
