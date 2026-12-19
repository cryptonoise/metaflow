"use strict";
// MetaFlow для Windows: интерфейс. Логика полей и записи метаданных повторяет версию для macOS.

const TAURI = window.__TAURI__;
const { invoke, convertFileSrc } = TAURI.core;
const dialogApi = TAURI.dialog;

// ───────────────────────── Локализация ─────────────────────────
const TABLE = {
  favorites: ["Избранное", "Favorites"], opened: ["Контент", "Content"],
  title: ["Заголовок", "Title"], description: ["Описание", "Description"], keywords: ["Ключевые слова", "Keywords"],
  addKeyword: ["Добавить слово…", "Add keyword…"],
  save: ["Сохранить", "Save"], undo: ["Отменить", "Undo"], redo: ["Повторить", "Redo"],
  tipSave: ["Сохранить все изменения в файлы (Ctrl+S)", "Save all changes to files (Ctrl+S)"],
  tipUndo: ["Отменить последнее изменение (Ctrl+Z)", "Undo the last change (Ctrl+Z)"],
  tipRedo: ["Повторить отменённое изменение (Ctrl+Shift+Z)", "Redo the undone change (Ctrl+Shift+Z)"],
  tipOpen: ["Открыть файлы или папки с фото и видео (Ctrl+O)", "Open files or folders with photos and videos (Ctrl+O)"],
  openFolder: ["Открыть папку…", "Open folder…"], openFiles: ["Открыть файлы…", "Open files…"],
  addFavorite: ["Добавить в избранное…", "Add Favorite…"],
  addToFavorites: ["Добавить в избранное", "Add to Favorites"], removeFromFavorites: ["Убрать из избранного", "Remove from Favorites"],
  removeFromList: ["Убрать из списка", "Remove from list"], showInExplorer: ["Показать в Проводнике", "Show in Explorer"],
  itemsCount: ["Файлов: %d", "Items: %d"], modifiedCount: ["Изменено: %d", "Modified: %d"], selectedCount: ["Выбрано: %d", "Selected: %d"],
  noChanges: ["Нет изменений", "No changes"],
  placeholderTitle: ["Перетащите файлы или папки сюда", "Drop files or folders here"],
  emptyFolder: ["В папке нет файлов JPG, JPEG, MOV, MP4", "No JPG, JPEG, MOV or MP4 files in this folder"],
  loading: ["Чтение метаданных…", "Reading metadata…"], saving: ["Сохранение %d из %d…", "Saving %d of %d…"],
  saved: ["Сохранено: %d", "Saved: %d"], saveFailed: ["Не удалось сохранить: %d", "Failed to save: %d"],
  unsavedTitle: ["Изменения не сохранены", "Changes not saved"],
  unsavedMessage: ["Изменено файлов: %d. Сохранить перед продолжением?", "%d file(s) modified. Save before continuing?"],
  dontSave: ["Не сохранять", "Don’t Save"], cancel: ["Отмена", "Cancel"], ok: ["ОК", "OK"], close: ["Закрыть", "Close"],
  exiftoolMissing: ["ExifTool не найден рядом с программой", "ExifTool was not found next to the app"],
  settings: ["Настройки", "Settings"], settingsLanguage: ["Язык", "Language"], settingsTheme: ["Цветовая тема", "Color theme"],
  settingsCopyrightToggle: ["Записывать Copyright в файлы", "Write Copyright into files"],
  tabAppearance: ["Оформление", "Appearance"], tabCopyright: ["Copyright", "Copyright"], tabLimits: ["Лимиты", "Limits"],
  limitsHint: ["Выше лимита счётчик становится красным, но вводить текст можно.", "A counter turns red above its limit, but you can keep typing."],
  resetLimits: ["Сбросить по умолчанию", "Reset to defaults"],
  importSettings: ["Импорт настроек…", "Import settings…"], exportSettings: ["Экспорт настроек…", "Export settings…"],
  settingsImported: ["Настройки импортированы", "Settings imported"], settingsExported: ["Настройки экспортированы", "Settings exported"],
  selectAll: ["Выделить все", "Select all"],
  importCSV: ["Импорт из CSV", "Import from CSV"], exportCSV: ["Экспорт в CSV", "Export to CSV"],
  importCSVTip: ["Импорт метаданных из CSV (в файлы не пишется, пока не нажмёте «Сохранить»)", "Import metadata from CSV (not written to files until you press Save)"],
  exportCSVTip: ["Экспорт в CSV: выбранные файлы (или все показанные)", "Export to CSV: selected (or all shown) files"],
  csvImported: ["Импортировано из CSV: %d, не найдено среди загруженных файлов: %d", "Imported from CSV: %d, not found among loaded files: %d"],
  csvNoFilename: ["В CSV не найден столбец Filename", "No Filename column found in the CSV"],
  csvReadError: ["Не удалось прочитать CSV", "Could not read the CSV"], csvExported: ["Экспортировано в CSV: %d", "Exported to CSV: %d"],
  csvPreview: ["Предпросмотр экспорта CSV", "CSV export preview"], export: ["Экспорт", "Export"],
  clearSelected: ["Очистить метаданные выбранных файлов", "Clear metadata of selected files"],
  clearConfirmTitle: ["Очистить метаданные для выбранных файлов?", "Clear metadata for the selected files?"],
  clearConfirmText: ["Файлов: %d. Будут очищены только заголовок, описание, ключевые слова и copyright. Остальные метаданные не затрагиваются. В файлах изменения применятся после нажатия «Сохранить».",
    "Files: %d. Only title, description, keywords and copyright will be cleared. Other metadata stays untouched. Changes are written to the files when you press Save."],
  clearAction: ["Очистить", "Clear"], cleared: ["Очищено в программе: %d. Применится при сохранении", "Cleared in the app: %d. Applied on Save"],
  copyField: ["Копировать поле", "Copy field"], clearField: ["Очистить поле", "Clear field"],
  tipCounter: ["Использовано / лимит. Красный — лимит превышен", "Used / limit. Red means over the limit"],
  tipRemoveKeyword: ["Удалить слово", "Remove keyword"], keywordExists: ["Такое слово уже есть в списке", "This keyword is already in the list"],
  copyMeta: ["Копировать метаданные", "Copy metadata"], pasteMeta: ["Вставить метаданные", "Paste metadata"],
  overTitle: ["Превышены лимиты", "Limits exceeded"],
  overText: ["В этих файлах есть поля выше лимита. Сохранить всё равно?", "These files have fields above the limit. Save anyway?"],
  saveAnyway: ["Сохранить всё равно", "Save anyway"],
  search: ["Поиск…", "Search…"], viewAll: ["Все файлы", "All files"], viewNested: ["Выбранная папка", "Selected folder"],
  aboutApp: ["О программе…", "About…"], appVersion: ["Версия программы", "App version"], exiftoolVersion: ["Версия ExifTool", "ExifTool version"],
  menu: ["Меню", "Menu"], copied: ["Скопировано", "Copied"], pasted: ["Вставлено в файлов: %d", "Pasted to files: %d"],
  looseFiles: ["Файлы из папки", "Files from folder"], limitTitle: ["Лимит заголовка", "Title limit"],
  limitDescription: ["Лимит описания", "Description limit"], limitKeywords: ["Лимит ключевых слов", "Keywords limit"],
  copyrightText: ["Текст Copyright", "Copyright text"], reading: ["Чтение файлов…", "Reading files…"],
  sidebarToggle: ["Показать или скрыть сайдбар", "Show or hide the sidebar"], erroring: ["Ошибка", "Error"],
};
function t(key, ...args) {
  const p = TABLE[key]; let s = p ? p[CFG.language === "en" ? 1 : 0] : key;
  let i = 0; return s.replace(/%d/g, () => String(args[i++]));
}

