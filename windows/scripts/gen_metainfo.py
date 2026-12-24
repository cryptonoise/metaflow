"""Генерирует windows/ui/metainfo.js (подсказки «?» к полям метаданных) из macOS-справочника MetadataInfo.swift.
Запуск из папки windows:  python scripts/gen_metainfo.py"""
import json, re

src = open("../macos/Sources/MetaFlow/MetadataInfo.swift", encoding="utf-8").read()

def table(name):
    a = src.index("static let %s: [String: String] = [" % name)
    b = src.index("\n    ]", a)
    out = {}
    for m in re.finditer(r'^\s*"([^"\\]+)":\s*"((?:[^"\\]|\\.)*)",?\s*$', src[a:b], re.M):
        out[m.group(1)] = json.loads('"' + m.group(2) + '"')
    return out

d = src[src.index("static func describe(name"):src.index("static let groups")]
fb = [json.loads('"' + x + '"') for x in re.findall(r'return "((?:[^"\\]|\\.)*)"', d) if "\\(" not in x]
find = lambda p: json.dumps(next(x for x in fb if x.startswith(p)), ensure_ascii=False)
js = '''// Справочник полей метаданных для подсказок «?» (из macOS-версии: macos/Sources/MetaFlow/MetadataInfo.swift).
// Сгенерирован скриптом windows/scripts/gen_metainfo.py: правки вносить в Swift-справочник и перегенерировать.
const META_GROUPS = %s;
const META_FIELDS = %s;
function describeMetaGroup(group) {
  if (META_GROUPS[group]) return META_GROUPS[group];
  if (group.startsWith("XMP")) return %s;
  if (group.startsWith("Track")) return %s;
  if (group.startsWith("ICC")) return %s;
  return "Группа метаданных «" + group + "».";
}
function describeMetaField(rawName, group) {
  const name = rawName.replace(/ \\(\\d+\\)$/, "");
  if (META_FIELDS[name]) return META_FIELDS[name];
  if (name.startsWith("GPS")) return %s;
  if (name.startsWith("XP")) return %s;
  if (name.startsWith("Thumbnail") || name.startsWith("Preview")) return %s;
  return %s;
}
''' % (json.dumps(table("groups"), ensure_ascii=False, indent=1), json.dumps(table("fields"), ensure_ascii=False, indent=1),
       find("XMP"), find("Сведения об отдельной"), find("Цветовой профиль"), find("Поле геопривязки"), find("Поле, которое Windows"),
       find("Сведения о встроенной"), find("Подробного описания"))
open("ui/metainfo.js", "w", encoding="utf-8").write(js)