// ───────────────────────── Темы ─────────────────────────
const H = (x) => "#" + x;
const THEMES = [
  { id: "dark", ru: "Тёмная", en: "Dark", dark: true, window: "262626", sidebar: "2B2B2B", card: "061A21", field: "2D3033", chip: "3A3D40", accent: "19B5C9", text: "E8E8E8", secondary: "8A9499", border: "3F5559", selection: "FFD60A" },
  { id: "light", ru: "Светлая", en: "Light", dark: false, window: "F2F3F5", sidebar: "E6E9ED", card: "FFFFFF", field: "F0F2F4", chip: "E1E6EB", accent: "0891A5", text: "1C1E21", secondary: "6B7580", border: "D0D5DB", selection: "FFB300" },
  { id: "mint", ru: "Мята", en: "Mint", dark: false, window: "F3F8F4", sidebar: "E3EFE7", card: "FCFEFC", field: "EDF5EF", chip: "D9EADF", accent: "E5786A", text: "22302A", secondary: "6B7F74", border: "C6DCCD", header: "D2E8E1", selection: "F2A900" },
  { id: "forest", ru: "Лес", en: "Forest", dark: true, window: "141C17", sidebar: "18241D", card: "1E2D24", field: "142019", chip: "2C4435", accent: "6BCB77", text: "E4EFE6", secondary: "8FA797", border: "35523F", selection: "FFD84D" },
  { id: "sunset", ru: "Закат", en: "Sunset", dark: true, window: "2A1B1F", sidebar: "33212A", card: "3D2630", field: "2B1A22", chip: "55343F", accent: "FF8A5B", text: "FBE9E3", secondary: "C49A93", border: "6A4350", selection: "FFE14D" },
  { id: "sand", ru: "Песок", en: "Sand", dark: false, window: "F4EDE1", sidebar: "EADFCC", card: "FFFBF2", field: "F1E8D6", chip: "E5D8BF", accent: "B4691F", text: "2E261B", secondary: "7C6E58", border: "D6C7A8", selection: "2E7DD7" },
];
function applyTheme() {
  const th = THEMES.find((x) => x.id === CFG.theme) || THEMES[0];
  const r = document.documentElement.style, a = th.accent;
  const rgb = [0, 2, 4].map((i) => parseInt(a.slice(i, i + 2), 16)).join(",");
  const set = (k, v) => r.setProperty(k, v);
  for (const k of ["window", "sidebar", "card", "field", "chip", "accent", "text", "secondary", "border", "selection"]) set("--" + k, H(th[k]));
  set("--header", th.header ? H(th.header) : `rgba(${rgb},${th.dark ? 0.2 : 0.16})`);
  r.colorScheme = th.dark ? "dark" : "light";
}

// ───────────────────────── Настройки ─────────────────────────
const DEFAULTS = { language: "ru", theme: "dark", copyrightEnabled: false, copyrightText: "", limitTitle: 100, limitDescription: 200, limitKeywords: 49, sidebarCollapsed: false, viewAll: true };
let CFG = { ...DEFAULTS };
try { CFG = { ...DEFAULTS, ...JSON.parse(localStorage.getItem("mf.settings") || "{}") }; } catch (_) {}
const saveCfg = () => { try { localStorage.setItem("mf.settings", JSON.stringify(CFG)); } catch (_) {} };
const saveSession = () => { try { localStorage.setItem("mf.session", JSON.stringify({ opened: S.folders.filter((f) => !f.loose).map((f) => f.path), favs: S.favs })); } catch (_) {} };

// ───────────────────────── Утилиты ─────────────────────────
const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];
function el(tag, attrs = {}, ...kids) {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k === "class") e.className = v;
    else if (k === "html") e.innerHTML = v;
    else if (k.startsWith("on")) e.addEventListener(k.slice(2), v);
    else if (v === true) e.setAttribute(k, "");
    else if (v !== false && v != null) e.setAttribute(k, v);
  }
  for (const c of kids.flat()) if (c != null) e.append(c.nodeType ? c : document.createTextNode(String(c)));
  return e;
}
const norm = (p) => p.replace(/\\/g, "/");
const key = (p) => norm(p).toLowerCase();
const baseName = (p) => norm(p).replace(/\/+$/, "").split("/").pop() || p;
const dirName = (p) => norm(p).replace(/\/[^/]*$/, "");
const chars = (s) => [...s].length;
const prefix = (s, n) => [...s].slice(0, n).join("");
const natural = (a, b) => a.localeCompare(b, undefined, { numeric: true, sensitivity: "base" });
const LOOSE = "::files::";
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const ICONS = {
  save: '<path d="M19 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11l5 5v11a2 2 0 0 1-2 2z"/><polyline points="17 21 17 13 7 13 7 21"/><polyline points="7 3 7 8 15 8"/>',
  undo: '<polyline points="1 4 1 10 7 10"/><path d="M3.51 15a9 9 0 1 0 2.13-9.36L1 10"/>',
  redo: '<polyline points="23 4 23 10 17 10"/><path d="M20.49 15a9 9 0 1 1-2.13-9.36L23 10"/>',
  folder: '<path d="M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z"/><line x1="12" y1="11" x2="12" y2="17"/><line x1="9" y1="14" x2="15" y2="14"/>',
  folderPlain: '<path d="M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z"/>',
  sliders: '<line x1="4" y1="21" x2="4" y2="14"/><line x1="4" y1="10" x2="4" y2="3"/><line x1="12" y1="21" x2="12" y2="12"/><line x1="12" y1="8" x2="12" y2="3"/><line x1="20" y1="21" x2="20" y2="16"/><line x1="20" y1="12" x2="20" y2="3"/><line x1="1" y1="14" x2="7" y2="14"/><line x1="9" y1="8" x2="15" y2="8"/><line x1="17" y1="16" x2="23" y2="16"/>',
  down: '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/>',
  up: '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="17 8 12 3 7 8"/><line x1="12" y1="3" x2="12" y2="15"/>',
  trash: '<polyline points="3 6 5 6 21 6"/><path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"/><path d="M10 11v6M14 11v6"/><path d="M9 6V4a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2"/>',
  copy: '<rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/>',
  x: '<line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/>',
  menu: '<line x1="3" y1="6" x2="21" y2="6"/><line x1="3" y1="12" x2="21" y2="12"/><line x1="3" y1="18" x2="21" y2="18"/>',
};
const icon = (n) => `<svg viewBox="0 0 24 24">${ICONS[n]}</svg>`;

// ───────────────────────── Состояние ─────────────────────────
const S = {
  folders: [],            // {path, real, loose, name, fileKeys?}
  favs: [],               // пути избранных папок
  subs: new Map(),        // key(папки) → пути подпапок (два уровня)
  expanded: new Set(),
  byFolder: new Map(),    // key папки → [MediaItem]
  order: [],              // порядок загрузки папок (ключи)
  byKey: new Map(),       // key файла → MediaItem
  items: [],
  selFolder: null,
  selected: new Set(),
  last: null,
  undo: [], redo: [],
  search: "",
  buffer: null,
  flashText: "",
  nextId: 1,
  renderToken: 0,
};

const LIMIT_TITLE = () => CFG.limitTitle, LIMIT_DESC = () => CFG.limitDescription, LIMIT_KW = () => CFG.limitKeywords;
const snap = (it) => ({ title: it.values.title, description: it.values.description, keywords: [...it.values.keywords], pendingClear: it.pendingClear });
const sameVals = (a, b) => a.title === b.title && a.description === b.description && a.keywords.length === b.keywords.length && a.keywords.every((k, i) => k === b.keywords[i]);
const isModified = (it) => !sameVals(it.values, it.saved) || it.pendingClear;
const overLimit = (it) => chars(it.values.title) > LIMIT_TITLE() || chars(it.values.description) > LIMIT_DESC() || it.values.keywords.length > LIMIT_KW();

function cleanKeywords(list) {
  const seen = new Set(), out = [];
  for (const raw of list) {
    const k = String(raw).trim();
    if (!k) continue;
    const lk = k.toLowerCase();
    if (!seen.has(lk)) { seen.add(lk); out.push(k); }
  }
  return out;
}

// ───────────────────────── ExifTool: поля метаданных (как в версии для macOS) ─────────────────────────
const MAP = {
  titleRead: ["XMP-dc:Title", "ItemList:Title", "XMP-photoshop:Headline", "IPTC:Headline", "IPTC:ObjectName", "IFD0:XPTitle", "UserData:Title", "Keys:Title"],
  descRead: ["XMP-dc:Description", "ItemList:Description", "IPTC:Caption-Abstract", "IFD0:ImageDescription", "IFD0:XPSubject", "UserData:Description", "Keys:Description", "XMP-iptcCore:Description"],
  kwRead: ["XMP-dc:Subject", "IPTC:Keywords", "ItemList:Keyword", "ItemList:Keywords", "IFD0:XPKeywords", "UserData:Keywords", "Keys:Keywords", "XMP-lr:HierarchicalSubject", "XMP-microsoft:LastKeywordXMP"],
  splitKw: new Set(["IFD0:XPKeywords", "ItemList:Keyword", "ItemList:Keywords", "UserData:Keywords", "Keys:Keywords"]),
  hier: new Set(["XMP-lr:HierarchicalSubject"]),
};
const oneLine = (s) => s.replace(/\r\n|\n|\r/g, " ").trim();

function writeArgs(kind, v, copyright) {
  const title = oneLine(v.title), desc = oneLine(v.description), kws = cleanKeywords(v.keywords), a = [];
  const list = (tag, items) => { if (!items.length) a.push(`-${tag}=`); for (const k of items) a.push(`-${tag}=${k}`); };
  const c = copyright == null ? null : oneLine(copyright);
  if (kind === "photo") {
    a.push(`-XMP-dc:Title=${title}`, `-XMP-photoshop:Headline=${title}`, `-IPTC:Headline=${prefix(title, 256)}`, `-IPTC:ObjectName=${prefix(title, 64)}`, `-IFD0:XPTitle=${title}`);
    a.push(`-XMP-dc:Description=${desc}`, `-IPTC:Caption-Abstract=${prefix(desc, 2000)}`, `-IFD0:ImageDescription=${desc}`, `-IFD0:XPSubject=${desc}`);
    list("XMP-dc:Subject", kws);
    list("IPTC:Keywords", kws.map((k) => prefix(k, 64)));
    a.push(`-IFD0:XPKeywords=${kws.join(";")}`);
    if (c != null) a.push(`-IFD0:Copyright=${c}`, `-XMP-dc:Rights=${c}`, `-IPTC:CopyrightNotice=${prefix(c, 128)}`, `-IFD0:Artist=${c}`, `-XMP-dc:Creator=${c}`, `-IPTC:By-line=${prefix(c, 32)}`);
    a.push("-IPTC:CodedCharacterSet=UTF8");
  } else {
    a.push(`-ItemList:Title=${title}`, `-XMP-dc:Title=${title}`, `-XMP-photoshop:Headline=${title}`);
    a.push(`-ItemList:Description=${desc}`, `-XMP-dc:Description=${desc}`);
    a.push(`-ItemList:Keyword=${kws.join(", ")}`);
    list("XMP-dc:Subject", kws);
    if (c != null) a.push(`-ItemList:Copyright=${c}`, `-XMP-dc:Rights=${c}`, `-ItemList:Artist=${c}`, `-XMP-dc:Creator=${c}`);
  }
  return a;
}
function clearArgs(kind) {
  const tags = ["XMP-dc:Title", "XMP-photoshop:Headline", "XMP-dc:Description", "XMP-dc:Subject", "XMP-lr:HierarchicalSubject", "XMP-dc:Rights", "XMP-dc:Creator"];
  if (kind === "photo") tags.push("IPTC:Headline", "IPTC:ObjectName", "IFD0:XPTitle", "IPTC:Caption-Abstract", "IFD0:ImageDescription", "IFD0:XPSubject", "IPTC:Keywords", "IFD0:XPKeywords", "IFD0:Copyright", "IPTC:CopyrightNotice", "IFD0:Artist", "IPTC:By-line");
  else tags.push("ItemList:Title", "UserData:Title", "Keys:Title", "ItemList:Description", "UserData:Description", "Keys:Description", "ItemList:Keyword", "Keys:Keywords", "ItemList:Copyright", "ItemList:Artist");
  return tags.map((x) => `-${x}=`);
}

async function exif(lines) {
  try { return await invoke("run_exiftool", { lines }); }
  catch (e) { throw new Error(String(e) === "missing" ? t("exiftoolMissing") : String(e)); }
}
const scalar = (v) => (Array.isArray(v) ? v.map(scalar).join(", ") : v == null ? "" : String(v));
function firstString(d, keys) { for (const k of keys) if (d[k] != null) { const s = scalar(d[k]).trim(); if (s) return s; } return ""; }
function firstKeywords(d) {
  for (const k of MAP.kwRead) {
    if (d[k] == null) continue;
    let list = Array.isArray(d[k]) ? d[k].map(scalar) : [scalar(d[k])];
    if (MAP.splitKw.has(k)) list = list.flatMap((x) => x.split(/[,;]/));
    if (MAP.hier.has(k)) list = list.map((x) => x.split("|").pop());
    const cleaned = list.map((x) => x.trim()).filter(Boolean);
    if (cleaned.length) return cleaned;
  }
  return [];
}
async function readMeta(paths) {
  const result = new Map(), tags = [...MAP.titleRead, ...MAP.descRead, ...MAP.kwRead].map((x) => "-" + x);
  for (let i = 0; i < paths.length; i += 200) {
    const chunk = paths.slice(i, i + 200);
    const r = await exif(["-j", "-G1", "-charset", "filename=utf8", "-charset", "iptc=utf8", "-charset", "exif=utf8", "-charset", "quicktime=utf8", ...tags, ...chunk.map(norm)]);
    if (!r.stdout.trim()) continue;
    let json; try { json = JSON.parse(r.stdout); } catch (_) { continue; }
    for (const d of json) {
      if (!d.SourceFile) continue;
      result.set(key(d.SourceFile), { title: firstString(d, MAP.titleRead), description: firstString(d, MAP.descRead), keywords: cleanKeywords(firstKeywords(d)) });
    }
  }
  return result;
}
async function execute(cmds) {
  const lines = [];
  cmds.forEach((c, i) => {
    lines.push("-charset", "filename=utf8", "-charset", "iptc=utf8", "-charset", "exif=utf8", "-charset", "quicktime=utf8", "-overwrite_original", "-P", "-m", "-api", "LargeFileSupport=1", ...c.args, "-echo4", "MF|" + i + "|${status}", norm(c.path), "-execute");
  });
  const errors = new Map(), done = new Set();
  try {
    const r = await exif(lines);
    let pending = [];
    for (const line of r.stderr.split(/\r?\n/).filter(Boolean)) {
      if (line.startsWith("MF|")) {
        const p = line.split("|"), idx = parseInt(p[1], 10);
        if (p.length >= 3 && idx >= 0 && idx < cmds.length) {
          done.add(idx);
          const errs = pending.filter((x) => x.startsWith("Error"));
          if (parseInt(p[2], 10) === 1 || errs.length) errors.set(cmds[idx].id, (errs[0] || "ExifTool error").replace("Error: ", ""));
        }
        pending = [];
      } else pending.push(line);
    }
    cmds.forEach((c, i) => { if (!done.has(i)) errors.set(c.id, "ExifTool: нет ответа"); });
  } catch (e) { cmds.forEach((c) => errors.set(c.id, e.message)); }
  return errors;
}

// ───────────────────────── Папки и файлы ─────────────────────────
const refOf = (path) => ({ path, real: path, loose: false, name: baseName(path) });
const looseRef = (dir, files) => ({ path: LOOSE + dir, real: dir, loose: true, name: t("looseFiles") + " " + baseName(dir), fileKeys: new Set(files.map(key)) });
const fkey = (ref) => key(ref.path);

async function loadSubs(path) {
  const l1 = (await invoke("list_dir", { path })).dirs.sort(natural);
  S.subs.set(key(path), l1);
  for (const d of l1) S.subs.set(key(d), (await invoke("list_dir", { path: d })).dirs.sort(natural));
}
async function loadFiles(ref) {
  const k = fkey(ref), listing = await invoke("list_dir", { path: ref.real });
  let files = listing.files.filter((f) => !S.byKey.has(key(f.path)));
  if (ref.loose) files = files.filter((f) => ref.fileKeys.has(key(f.path)));
  files.sort((a, b) => natural(a.name, b.name));
  if (!S.byFolder.has(k)) { S.byFolder.set(k, []); S.order.push(k); }
  const meta = await readMeta(files.map((f) => f.path));
  for (const f of files) {
    const v = meta.get(key(f.path)) || { title: "", description: "", keywords: [] };
    const ext = f.name.split(".").pop().toLowerCase();
    const it = { id: S.nextId++, path: f.path, name: f.name, kind: ext === "mov" || ext === "mp4" ? "video" : "photo", folderKey: k, folderName: ref.name,
      values: { ...v, keywords: [...v.keywords] }, saved: { ...v, keywords: [...v.keywords] }, pendingClear: false, error: null };
    S.byFolder.get(k).push(it); S.items.push(it); S.byKey.set(key(f.path), it);
  }
  return files.length;
}
async function openRef(ref, { select = true } = {}) {
  if (!S.folders.some((f) => f.path === ref.path)) S.folders.push(ref);
  const sel = fkey(ref);
  await withBusy(t("reading"), async () => {
    if (!ref.loose) await loadSubs(ref.real).catch(() => {});
    await loadFiles(ref);
  });
  if (select) S.selFolder = sel;
  saveSession(); fullRender();
  if (select && CFG.viewAll) scrollToFolder(sel);
}
async function openPath(p) { await openRef(refOf(p)); }
async function openLoose(paths) {
  const groups = new Map();
  for (const p of paths) { const d = dirName(p); if (!groups.has(d)) groups.set(d, []); groups.get(d).push(p); }
  for (const [d, files] of groups) await openRef(looseRef(d, files));
}
async function selectFolder(path) {
  const k = key(path);
  if (!S.byFolder.has(k)) {
    await withBusy(t("reading"), async () => { await loadFiles(refOf(path)); if (!S.subs.has(k)) await loadSubs(path).catch(() => {}); });
  }
  S.selFolder = k; fullRender();
  if (CFG.viewAll) scrollToFolder(k);
}
function scrollToFolder(k) { const first = (S.byFolder.get(k) || [])[0]; const e = first && $(`.card[data-id="${first.id}"]`); if (e) e.scrollIntoView({ block: "start" }); }
function closeFolder(ref) {
  const root = fkey(ref);
  const under = (k) => k === root || k.startsWith(root + "/");
  for (const k of [...S.byFolder.keys()].filter(under)) {
    for (const it of S.byFolder.get(k)) { S.byKey.delete(key(it.path)); S.selected.delete(it.id); }
    S.items = S.items.filter((i) => i.folderKey !== k);
    S.byFolder.delete(k); S.order = S.order.filter((x) => x !== k);
  }
  S.folders = S.folders.filter((f) => f.path !== ref.path);
  if (S.selFolder && under(S.selFolder)) S.selFolder = null;
  saveSession(); fullRender();
}
async function handlePaths(paths) {
  const infos = await invoke("path_info", { paths });
  const dirs = infos.filter((i) => i.is_dir).map((i) => i.path), files = infos.filter((i) => !i.is_dir).map((i) => i.path).filter((p) => /\.(jpe?g|mov|mp4)$/i.test(p));
  for (const d of dirs) await openPath(d);
  if (files.length) await openLoose(files);
}

// ───────────────────────── Видимые файлы, выделение ─────────────────────────
function visibleItems() {
  let list = CFG.viewAll ? S.order.flatMap((k) => S.byFolder.get(k) || []) : S.byFolder.get(S.selFolder) || [];
  const terms = S.search.toLowerCase().split(/\s+/).filter(Boolean);
  if (terms.length) list = list.filter((it) => { const hay = (it.name + " " + it.values.title + " " + it.values.description + " " + it.values.keywords.join(" ")).toLowerCase(); return terms.every((x) => hay.includes(x)); });
  return list;
}
const selectedItems = () => S.items.filter((i) => S.selected.has(i.id));
function selectItem(it, ev) {
  const vis = visibleItems();
  if (ev && ev.shiftKey && S.last) {
    const a = vis.findIndex((x) => x.id === S.last), b = vis.findIndex((x) => x.id === it.id);
    if (a >= 0 && b >= 0) { S.selected = new Set(vis.slice(Math.min(a, b), Math.max(a, b) + 1).map((x) => x.id)); paintSelection(); updateBars(); return; }
  }
  if (ev && (ev.ctrlKey || ev.metaKey)) { S.selected.has(it.id) ? S.selected.delete(it.id) : S.selected.add(it.id); }
  else S.selected = new Set([it.id]);
  S.last = it.id; paintSelection(); updateBars();
}
function paintSelection() { $$(".card").forEach((c) => c.classList.toggle("sel", S.selected.has(+c.dataset.id))); }

// ───────────────────────── Изменения, отмена и повтор ─────────────────────────
function change(items, mutate, coalesce) {
  const recs = [];
  for (const it of items) { const before = snap(it); mutate(it); const after = snap(it); if (!sameVals(before, after) || before.pendingClear !== after.pendingClear) recs.push({ it, before, after }); }
  if (!recs.length) return 0;
  const top = S.undo[S.undo.length - 1], now = Date.now();
  if (coalesce && top && top.key === coalesce && now - top.time < 1500) { top.recs.forEach((r, i) => (r.after = recs[i] ? recs[i].after : r.after)); top.time = now; }
  else { S.undo.push({ recs, key: coalesce || null, time: now }); if (S.undo.length > 500) S.undo.shift(); }
  S.redo = [];
  recs.forEach((r) => patchCard(r.it)); updateBars();
  return recs.length;
}
function applySnap(it, s) { it.values = { title: s.title, description: s.description, keywords: [...s.keywords] }; it.pendingClear = s.pendingClear; patchCard(it, false, true); }
function doUndo() { const e = S.undo.pop(); if (!e) return; e.recs.forEach((r) => applySnap(r.it, r.before)); S.redo.push(e); updateBars(); }
function doRedo() { const e = S.redo.pop(); if (!e) return; e.recs.forEach((r) => applySnap(r.it, r.after)); S.undo.push(e); updateBars(); }

function addKeywords(it, text) {
  const words = text.split(/[,;\n]+/).map((s) => s.trim()).filter(Boolean);
  if (!words.length) return;
  const have = new Set(it.values.keywords.map((k) => k.toLowerCase())), fresh = []; let dup = false;
  for (const w of words) { if (have.has(w.toLowerCase())) dup = true; else { have.add(w.toLowerCase()); fresh.push(w); } }
  if (fresh.length) change([it], (x) => { x.values.keywords = [...x.values.keywords, ...fresh]; });
  if (dup) flash(t("keywordExists"));
}

// ───────────────────────── Сохранение ─────────────────────────
async function saveAll() {
  const mod = S.items.filter(isModified);
  if (!mod.length) { flash(t("noChanges")); return true; }
  const over = mod.filter(overLimit);
  if (over.length && !(await confirmOver(over))) return false;
  const copyright = CFG.copyrightEnabled && CFG.copyrightText.trim() ? CFG.copyrightText : null;
  let ok = 0, bad = 0;
  await withBusy(t("saving", 0, mod.length), async (setLabel) => {
    for (let i = 0; i < mod.length; i += 40) {
      const chunk = mod.slice(i, i + 40);
      setLabel(t("saving", i, mod.length)); flash(t("saving", i, mod.length));
      const errors = await execute(chunk.map((it) => ({ id: it.id, path: it.path, args: [...(it.pendingClear ? clearArgs(it.kind) : []), ...writeArgs(it.kind, it.values, copyright)] })));
      for (const it of chunk) {
        if (errors.has(it.id)) { it.error = errors.get(it.id); bad++; }
        else { it.saved = { ...it.values, keywords: [...it.values.keywords] }; it.pendingClear = false; it.error = null; ok++; }
        patchCard(it);
      }
    }
  });
  flash(bad ? t("saveFailed", bad) : t("saved", ok)); updateBars();
  return bad === 0;
}
function confirmOver(items) {
  return new Promise((resolve) => {
    const ul = el("ul", { class: "flist" }, items.map((it) => el("li", {}, el("b", {}, it.name), "  ",
      [chars(it.values.title) > LIMIT_TITLE() ? `${t("title")} ${chars(it.values.title)}/${LIMIT_TITLE()}` : "", chars(it.values.description) > LIMIT_DESC() ? `${t("description")} ${chars(it.values.description)}/${LIMIT_DESC()}` : "", it.values.keywords.length > LIMIT_KW() ? `${t("keywords")} ${it.values.keywords.length}/${LIMIT_KW()}` : ""].filter(Boolean).join(" · "))));
    const m = modal({ title: t("overTitle"), body: [el("div", {}, t("overText")), ul], buttons: [
      { label: t("cancel"), fn: () => resolve(false) }, { label: t("saveAnyway"), primary: true, fn: () => resolve(true) }] });
  });
}

// ───────────────────────── Окна ─────────────────────────
function modal({ title, body, buttons = [], tabs }) {
  const ov = el("div", { class: "ov" }), dlg = el("div", { class: "dlg" });
  const bodyEl = el("div", { class: "body" }, body);
  const close = () => ov.remove();
  if (title) dlg.append(el("h3", {}, title));
  if (tabs) {
    const bar = el("div", { class: "tabs" });
    tabs.forEach((tb, i) => {
      const b = el("button", { onclick: () => { $$("button", bar).forEach((x) => x.classList.remove("on")); b.classList.add("on"); bodyEl.replaceChildren(tb.render()); } }, tb.label);
      if (i === 0) b.classList.add("on"); bar.append(b);
    });
    dlg.append(bar); bodyEl.replaceChildren(tabs[0].render());
  }
  dlg.append(bodyEl);
  const foot = el("div", { class: "foot" });
  for (const b of buttons) foot.append(el("button", { class: "btn" + (b.primary ? " primary" : "") + (b.danger ? " danger" : ""), onclick: () => { close(); b.fn && b.fn(); } }, b.label));
  if (buttons.length) dlg.append(foot);
  ov.append(dlg); ov.addEventListener("mousedown", (e) => { if (e.target === ov && buttons.length <= 1) close(); });
  $("#modals").append(ov);
  return { close, dlg, bodyEl };
}
function alertBox(title, text) { modal({ title, body: [el("div", {}, text)], buttons: [{ label: t("ok"), primary: true }] }); }
function askUnsaved(n) {
  return new Promise((resolve) => modal({ title: t("unsavedTitle"), body: [el("div", {}, t("unsavedMessage", n))], buttons: [
    { label: t("cancel"), fn: () => resolve("cancel") }, { label: t("dontSave"), fn: () => resolve("discard") }, { label: t("save"), primary: true, fn: () => resolve("save") }] }));
}
function flash(text) { S.flashText = text; const f = $("#quickbar .flash"); if (f) f.textContent = text; clearTimeout(flash.t); flash.t = setTimeout(() => { S.flashText = ""; const g = $("#quickbar .flash"); if (g) g.textContent = ""; }, 5000); }

// Большая цветная анимация шрифтом Брайля для действий дольше 2 секунд
const BRAILLE = ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"], BCOLORS = ["#00d7ff", "#00ffff", "#5fffff", "#87ffff", "#afffff", "#d7ffff", "#afffff", "#87ffff", "#5fffff", "#00ffff"];
let busyDepth = 0;
async function withBusy(label, fn) {
  const box = $("#busy"); busyDepth++;
  let i = 0, timer = null, iv = null;
  const setLabel = (x) => { $(".label", box).textContent = x; };
  setLabel(label);
  timer = setTimeout(() => { box.classList.add("on"); iv = setInterval(() => { const s = $(".spin", box); s.textContent = BRAILLE[i % 10]; s.style.color = BCOLORS[i % 10]; i++; }, 80); }, 2000);
  try { return await fn(setLabel); }
  finally { clearTimeout(timer); if (iv) clearInterval(iv); if (--busyDepth <= 0) box.classList.remove("on"); }
}
function showMenu(x, y, items) {
  const m = $("#ctx"); m.replaceChildren();
  for (const it of items) { if (it.sep) { m.append(el("hr", { style: "border:0;border-top:1px solid var(--border);margin:4px 0" })); continue; } m.append(el("div", { onclick: () => { hideMenu(); it.fn(); } }, it.label)); }
  m.style.display = "block";
  const w = m.offsetWidth, h = m.offsetHeight;
  m.style.left = Math.max(4, Math.min(x, innerWidth - w - 4)) + "px"; m.style.top = Math.max(4, Math.min(y, innerHeight - h - 4)) + "px";
}
const hideMenu = () => { $("#ctx").style.display = "none"; };
document.addEventListener("mousedown", (e) => { if (!e.target.closest("#ctx")) hideMenu(); });

// ───────────────────────── Отрисовка ─────────────────────────
function renderTop() {
  const bar = $("#topbar"); bar.replaceChildren();
  const tb = (ic, tip, fn, cls = "") => el("button", { class: "tb " + cls, title: tip, html: icon(ic), onclick: fn });
  bar.append(
    tb("menu", t("menu"), (e) => { const r = e.currentTarget.getBoundingClientRect(); showMenu(r.left, r.bottom + 4, [
      { label: t("openFolder"), fn: () => pickFolder(false) }, { label: t("openFiles"), fn: pickFiles }, { label: t("addFavorite"), fn: () => pickFolder(true) }, { sep: true },
      { label: t("importCSV"), fn: importCSV }, { label: t("exportCSV"), fn: exportCSV }, { sep: true },
      { label: t("importSettings"), fn: importSettings }, { label: t("exportSettings"), fn: exportSettings }, { sep: true }, { label: t("aboutApp"), fn: about }]); }),
    el("span", { class: "sep" }),
    tb("folder", t("tipOpen"), () => pickFolder(false)),
    tb("save", t("tipSave"), saveAll, "save"), tb("undo", t("tipUndo"), doUndo, "undo"), tb("redo", t("tipRedo"), doRedo, "redo"),
    el("span", { class: "sep" }),
    tb("up", t("importCSVTip"), importCSV), tb("down", t("exportCSVTip"), exportCSV), tb("trash", t("clearSelected"), clearSelectedAsk, "clr"),
    el("span", { class: "grow" }),
    tb("sliders", t("settings"), openSettings));
}
function renderSidebar() {
  const sb = $("#sidebar"); sb.replaceChildren();
  const row = (path, { depth = 0, label, loose = false, openable = true } = {}) => {
    const k = key(path), kids = loose ? [] : S.subs.get(k) || [], isOpen = S.expanded.has(k);
    const r = el("div", { class: "sb-row" + (S.selFolder === (loose ? key(LOOSE + path) : k) ? " sel" : ""), style: `padding-left:${8 + depth * 14}px`, title: path,
      onclick: () => (loose ? ((S.selFolder = key(LOOSE + path)), fullRender()) : selectFolder(path)),
      oncontextmenu: (e) => { e.preventDefault(); folderMenu(e, path, loose); } },
      el("span", { class: "ar", onclick: (e) => { e.stopPropagation(); isOpen ? S.expanded.delete(k) : S.expanded.add(k); renderSidebar(); } }, kids.length ? (isOpen ? "▾" : "▸") : ""),
      el("span", { html: icon("folderPlain") }), el("span", { class: "nm" }, label || baseName(path)));
    sb.append(r);
    if (isOpen) for (const c of kids) row(c, { depth: depth + 1 });
  };
  sb.append(el("div", { class: "sb-title" }, t("favorites")));
  if (!S.favs.length) sb.append(el("div", { class: "sb-empty" }, "—"));
  for (const f of S.favs) row(f);
  sb.append(el("div", { class: "sb-title" }, t("opened")));
  if (!S.folders.length) sb.append(el("div", { class: "sb-empty" }, t("placeholderTitle")));
  for (const f of S.folders) { if (f.loose) row(f.real, { label: f.name, loose: true }); else row(f.path); }
}
function folderMenu(e, path, loose) {
  const isFav = S.favs.some((f) => key(f) === key(path)), ref = S.folders.find((f) => f.path === (loose ? LOOSE + path : path));
  const items = [];
  if (!loose) items.push(isFav ? { label: t("removeFromFavorites"), fn: () => { S.favs = S.favs.filter((f) => key(f) !== key(path)); saveSession(); renderSidebar(); } } : { label: t("addToFavorites"), fn: () => { S.favs.push(path); saveSession(); renderSidebar(); } });
  items.push({ label: t("showInExplorer"), fn: () => invoke("reveal", { path }) });
  if (ref) items.push({ label: t("removeFromList"), fn: () => closeFolder(ref) });
  showMenu(e.clientX, e.clientY, items);
}
function renderQuickbar() {
  const q = $("#quickbar"); q.replaceChildren();
  const input = el("input", { class: "search", placeholder: t("search"), value: S.search, oninput: (e) => { S.search = e.target.value; renderList(); updateBars(); } });
  q.append(el("button", { class: "btn", onclick: () => { S.selected = new Set(visibleItems().map((i) => i.id)); paintSelection(); updateBars(); } }, t("selectAll")),
    el("span", { class: "info" }), input,
    el("span", { class: "seg" }, el("button", { class: CFG.viewAll ? "on" : "", onclick: () => { CFG.viewAll = true; saveCfg(); fullRender(); } }, t("viewAll")),
      el("button", { class: CFG.viewAll ? "" : "on", onclick: () => { CFG.viewAll = false; if (!S.selFolder && S.order.length) S.selFolder = S.order[0]; saveCfg(); fullRender(); } }, t("viewNested"))),
    el("span", { class: "flash" }, S.flashText));
}
function updateBars() {
  const info = $("#quickbar .info");
  if (info) { const vis = visibleItems(), mod = S.items.filter(isModified).length, sel = S.selected.size;
    info.replaceChildren(t("itemsCount", vis.length), "  ·  ", t("modifiedCount", mod), sel ? "  ·  " + t("selectedCount", sel) : ""); }
  const dirty = S.items.some(isModified);
  const sv = $(".tb.save"); if (sv) sv.classList.toggle("dirty", dirty);
  const u = $(".tb.undo"), r = $(".tb.redo"), c = $(".tb.clr");
  if (u) u.disabled = !S.undo.length; if (r) r.disabled = !S.redo.length; if (c) c.disabled = !S.selected.size;
}

function cardEl(it) {
  const c = el("div", { class: "card", "data-id": it.id });
  const mini = (ic, tip, cls) => el("button", { class: "mini " + cls, title: tip, html: icon(ic) });
  const fh = (name, cls) => el("div", { class: "fh" }, el("b", {}, t(name)), el("span", { class: "cnt " + cls, title: t("tipCounter") }), mini("copy", t("copyField"), "cp"), mini("x", t("clearField"), "cl"));
  const thumb = el("div", { class: "thumb" });
  const src = convertFileSrc(it.path);
  if (it.kind === "video") { const v = el("video", { preload: "metadata", src: src + "#t=0.1" }); v.muted = true; thumb.append(v, el("span", { class: "play" }, "▶")); }
  else thumb.append(el("img", { src, loading: "lazy", decoding: "async", draggable: "false" }));
  c.append(
    el("div", { class: "chead" }, el("span", { class: "fname" }, it.name), el("span", { class: "mod", title: "●" }, "●"), el("span", { class: "err" })),
    el("div", { class: "cbody" }, thumb, el("div", { class: "fields" },
      fh("title", "ct"), el("input", { class: "fld f-title", spellcheck: "true" }),
      fh("description", "cd"), el("textarea", { class: "fld f-desc", rows: "2", spellcheck: "true" }),
      fh("keywords", "ck"), el("div", { class: "kw" }, el("input", { class: "kwin", placeholder: t("addKeyword"), spellcheck: "true" })))));
  it.el = c; patchCard(it, true); return c;
}
function fit(ta) { ta.style.height = "auto"; ta.style.height = Math.max(58, ta.scrollHeight + 2) + "px"; }
function patchCard(it, force, setFields) {
  const c = it.el; if (!c || (!c.isConnected && !force)) return;
  const v = it.values, ti = $(".f-title", c), de = $(".f-desc", c);
  if (ti.value !== v.title && (setFields || document.activeElement !== ti)) ti.value = v.title;
  if (de.value !== v.description && (setFields || document.activeElement !== de)) de.value = v.description;
  fit(de);
  const cnt = (sel, n, lim) => { const e = $(sel, c); e.textContent = `${n}/${lim}`; e.classList.toggle("over", n > lim); e.classList.toggle("ok", n <= lim); };
  cnt(".ct", chars(v.title), LIMIT_TITLE()); cnt(".cd", chars(v.description), LIMIT_DESC()); cnt(".ck", v.keywords.length, LIMIT_KW());
  c.classList.toggle("dirty", isModified(it)); c.classList.toggle("sel", S.selected.has(it.id));
  $(".err", c).textContent = it.error || ""; $(".err", c).title = it.error || "";
  renderChips(it);
}
function renderChips(it) {
  const area = $(".kw", it.el), input = $(".kwin", area);
  $$(".chip", area).forEach((x) => x.remove());
  it.values.keywords.forEach((k, i) => {
    const chip = el("span", { class: "chip", "data-i": i }, el("span", {}, k), el("button", { class: "x", title: t("tipRemoveKeyword"), "data-i": i }, "×"));
    area.insertBefore(chip, input);
  });
}
function fullRender() { renderSidebar(); renderQuickbar(); renderList(); updateBars(); }
function renderList() {
  const list = $("#list"), token = ++S.renderToken, vis = visibleItems();
  list.replaceChildren();
  if (!vis.length) {
    list.append(el("div", { class: "empty" }, el("h2", {}, S.search ? "—" : S.folders.length ? t("emptyFolder") : t("placeholderTitle"))));
    return;
  }
  let i = 0, lastFolder = null;
  const step = () => {
    if (token !== S.renderToken) return;
    const end = Math.min(vis.length, i + 30), frag = document.createDocumentFragment();
    for (; i < end; i++) {
      const it = vis[i];
      if (CFG.viewAll && S.order.length > 1 && it.folderKey !== lastFolder) { lastFolder = it.folderKey; frag.append(el("div", { class: "fgroup" }, el("span", { html: icon("folderPlain"), style: "display:inline-flex;width:14px;height:14px" }), it.folderName)); }
      frag.append(cardEl(it));
    }
    list.append(frag);
    if (i < vis.length) setTimeout(step, 0);
  };
  step();
}

// ───────────────────────── События списка ─────────────────────────
function itemOf(node) { const c = node.closest && node.closest(".card"); return c ? S.byId(+c.dataset.id) : null; }
S.byId = (id) => S.items.find((i) => i.id === id);
const list = $("#list");
list.addEventListener("input", (e) => {
  const it = itemOf(e.target); if (!it) return;
  if (e.target.classList.contains("f-title")) change([it], (x) => { x.values.title = e.target.value; }, it.id + "t");
  else if (e.target.classList.contains("f-desc")) change([it], (x) => { x.values.description = e.target.value; }, it.id + "d");
});
list.addEventListener("keydown", (e) => {
  if (!e.target.classList.contains("kwin")) return;
  const it = itemOf(e.target); if (!it) return;
  if (e.key === "Enter" || e.key === ",") { e.preventDefault(); addKeywords(it, e.target.value); e.target.value = ""; }
  else if (e.key === "Backspace" && !e.target.value && it.values.keywords.length) { change([it], (x) => { x.values.keywords = x.values.keywords.slice(0, -1); }); }
  else if (e.key === "Enter") e.preventDefault();
});
list.addEventListener("paste", (e) => {
  if (!e.target.classList.contains("kwin")) return;
  const it = itemOf(e.target), text = (e.clipboardData || window.clipboardData).getData("text");
  if (it && /[,;\n]/.test(text)) { e.preventDefault(); addKeywords(it, text); }
});
list.addEventListener("focusout", (e) => { if (e.target.classList.contains("kwin") && e.target.value.trim()) { const it = itemOf(e.target); if (it) { addKeywords(it, e.target.value); e.target.value = ""; } } });
list.addEventListener("focusin", (e) => { const it = itemOf(e.target); if (it && !S.selected.has(it.id)) { S.selected = new Set([it.id]); S.last = it.id; paintSelection(); updateBars(); } });
list.addEventListener("click", (e) => {
  const it = itemOf(e.target); if (!it) return;
  const x = e.target.closest(".x"), b = e.target.closest(".mini");
  if (x) { const i = +x.dataset.i; change([it], (m) => { m.values.keywords = m.values.keywords.filter((_, j) => j !== i); }); return; }
  if (b) {
    const f = b.closest(".fh") ? (b.closest(".fh").querySelector(".ct") ? "title" : b.closest(".fh").querySelector(".cd") ? "description" : "keywords") : null;
    if (!f) return;
    if (b.classList.contains("cp")) { const txt = f === "keywords" ? it.values.keywords.join(", ") : it.values[f]; navigator.clipboard && navigator.clipboard.writeText(txt).then(() => flash(t("copied"))); }
    else change([it], (m) => { if (f === "keywords") m.values.keywords = []; else m.values[f] = ""; });
    return;
  }
  if (!e.target.closest("input,textarea,.chip")) selectItem(it, e);
  else if (e.ctrlKey || e.shiftKey) selectItem(it, e);
});
list.addEventListener("contextmenu", (e) => {
  const it = itemOf(e.target); if (!it) return; e.preventDefault();
  if (!S.selected.has(it.id)) { S.selected = new Set([it.id]); paintSelection(); updateBars(); }
  showMenu(e.clientX, e.clientY, [
    { label: t("copyMeta"), fn: () => { S.buffer = snap(it); flash(t("copied")); } },
    ...(S.buffer ? [{ label: t("pasteMeta"), fn: pasteBuffer }] : []), { sep: true },
    { label: t("showInExplorer"), fn: () => invoke("reveal", { path: it.path }) },
    { label: t("clearSelected"), fn: clearSelectedAsk }]);
});
function pasteBuffer() {
  const targets = selectedItems(); if (!S.buffer || !targets.length) return;
  const n = change(targets, (x) => { x.values = { title: S.buffer.title, description: S.buffer.description, keywords: [...S.buffer.keywords] }; });
  flash(t("pasted", n));
}

// Перетаскивание ключевых слов: порядок внутри карточки и копирование в другую карточку
list.addEventListener("pointerdown", (e) => {
  const chip = e.target.closest(".chip"); if (!chip || e.target.closest(".x") || e.button !== 0) return;
  const it = itemOf(chip), idx = +chip.dataset.i, sx = e.clientX, sy = e.clientY;
  let dragging = false, ghost = null, line = null, drop = null;
  const move = (ev) => {
    if (!dragging) {
      if (Math.hypot(ev.clientX - sx, ev.clientY - sy) < 5) return;
      dragging = true; chip.classList.add("dragging");
      ghost = el("div", { class: "ghost" }, it.values.keywords[idx]); line = el("div", { class: "insline" }); document.body.append(ghost, line);
    }
    ghost.style.left = ev.clientX + 12 + "px"; ghost.style.top = ev.clientY + 8 + "px";
    $$(".kw.dropt").forEach((x) => x.classList.remove("dropt"));
    const under = document.elementFromPoint(ev.clientX, ev.clientY), area = under && under.closest(".kw");
    if (!area) { line.style.display = "none"; drop = null; return; }
    area.classList.add("dropt"); line.style.display = "block";
    const chips = $$(".chip", area); let pos = chips.length;
    for (let i = 0; i < chips.length; i++) {
      const r = chips[i].getBoundingClientRect();
      if (ev.clientY < r.top - 2 || (ev.clientY <= r.bottom + 2 && ev.clientX < r.left + r.width / 2)) { pos = i; break; }
    }
    const ref = chips[Math.min(pos, chips.length - 1)];
    if (ref) { const r = ref.getBoundingClientRect(); line.style.left = (pos < chips.length ? r.left - 4 : r.right + 2) + "px"; line.style.top = r.top + "px"; line.style.height = r.height + "px"; }
    drop = { area, pos };
  };
  const up = () => {
    document.removeEventListener("pointermove", move); document.removeEventListener("pointerup", up);
    if (!dragging) return;
    chip.classList.remove("dragging"); ghost.remove(); line.remove(); $$(".kw.dropt").forEach((x) => x.classList.remove("dropt"));
    if (!drop) return;
    const target = itemOf(drop.area), word = it.values.keywords[idx];
    if (target.id === it.id) change([it], (m) => { const a = [...m.values.keywords]; a.splice(idx, 1); a.splice(drop.pos > idx ? drop.pos - 1 : drop.pos, 0, word); m.values.keywords = a; });
    else if (!target.values.keywords.some((k) => k.toLowerCase() === word.toLowerCase())) change([target], (m) => { const a = [...m.values.keywords]; a.splice(drop.pos, 0, word); m.values.keywords = a; });
    else flash(t("keywordExists"));
  };
  document.addEventListener("pointermove", move); document.addEventListener("pointerup", up);
});

// ───────────────────────── Диалоги выбора ─────────────────────────
async function pickFolder(fav) {
  const r = await dialogApi.open({ directory: true, multiple: true, title: t("openFolder") });
  if (!r) return;
  for (const p of [].concat(r)) { if (fav) { if (!S.favs.some((f) => key(f) === key(p))) S.favs.push(p); saveSession(); renderSidebar(); } else await openPath(p); }
}
async function pickFiles() {
  const r = await dialogApi.open({ multiple: true, filters: [{ name: "JPG, MOV, MP4", extensions: ["jpg", "jpeg", "mov", "mp4"] }] });
  if (r) await openLoose([].concat(r));
}
function clearSelectedAsk() {
  const items = selectedItems(); if (!items.length) return;
  modal({ title: t("clearConfirmTitle"), body: [el("div", {}, t("clearConfirmText", items.length))], buttons: [
    { label: t("cancel") }, { label: t("clearAction"), danger: true, fn: () => { const n = change(items, (x) => { x.values = { title: "", description: "", keywords: [] }; x.pendingClear = true; }); flash(t("cleared", items.length)); } }] });
}

// ───────────────────────── CSV ─────────────────────────
const CSVX = {
  detect(text) {
    const c = { ",": 0, ";": 0, "\t": 0 }; let q = false;
    for (const ch of text) { if (ch === '"') q = !q; else if (!q) { if (ch === "\n" || ch === "\r") break; if (ch in c) c[ch]++; } }
    const best = Object.entries(c).sort((a, b) => b[1] - a[1])[0]; return best[1] > 0 ? best[0] : ",";
  },
  parse(text, d) {
    const rows = []; let row = [], field = "", q = false; const s = [...text];
    for (let i = 0; i < s.length; i++) {
      const ch = s[i];
      if (q) { if (ch === '"') { if (s[i + 1] === '"') { field += '"'; i++; } else q = false; } else field += ch; }
      else if (ch === '"') q = true;
      else if (ch === d) { row.push(field); field = ""; }
      else if (ch === "\n" || ch === "\r") { if (ch === "\r" && s[i + 1] === "\n") i++; row.push(field); field = ""; rows.push(row); row = []; }
      else field += ch;
    }
    if (field || row.length) { row.push(field); rows.push(row); }
    return rows.filter((r) => !(r.length === 1 && !r[0].trim()));
  },
  encode(rows, d = ",") {
    const esc = (x) => (x.includes(d) || x.includes('"') || x.includes("\n") || x.includes("\r") || x.startsWith(" ") || x.endsWith(" ") ? '"' + x.replace(/"/g, '""') + '"' : x);
    return rows.map((r) => r.map(esc).join(d)).join("\r\n") + "\r\n";
  },
};
const COLS = { filename: ["filename", "file name", "file", "name", "имя файла", "файл", "имя"], title: ["title", "заголовок", "название"], description: ["description", "описание", "caption"], keywords: ["keywords", "keyword", "tags", "ключевые слова", "ключевые_слова", "теги"] };
const colIndex = (names, header) => header.findIndex((h) => names.includes(h.trim().toLowerCase()));

async function importCSV() {
  const p = await dialogApi.open({ multiple: false, filters: [{ name: "CSV", extensions: ["csv", "txt"] }] });
  if (!p) return;
  let rows; try { const text = await invoke("read_text_auto", { path: p }); rows = CSVX.parse(text, CSVX.detect(text)); } catch (_) { return alertBox(t("csvReadError"), String(_)); }
  if (!rows.length) return alertBox(t("csvReadError"), "");
  const h = rows[0], fi = colIndex(COLS.filename, h), ti = colIndex(COLS.title, h), di = colIndex(COLS.description, h), ki = colIndex(COLS.keywords, h);
  if (fi < 0) return alertBox(t("csvNoFilename"), "");
  const exact = new Map(), stems = new Map();
  for (const it of S.items) {
    const n = it.name.toLowerCase(), st = n.replace(/\.[^.]+$/, "");
    (exact.get(n) || exact.set(n, []).get(n)).push(it); (stems.get(st) || stems.set(st, []).get(st)).push(it);
  }
  let imported = 0, missing = 0;
  const cell = (r, i) => (i >= 0 && i < r.length && r[i].trim() ? r[i].trim() : null);
  for (const r of rows.slice(1)) {
    const name = cell(r, fi); if (!name) continue;
    const n = name.toLowerCase(); let targets = exact.get(n);
    if (!targets) { const st = stems.get(n); if (st && st.length === 1) targets = st; }
    if (!targets) { missing++; continue; }
    const ttl = cell(r, ti), dsc = cell(r, di), kw = cell(r, ki);
    change(targets, (x) => {
      if (ttl != null) x.values.title = ttl; if (dsc != null) x.values.description = dsc;
      if (kw != null) x.values.keywords = cleanKeywords(kw.split(/[,;|\n]/));
    });
    imported++;
  }
  flash(t("csvImported", imported, missing));
}
function exportCSV() {
  const items = selectedItems().length ? selectedItems() : visibleItems(); if (!items.length) return;
  const rows = [["Filename", "Title", "Description", "Keywords"], ...items.map((it) => [it.name, it.values.title, it.values.description, it.values.keywords.join(", ")])];
  const tbl = el("table", { class: "pv" }, el("tr", {}, rows[0].map((x) => el("th", {}, x))), rows.slice(1, 201).map((r) => el("tr", {}, r.map((x) => el("td", { title: x }, x)))));
  modal({ title: `${t("csvPreview")} (${items.length})`, body: [tbl], buttons: [{ label: t("cancel") }, { label: t("export"), primary: true, fn: async () => {
    const first = selectedItems()[0];
    const path = await dialogApi.save({ defaultPath: (first ? first.name.replace(/\.[^.]+$/, "") : "metadata") + ".csv", filters: [{ name: "CSV", extensions: ["csv"] }] });
    if (!path) return;
    try { await invoke("write_text", { path, content: CSVX.encode(rows, ";") }); flash(t("csvExported", items.length)); } catch (e) { alertBox(t("erroring"), String(e)); } } }] });
}

// ───────────────────────── Настройки ─────────────────────────
function openSettings() {
  const num = (k, lbl) => el("div", { class: "row" }, el("label", {}, t(lbl)), el("input", { type: "number", min: "1", value: CFG[k], style: "width:90px", oninput: (e) => { const n = parseInt(e.target.value, 10); if (n > 0) { CFG[k] = n; saveCfg(); S.items.forEach((i) => patchCard(i)); } } }));
  modal({ title: t("settings"), buttons: [{ label: t("close"), primary: true }], tabs: [
    { label: t("tabAppearance"), render: () => el("div", {},
      el("div", { class: "row" }, el("label", {}, t("settingsLanguage")), el("span", { class: "seg" }, ["ru", "en"].map((l) => el("button", { class: CFG.language === l ? "on" : "", onclick: (e) => { CFG.language = l; saveCfg(); fullRender(); renderTop(); $(".ov").remove(); openSettings(); } }, l === "ru" ? "Русский" : "English")))),
      el("div", { class: "hint" }, t("settingsTheme")),
      el("div", { class: "themes" }, THEMES.map((th) => el("div", { class: "theme" + (CFG.theme === th.id ? " on" : ""), onclick: (e) => { CFG.theme = th.id; saveCfg(); applyTheme(); $$(".theme").forEach((x) => x.classList.remove("on")); e.currentTarget.classList.add("on"); } },
        el("div", { class: "sw" }, ["window", "card", "accent", "selection"].map((k) => el("i", { style: `background:#${th[k]}` }))), CFG.language === "en" ? th.en : th.ru)))) },
    { label: t("tabCopyright"), render: () => el("div", {},
      el("div", { class: "row" }, el("label", {}, t("settingsCopyrightToggle")), el("input", { type: "checkbox", checked: CFG.copyrightEnabled, onchange: (e) => { CFG.copyrightEnabled = e.target.checked; saveCfg(); } })),
      el("div", { class: "row" }, el("label", {}, t("copyrightText")), el("input", { type: "text", value: CFG.copyrightText, style: "flex:1;min-width:260px", oninput: (e) => { CFG.copyrightText = e.target.value; saveCfg(); } }))) },
    { label: t("tabLimits"), render: () => el("div", {}, num("limitTitle", "limitTitle"), num("limitDescription", "limitDescription"), num("limitKeywords", "limitKeywords"),
      el("div", { class: "hint" }, t("limitsHint")),
      el("button", { class: "btn", onclick: () => { Object.assign(CFG, { limitTitle: 100, limitDescription: 200, limitKeywords: 49 }); saveCfg(); S.items.forEach((i) => patchCard(i)); $(".ov").remove(); openSettings(); } }, t("resetLimits"))) },
  ] });
}
async function exportSettings() {
  const path = await dialogApi.save({ defaultPath: "MetaFlow-settings.json", filters: [{ name: "JSON", extensions: ["json"] }] }); if (!path) return;
  const { language, theme, copyrightEnabled, copyrightText, limitTitle, limitDescription, limitKeywords } = CFG;
  await invoke("write_text", { path, content: JSON.stringify({ version: 1, language, theme, copyrightEnabled, copyrightText, limitTitle, limitDescription, limitKeywords }, null, 2) });
  flash(t("settingsExported"));
}
async function importSettings() {
  const p = await dialogApi.open({ multiple: false, filters: [{ name: "JSON", extensions: ["json"] }] }); if (!p) return;
  try {
    const s = JSON.parse(await invoke("read_text_auto", { path: p }));
    for (const k of ["language", "theme", "copyrightEnabled", "copyrightText", "limitTitle", "limitDescription", "limitKeywords"]) if (s[k] != null) CFG[k] = s[k];
    saveCfg(); applyTheme(); renderTop(); fullRender(); S.items.forEach((i) => patchCard(i)); flash(t("settingsImported"));
  } catch (e) { alertBox(t("erroring"), String(e)); }
}
async function about() {
  let v = "0.61", ev = "—";
  try { v = await TAURI.app.getVersion(); } catch (_) {}
  try { ev = (await exif(["-ver"])).stdout.trim() || "—"; } catch (e) { ev = e.message; }
  modal({ title: "MetaFlow", body: [el("div", { class: "row" }, el("label", {}, t("appVersion")), v), el("div", { class: "row" }, el("label", {}, t("exiftoolVersion")), ev)], buttons: [{ label: t("close"), primary: true }] });
}

// ───────────────────────── Горячие клавиши, окно, запуск ─────────────────────────
document.addEventListener("keydown", (e) => {
  if (!(e.ctrlKey || e.metaKey)) return;
  const k = e.key.toLowerCase(), inField = /INPUT|TEXTAREA/.test((e.target || {}).tagName || "");
  if (k === "s") { e.preventDefault(); saveAll(); }
  else if (k === "z" && !e.shiftKey) { e.preventDefault(); doUndo(); }
  else if ((k === "z" && e.shiftKey) || k === "y") { e.preventDefault(); doRedo(); }
  else if (k === "o") { e.preventDefault(); pickFolder(false); }
  else if (k === "a" && !inField) { e.preventDefault(); S.selected = new Set(visibleItems().map((i) => i.id)); paintSelection(); updateBars(); }
});
document.addEventListener("contextmenu", (e) => { if (!e.target.closest("#list,#sidebar")) e.preventDefault(); });
$("#handle").textContent = "‹ ›";
$("#handle").title = "";
function applySidebar() { document.body.classList.toggle("collapsed", !!CFG.sidebarCollapsed); $("#handle").textContent = CFG.sidebarCollapsed ? "›" : "‹ ›"; }
$("#handle").addEventListener("click", () => { CFG.sidebarCollapsed = !CFG.sidebarCollapsed; saveCfg(); applySidebar(); });

(async function init() {
  applyTheme(); applySidebar(); renderTop(); fullRender();
  try {
    const win = TAURI.window.getCurrentWindow();
    win.onCloseRequested(async (ev) => {
      const n = S.items.filter(isModified).length; if (!n) return;
      ev.preventDefault();
      const a = await askUnsaved(n);
      if (a === "cancel") return;
      if (a === "save" && !(await saveAll())) return;
      await win.destroy();
    });
    TAURI.event.listen("tauri://drag-enter", () => $("#drop").classList.add("on"));
    TAURI.event.listen("tauri://drag-leave", () => $("#drop").classList.remove("on"));
    TAURI.event.listen("tauri://drag-drop", (e) => { $("#drop").classList.remove("on"); if (e.payload && e.payload.paths) handlePaths(e.payload.paths); });
  } catch (_) {}
  let sess = {}; try { sess = JSON.parse(localStorage.getItem("mf.session") || "{}"); } catch (_) {}
  S.favs = sess.favs || [];
  renderSidebar();
  for (const p of sess.opened || []) { try { await openRef(refOf(p), { select: false }); } catch (_) {} }
  if (S.order.length && !S.selFolder) S.selFolder = S.order[0];
  fullRender();
})();
