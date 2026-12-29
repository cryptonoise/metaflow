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
  exiftoolMissing: ["ExifTool не удалось распаковать или найти", "ExifTool could not be unpacked or found"],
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
Object.assign(TABLE, {
  viewAll: ["Все папки", "All Folders"],
  tbOpen: ["Открыть", "Open"], tbFindReplace: ["Найти и заменить", "Find & Replace"], tbAppend: ["Добавить в конец", "Append"],
  tbView: ["Вид", "View"], tbClear: ["Очистить", "Clear"],
  tipFindReplace: ["Найти и заменить текст в метаданных (в выбранных или во всех показанных файлах)", "Find and replace text in metadata (selected or all shown files)"],
  tipAppend: ["Добавить текст в конец полей выбранных файлов", "Append text to the fields of the selected files"],
  tipView: ["Вид: «Все папки» — файлы всех добавленных папок, «Выбранная папка» — только активной", "View: All Folders shows every added folder, Selected Folder only the active one"],
  menuSettings: ["Настройки…", "Settings…"], menuSave: ["Сохранить", "Save"],
  tipPin: ["Закрепить избранное вверху списка", "Pin favorites at the top of the list"],
  kwNumbers: ["Показывать нумерацию ключевых слов", "Show keyword numbers"], kwTop10: ["Подсвечивать топ-10 ключевых слов", "Highlight the top 10 keywords"],
  kwDups: ["Подсвечивать дубли", "Highlight duplicates"], spellCheck: ["Проверка орфографии", "Spell check"],
  settingsThumb: ["Размер превью", "Thumbnail size"], settingsKeywordSize: ["Размер блоков ключевых слов", "Keyword block size"],
  settingsKeywordHint: ["Меняет размер блоков ключевых слов в карточках и в редакторе.", "Changes the size of keyword blocks in cards and in the editor."],
  duplicates: ["Дубли ключевых слов", "Keyword duplicates"],
  tipLimitTitle: ["Максимум символов в заголовке. Выше счётчик краснеет", "Maximum title length. The counter turns red above it"],
  tipLimitDescription: ["Максимум символов в описании. Выше счётчик краснеет", "Maximum description length. The counter turns red above it"],
  tipLimitKeywords: ["Максимум ключевых слов. Выше счётчик краснеет", "Maximum number of keywords. The counter turns red above it"],
  tipLimitDuplicates: ["Сколько раз слово может повторяться в ключевых словах (с формами и в составе фраз). Больше — слова подсвечиваются", "How many times a word may repeat across keywords (including forms and phrases). Above that the words are highlighted"],
  limitsHint: ["Выше лимита счётчик становится красным. «Дубли ключевых слов»: сколько раз одно слово может повторяться, учитываются только ключевые слова.", "A counter turns red above its limit. “Keyword duplicates”: how many times one word may repeat; only keywords are counted."],
  copyrightSet: ["В файлы будет записано:", "Will be written to files:"], copyrightEmpty: ["Поле Copyright в файлах будет очищено", "The Copyright field in files will be cleared"],
  copyrightLeadingSpace: ["Текст не может начинаться с пробела", "Text cannot start with a space"], copyrightPlaceholder: ["Copyright", "Copyright"],
  colorTip: ["Выбрать цвет: готовые цвета или палитра", "Choose a color: presets or the palette"], colorReset: ["Сброс", "Reset"], colorApply: ["ОК", "OK"],
  searchPlaceholder: ["Поиск по заголовку, описанию, ключевым словам…", "Search title, description, keywords…"],
  findLabel: ["Искать:", "Find:"], replaceLabel: ["Заменить на:", "Replace with:"], matchCase: ["Учитывать регистр букв", "Match case"], wholeWords: ["Только целые слова", "Whole words only"],
  replaceTarget: ["Будет применено к файлам: %d", "Will be applied to files: %d"], replaceResult: ["Заменено вхождений: %d, файлов: %d", "Replacements: %d, files: %d"], replaceAction: ["Заменить", "Replace"],
  appendToEnd: ["Добавление текста в конец полей", "Append Text to Fields"],
  appendHint: ["Текст будет добавлен в конец заголовка и описания каждого выбранного файла. Ключевые слова через запятую.", "The text is appended to the end of every selected file’s title and description. Keywords are comma-separated."],
  appendSelected: ["Выбрано файлов: %d", "Selected files: %d"], appendPosition: ["Позиция слов (с 1, пусто — в конец)", "Keyword position (from 1, empty = end)"],
  apply: ["Применить", "Apply"], appendResult: ["Добавлено в файлов: %d", "Appended to files: %d"],
});
Object.assign(TABLE, {
  tbRewrite: ["Перезаписать", "Rewrite"], tipRewrite: ["Перезаписать метаданные выбранных файлов (даже если они не менялись)", "Rewrite the metadata of the selected files (even if unchanged)"],
  tipRewriteOne: ["Перезаписать метаданные этого файла", "Rewrite this file’s metadata"],
  showMetadata: ["Показать все метаданные", "Show all metadata"], mdTitle: ["Все метаданные — %s", "All metadata — %s"],
  mdLoading: ["Чтение метаданных…", "Reading metadata…"], mdEmpty: ["Метаданных не найдено", "No metadata found"], mdField: ["Поле", "Field"], mdParam: ["Значение", "Value"],
  mdCopyAll: ["Копировать всё", "Copy all"], mdGroupLabel: ["Группа", "Group"],
  csvNoItems: ["Сначала добавьте файлы или папки, к которым относится CSV", "Add the files or folders the CSV refers to first"],
  rewritten: ["Перезаписано файлов: %d", "Files rewritten: %d"],
});
Object.assign(TABLE, {
  copyTitle: ["Копировать заголовок", "Copy title"], copyDescription: ["Копировать описание", "Copy description"], copyKeywords: ["Копировать ключевые слова", "Copy keywords"], copyName: ["Копировать имя файла", "Copy file name"],
  tipLabel: ["Цветная метка файла", "File color label"], removeFromListMenu: ["Убрать из списка", "Remove from list"],
  removeConfirm: ["В %d файлах есть несохранённые изменения. Убрать их из списка без сохранения?", "%d files have unsaved changes. Remove them from the list without saving?"], removeAction: ["Убрать", "Remove"],
});
Object.assign(TABLE, {
  toolbarEditorTitle: ["Настройка панелей", "Customize Toolbars"],
  tbEditorHint: ["Перетащите кнопки на панель инструментов или панель быстрого доступа (над списком). Чтобы убрать кнопку, перетащите её обратно в эту область.", "Drag buttons onto the toolbar or the quick bar above the list. To remove a button, drag it back into this area."],
  tbLabelPosition: ["Подпись кнопок:", "Button labels:"], labelLeft: ["Слева", "Left"], labelRight: ["Справа", "Right"], labelBottom: ["Снизу", "Below"],
  labelsShowAll: ["Показать подписи", "Show Labels"], labelsHideAll: ["Скрыть подписи", "Hide Labels"], tbReset: ["По умолчанию", "Restore Defaults"], done: ["Готово", "Done"],
  tbSeparator: ["Разделитель", "Separator"], tbSpace: ["Интервал", "Space"], tbFlexible: ["Гибкий интервал", "Flexible Space"], tbSearch: ["Строка поиска", "Search Field"],
  customize: ["Настроить…", "Customize…"], showLabel: ["Показать подпись", "Show Label"], hideLabel: ["Скрыть подпись", "Hide Label"], removeFromBar: ["Убрать с панели", "Remove from Bar"],
});
Object.assign(TABLE, {
  tabMenu: ["Контекстное меню", "Context Menu"],
  ctxCopy: ["Копировать все поля", "Copy All Fields"],
  ctxPaste: ["Вставить все поля", "Paste All Fields"],
  copyGroup: ["Копировать", "Copy"],
  labelsMenuName: ["Метки", "Labels"],
  separatorName: ["— разделитель —", "— separator —"],
  fileName: ["Имя файла", "File Name"],
  menuDragHint: ["Перетаскивайте пункты меню, чтобы поменять их позиции", "Drag menu items to reorder them"],
  menuDropHere: ["Перетащите кнопку сюда", "Drop a button here"],
  trayHint: ["Перетащите пункт из лотка в меню. Чтобы убрать пункт, перетащите его обратно сюда", "Drag an item from the tray into the menu. Drag it back here to remove it"],
});
Object.assign(TABLE, { tipSelectCard: ["Выбрать файл (для «Перезаписать», «Очистить», «Добавить в конец»)", "Select file (for Rewrite, Clear, Append)"] });
Object.assign(TABLE, {
  videoUnsupportedShort: ["Формат не воспроизводится. Нажмите, чтобы подготовить просмотр", "Format can’t be played. Click to prepare a preview"],
  videoNeedFfmpeg: ["Для просмотра этого формата нужен ffmpeg: положите ffmpeg.exe рядом с программой или добавьте его в PATH. Метаданные редактируются как обычно.", "Previewing this format needs ffmpeg: put ffmpeg.exe next to the app or add it to PATH. Metadata can be edited as usual."],
  videoConverting: ["Подготовка просмотра…", "Preparing preview…"],
  videoUnsupported: ["Видео этого формата (например, HEVC или ProRes) не воспроизводится в программе. Метаданные редактируются как обычно.", "This video format (for example HEVC or ProRes) can’t be played in the app. Metadata can be edited as usual."],
  colorBrightness: ["Яркость", "Brightness"],
});
Object.assign(TABLE, {
  presetName: ["Название пресета", "Preset name"],
  presetAdd: ["Добавить к ключевым словам", "Add to keywords"],
  presetReplace: ["Заменить ключевые слова", "Replace keywords"],
  presetDelete: ["Удалить пресет", "Delete preset"],
  presetSave: ["Сохранить ключевые слова как пресет…", "Save keywords as preset…"],
  tipPresets: ["Пресеты ключевых слов. Применяются ко всем выбранным карточкам, если выбрано несколько", "Keyword presets. Applied to all selected cards when several are selected"],
});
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
// Цвета подсветки: пусто — цвет текущей темы (всегда из готовой палитры), иначе выбор пользователя
const KW_PRESETS = ["#F8D5C0", "#F4C4BE", "#F7E3A8", "#F2C84B", "#BFE36A", "#B8E0C8", "#C9E0F5", "#DCD3F2", "#C9A8F0", "#F5B26B", "#F29B9B", "#E5484D"];
const KW_DEF = {
  dark: { Top10: "#F5B26B", Dup: "#C9A8F0", Spell: "#E5484D" }, light: { Top10: "#F2C84B", Dup: "#C9A8F0", Spell: "#E5484D" }, mint: { Top10: "#F8D5C0", Dup: "#C9A8F0", Spell: "#E5484D" },
  forest: { Top10: "#F2C84B", Dup: "#C9A8F0", Spell: "#F29B9B" }, sunset: { Top10: "#F7E3A8", Dup: "#C9E0F5", Spell: "#F29B9B" }, sand: { Top10: "#B8E0C8", Dup: "#C9A8F0", Spell: "#E5484D" },
};
const kwDefault = (kind) => (KW_DEF[CFG.theme] || KW_DEF.dark)[kind];
const kwColor = (kind) => CFG["color" + kind] || kwDefault(kind);
function applyPrefs() {
  const th = THEMES.find((x) => x.id === CFG.theme) || THEMES[0], r = document.documentElement.style;
  r.setProperty("--thumb", CFG.thumbSize + "px"); r.setProperty("--kws", String(CFG.keywordScale));
  r.setProperty("--c-top10", kwColor("Top10")); r.setProperty("--c-dup", kwColor("Dup")); r.setProperty("--c-spell", kwColor("Spell"));
  r.setProperty("--top-a", th.dark ? "50%" : "100%"); r.setProperty("--dup-a", th.dark ? "60%" : "90%");
  document.body.classList.toggle("nonum", !CFG.showKeywordNumbers); document.body.classList.toggle("dark", !!th.dark);
}
function applyTheme() {
  const th = THEMES.find((x) => x.id === CFG.theme) || THEMES[0];
  const r = document.documentElement.style, a = th.accent;
  const rgb = [0, 2, 4].map((i) => parseInt(a.slice(i, i + 2), 16)).join(",");
  const set = (k, v) => r.setProperty(k, v);
  for (const k of ["window", "sidebar", "card", "field", "chip", "accent", "text", "secondary", "border", "selection"]) set("--" + k, H(th[k]));
  set("--header", th.header ? H(th.header) : `rgba(${rgb},${th.dark ? 0.2 : 0.16})`);
  r.colorScheme = th.dark ? "dark" : "light";
  applyPrefs();
}

// ───────────────────────── Настройки ─────────────────────────
const DEFAULTS = { language: "ru", theme: "dark", copyrightEnabled: false, copyrightText: "", limitTitle: 100, limitDescription: 200, limitKeywords: 49, limitDuplicates: 4,
  thumbSize: 200, keywordScale: 1, showKeywordNumbers: true, spellCheck: true, highlightTop10: true, highlightDups: true, colorTop10: "", colorDup: "", colorSpell: "", keywordPresets: [],
  favoritesPinned: false, sidebarCollapsed: false, sidebarWidth: 250, editorHeight: 0, cardMenuItems: "edit,sep,copyAll,pasteAll,sep,group,sep,labels,sep,meta,finder,remove", cardMenuTiles: "title,description,keywords,name", toolbarLayout: null, quickLayout: null, labelPosition: "bottom", viewAll: true };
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
  rewrite: '<path d="M21 12a9 9 0 0 0-9-9 9.75 9.75 0 0 0-6.74 2.74L3 8"/><path d="M3 3v5h5"/><path d="M3 12a9 9 0 0 0 9 9 9.75 9.75 0 0 0 6.74-2.74L21 16"/><path d="M16 16h5v5"/>',
  findReplace: '<circle cx="11" cy="11" r="6"/><line x1="20" y1="20" x2="15.5" y2="15.5"/><line x1="3" y1="5" x2="8" y2="5"/><line x1="3" y1="11" x2="5" y2="11"/><line x1="3" y1="17" x2="8" y2="17"/>',
  append: '<line x1="3" y1="6" x2="21" y2="6"/><line x1="3" y1="12" x2="14" y2="12"/><line x1="3" y1="18" x2="14" y2="18"/><line x1="19" y1="14" x2="19" y2="21"/><line x1="15.5" y1="17.5" x2="22.5" y2="17.5"/>',
  eye: '<path d="M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z"/><circle cx="12" cy="12" r="3"/>',
  eraser: '<path d="m7 21-4.3-4.3c-1-1-1-2.5 0-3.4l9.6-9.6c1-1 2.5-1 3.4 0l5.6 5.6c1 1 1 2.5 0 3.4L13 21"/><path d="M22 21H7"/><path d="m5 11 9 9"/>',
  docDown: '<path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><polyline points="14 3 14 8 19 8"/><line x1="12" y1="10.5" x2="12" y2="17"/><polyline points="9.5 14.5 12 17 14.5 14.5"/>',
  docUp: '<path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><polyline points="14 3 14 8 19 8"/><line x1="12" y1="17" x2="12" y2="10.5"/><polyline points="9.5 13 12 10.5 14.5 13"/>',
  star: '<polygon points="12 2 15.1 8.6 22 9.3 16.8 14 18.2 21 12 17.5 5.8 21 7.2 14 2 9.3 8.9 8.6"/>',
  pin: '<path d="M12 17v5"/><path d="M9 3h6l-1 7 3 3v2H7v-2l3-3z"/>',
  plus: '<line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/>',
  film: '<rect x="3" y="4" width="18" height="16" rx="2"/><line x1="7" y1="4" x2="7" y2="20"/><line x1="17" y1="4" x2="17" y2="20"/><line x1="3" y1="9" x2="7" y2="9"/><line x1="3" y1="15" x2="7" y2="15"/><line x1="17" y1="9" x2="21" y2="9"/><line x1="17" y1="15" x2="21" y2="15"/>',
  photo: '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="10" r="1.6"/><path d="m21 16-5-5-8 8"/>',
  play: '<polygon points="6 4 20 12 6 20"/>', pause: '<rect x="6" y="4" width="4" height="16"/><rect x="14" y="4" width="4" height="16"/>',
  edit: '<path d="M12 20h9"/><path d="M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z"/>',
  info: '<circle cx="12" cy="12" r="10"/><line x1="12" y1="16" x2="12" y2="12"/><line x1="12" y1="8" x2="12.01" y2="8"/>',
  listrect: '<rect x="3" y="4" width="18" height="16" rx="2"/><line x1="7" y1="9" x2="17" y2="9"/><line x1="7" y1="13" x2="17" y2="13"/><line x1="7" y1="17" x2="13" y2="17"/>',
  back: '<path d="M9 14 4 9l5-5"/><path d="M4 9h10.5a5.5 5.5 0 0 1 0 11H11"/>',
  textT: '<polyline points="4 7 4 4 20 4 20 7"/><line x1="9" y1="20" x2="15" y2="20"/><line x1="12" y1="4" x2="12" y2="20"/>',
  alignleft: '<line x1="3" y1="6" x2="21" y2="6"/><line x1="3" y1="12" x2="15" y2="12"/><line x1="3" y1="18" x2="18" y2="18"/>',
  tag: '<path d="M20.6 13.4 13.4 20.6a2 2 0 0 1-2.8 0L3 13V3h10l7.6 7.6a2 2 0 0 1 0 2.8z"/><circle cx="7.5" cy="7.5" r="1.2"/>',
  doc: '<path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><polyline points="14 3 14 8 19 8"/>',
  chevL: '<polyline points="15 6 9 12 15 18"/>',
  chevR: '<polyline points="9 6 15 12 9 18"/>', chevD: '<polyline points="6 9 12 15 18 9"/>',
  paint: '<path d="M18.4 2.6 14 7l-1.6-1.6a2 2 0 0 0-2.8 0L8 7l9 9 1.6-1.6a2 2 0 0 0 0-2.8L17 10l4.4-4.4a2.1 2.1 0 1 0-3-3z"/><path d="M9 8c-2 3-4 3.5-7 4l8 10c2-1 6-5 6-7"/>',
  copyright: '<circle cx="12" cy="12" r="10"/><path d="M14.8 14.8a4 4 0 1 1 0-5.6"/>',
  num: '<text x="1" y="17" font-size="11" font-weight="700" fill="currentColor" stroke="none" font-family="Segoe UI,sans-serif">123</text>',
  image: '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="10" r="1.6"/><path d="m21 16-5-5-8 8"/>',
  textsize: '<polyline points="4 7 4 4 14 4 14 7"/><line x1="9" y1="4" x2="9" y2="20"/><line x1="7" y1="20" x2="11" y2="20"/><polyline points="15 13 15 11 21 11 21 13"/><line x1="18" y1="11" x2="18" y2="20"/>',
  menu: '<line x1="3" y1="6" x2="21" y2="6"/><line x1="3" y1="12" x2="21" y2="12"/><line x1="3" y1="18" x2="21" y2="18"/>',
};
const icon = (n) => `<svg viewBox="0 0 24 24">${ICONS[n]}</svg>`;

// Дубли: слово, повторяющееся в ключевых словах чаще лимита (с формами и в составе фраз) — как в версии для macOS
const DSKIP = new Set(["a", "an", "the", "of", "in", "on", "at", "and", "with", "for", "to"]);
const DIRR = { leaves: "leaf", people: "person", children: "child", men: "man", women: "woman", mice: "mouse", geese: "goose", feet: "foot", teeth: "tooth" };
function dstem(w) {
  if (DIRR[w]) return DIRR[w];
  if (w.length > 4 && w.endsWith("ies")) return w.slice(0, -3) + "y";
  if (["ches", "shes", "xes", "sses", "zes"].some((x) => w.endsWith(x))) return w.slice(0, -2);
  if (w.length > 3 && w.endsWith("s") && !["ss", "us", "is"].some((x) => w.endsWith(x))) return w.slice(0, -1);
  return w;
}
const dtokens = (str) => (str.match(/[\p{L}\p{N}]+|[^\p{L}\p{N}]+/gu) || []).map((x) => ({ text: x, word: /^[\p{L}\p{N}]/u.test(x) }));
function repeatedStems(kws, limit) {
  const count = new Map();
  for (const kw of kws) {
    const ws = new Set(dtokens(kw).filter((x) => x.word).map((x) => x.text.toLowerCase()).filter((w) => !DSKIP.has(w)).map(dstem));
    for (const w of ws) count.set(w, (count.get(w) || 0) + 1);
  }
  return new Set([...count].filter(([, n]) => n > limit).map(([w]) => w));
}
const isRepeated = (word, stems) => { const w = word.toLowerCase(); return !DSKIP.has(w) && stems.has(dstem(w)); };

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
// Copyright: что будет записано в файлы (null — не трогать). Любое добавление, изменение или удаление текста
// считается изменением метаданных каждого файла: на карточках появляется индикатор, «Сохранить» записывает всё.
const effCopyright = () => (CFG.copyrightEnabled ? CFG.copyrightText.trim() : null);
function loadCrBase() {
  const raw = localStorage.getItem("mf.crBase");
  if (raw === null) { const e = effCopyright(); localStorage.setItem("mf.crBase", JSON.stringify(e)); return e; }
  try { return JSON.parse(raw); } catch (_) { return null; }
}
const crDirty = (it) => { const e = effCopyright(); return e !== null && e !== (it.cr !== undefined ? it.cr : S.crBase); };
const isModified = (it) => !sameVals(it.values, it.saved) || it.pendingClear || crDirty(it);
function copyrightChanged() { S.items.forEach((i) => patchCard(i)); updateBars(); }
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
  // CSV, брошенный на окно, импортируется как «Импорт из CSV»; папки и файлы открываются как обычно
  const csvs = paths.filter((p) => /\.csv$/i.test(p)), rest = paths.filter((p) => !/\.csv$/i.test(p));
  if (rest.length) {
    const infos = await invoke("path_info", { paths: rest });
    const dirs = infos.filter((i) => i.is_dir).map((i) => i.path), files = infos.filter((i) => !i.is_dir).map((i) => i.path).filter((p) => /\.(jpe?g|mov|mp4)$/i.test(p));
    for (const d of dirs) await openPath(d);
    if (files.length) await openLoose(files);
  }
  for (const c of csvs) await importCSVFile(c);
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
function paintSelection() { $$(".card").forEach((c) => { const on = S.selected.has(+c.dataset.id); c.classList.toggle("sel", on); const b = $(".csel", c); if (b) b.checked = on; }); }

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
async function writeItems(list, copyright) {
  let ok = 0, bad = 0;
  await withBusy(t("saving", 0, list.length), async (setLabel) => {
    for (let i = 0; i < list.length; i += 40) {
      const chunk = list.slice(i, i + 40);
      setLabel(t("saving", i, list.length)); flash(t("saving", i, list.length));
      const errors = await execute(chunk.map((it) => ({ id: it.id, path: it.path, args: [...(it.pendingClear ? clearArgs(it.kind) : []), ...writeArgs(it.kind, it.values, copyright)] })));
      for (const it of chunk) {
        if (errors.has(it.id)) { it.error = errors.get(it.id); bad++; }
        else { it.saved = { ...it.values, keywords: [...it.values.keywords] }; it.pendingClear = false; it.error = null; if (copyright !== null) it.cr = copyright; ok++; }
        patchCard(it);
      }
    }
  });
  return { ok, bad };
}
async function saveAll() {
  const mod = S.items.filter(isModified);
  if (!mod.length) { flash(t("noChanges")); return true; }
  const over = mod.filter(overLimit);
  if (over.length && !(await confirmOver(over))) return false;
  const copyright = effCopyright();   // включён и пусто — Copyright в файле очищается
  const { ok, bad } = await writeItems(mod, copyright);
  if (!bad && copyright !== null) { S.crBase = copyright; localStorage.setItem("mf.crBase", JSON.stringify(copyright)); S.items.forEach((i) => { delete i.cr; }); }
  flash(bad ? t("saveFailed", bad) : t("saved", ok)); updateBars();
  return bad === 0;
}
// «Перезаписать»: записывает метаданные выбранных файлов, даже если в них ничего не менялось
async function rewriteItems(items) {
  if (!items.length) return true;
  const over = items.filter(overLimit);
  if (over.length && !(await confirmOver(over))) return false;
  const { ok, bad } = await writeItems(items, effCopyright());
  flash(bad ? t("saveFailed", bad) : t("rewritten", ok)); updateBars();
  return bad === 0;
}
const rewriteSelected = () => rewriteItems(selectedItems());
function confirmOver(items) {
  return new Promise((resolve) => {
    const ul = el("ul", { class: "flist" }, items.map((it) => el("li", {}, el("b", {}, it.name), "  ",
      [chars(it.values.title) > LIMIT_TITLE() ? `${t("title")} ${chars(it.values.title)}/${LIMIT_TITLE()}` : "", chars(it.values.description) > LIMIT_DESC() ? `${t("description")} ${chars(it.values.description)}/${LIMIT_DESC()}` : "", it.values.keywords.length > LIMIT_KW() ? `${t("keywords")} ${it.values.keywords.length}/${LIMIT_KW()}` : ""].filter(Boolean).join(" · "))));
    const m = modal({ title: t("overTitle"), body: [el("div", {}, t("overText")), ul], buttons: [
      { label: t("cancel"), fn: () => resolve(false) }, { label: t("saveAnyway"), primary: true, fn: () => resolve(true) }] });
  });
}

// ───────────────────────── Окна ─────────────────────────
function modal({ title, body, buttons = [], tabs, tab = 0, cls = "" }) {
  const ov = el("div", { class: "ov" }), dlg = el("div", { class: "dlg " + cls });
  const bodyEl = el("div", { class: "body" }, body);
  const close = () => ov.remove();
  if (title) {   // заголовок с ручкой «≡»: за него окно можно перетащить, как в macOS
    const h = el("h3", { class: "dlgh" }, el("span", { class: "grip", html: icon("menu") }), el("span", {}, title));
    let ox = 0, oy = 0;
    h.addEventListener("pointerdown", (e) => {
      if (e.button !== 0) return; e.preventDefault(); capture(h, e);
      const sx = e.clientX - ox, sy = e.clientY - oy;
      const mv = (ev) => { ox = clampN(ev.clientX - sx, -innerWidth / 2, innerWidth / 2); oy = clampN(ev.clientY - sy, -(innerHeight / 2 - 40), innerHeight / 2 - 40); dlg.style.transform = `translate(${ox}px,${oy}px)`; };
      const up = () => { h.removeEventListener("pointermove", mv); h.removeEventListener("pointerup", up); };
      h.addEventListener("pointermove", mv); h.addEventListener("pointerup", up);
    });
    dlg.append(h);
  }
  if (tabs) {
    const bar = el("div", { class: "tabs" + (tabs.some((x) => x.icon) ? " icons" : "") });
    tabs.forEach((tb, i) => {
      const b = el("button", { onclick: () => { $$("button", bar).forEach((x) => x.classList.remove("on")); b.classList.add("on"); bodyEl.replaceChildren(tb.render()); } },
        tb.icon ? el("span", { html: icon(tb.icon) }) : null, el("span", {}, tb.label));
      if (i === tab) b.classList.add("on"); bar.append(b);
    });
    dlg.append(bar); bodyEl.replaceChildren(tabs[tab].render());
  }
  dlg.append(bodyEl);
  const foot = el("div", { class: "foot" });
  for (const b of buttons) foot.append(el("button", { class: "btn" + (b.primary ? " primary" : "") + (b.danger ? " danger" : "") + (b.soft ? " soft" : ""), onclick: () => { if (!b.keep) close(); b.fn && b.fn(); } }, b.label));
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
// Индикатор обработки: три точки внутри скобок смещаются слева направо по одной позиции, цикл ~1 с
const slidingDots = (i) => { const pos = i % 4, slots = Array(6).fill(" "); for (let k = 0; k < 3; k++) slots[pos + k] = "•"; return "[" + slots.join(" ") + "]"; };
async function withBusy(label, fn) {
  const box = $("#busy"); busyDepth++;
  let i = 0, timer = null, iv = null;
  const setLabel = (x) => { $(".label", box).textContent = x; };
  setLabel(label);
  timer = setTimeout(() => { box.classList.add("on"); const s = $(".spin", box); s.style.color = "var(--accent)"; s.textContent = slidingDots(0); if (!matchMedia("(prefers-reduced-motion: reduce)").matches) iv = setInterval(() => { s.textContent = slidingDots(i++); }, 250); }, 2000);
  try { return await fn(setLabel); }
  finally { clearTimeout(timer); if (iv) clearInterval(iv); if (--busyDepth <= 0) box.classList.remove("on"); }
}
function showMenu(x, y, items) {
  const m = $("#ctx"); m.replaceChildren();
  for (const it of items) {
    if (it.sep) { m.append(el("hr", { style: "border:0;border-top:1px solid var(--border);margin:4px 0" })); continue; }
    if (it.tiles) {   // группа плиток «Копировать»: иконка и подпись по центру
      m.append(el("div", { class: "mcap" }, it.caption || ""), el("div", { class: "mtiles" }, it.tiles.map((tl) => el("div", { class: "mtile", onclick: () => { hideMenu(); tl.fn(); } }, el("span", { class: "gl", html: icon(tl.icon) }), el("span", {}, tl.label)))));
      continue;
    }
    if (it.dots) {    // ряд цветных меток
      m.append(el("div", { class: "mdots" }, [0, 1, 2, 3, 4, 5, 6].map((v) => el("button", { class: "ldot" + (v === 0 ? " none" : "") + (v === it.current ? " cur" : ""), style: v ? `background:${LABEL_COLORS[v - 1]}` : "", onclick: () => { hideMenu(); it.pick(v); } }))));
      continue;
    }
    m.append(el("div", { class: it.disabled ? "dis" : "", onclick: () => { if (it.disabled) return; hideMenu(); it.fn(); } }, el("span", {}, it.label), it.kbd ? el("span", { class: "kbd" }, it.kbd) : null));
  }
  m.style.display = "block";
  const w = m.offsetWidth, h = m.offsetHeight;
  m.style.left = Math.max(4, Math.min(x, innerWidth - w - 4)) + "px"; m.style.top = Math.max(4, Math.min(y, innerHeight - h - 4)) + "px";
}
const hideMenu = () => { $("#ctx").style.display = "none"; };
document.addEventListener("mousedown", (e) => { if (!e.target.closest("#ctx")) hideMenu(); });

// ───────────────────────── Отрисовка ─────────────────────────
function appMenu(e) {
  const r = e.currentTarget.getBoundingClientRect();
  showMenu(r.left, r.bottom + 4, [
    { label: t("openFolder"), kbd: "Ctrl+O", fn: () => pickFolder(false) }, { label: t("openFiles"), fn: pickFiles },
    { label: t("addFavorite"), kbd: "Ctrl+Shift+O", fn: () => pickFolder(true) }, { sep: true },
    { label: t("menuSave"), kbd: "Ctrl+S", fn: saveAll }, { label: t("undo"), kbd: "Ctrl+Z", fn: doUndo }, { label: t("redo"), kbd: "Ctrl+Shift+Z", fn: doRedo }, { sep: true },
    { label: t("importSettings"), fn: importSettings }, { label: t("exportSettings"), fn: exportSettings }, { sep: true },
    { label: t("toolbarEditorTitle") + "…", fn: () => openToolbarEditor() }, { label: t("menuSettings"), kbd: "Ctrl+,", fn: () => openSettings() }, { label: t("aboutApp"), fn: about }]);
}
function setView(all) { CFG.viewAll = all; if (!all && !S.selFolder && S.order.length) S.selFolder = S.order[0]; saveCfg(); fullRender(); }
function viewMenu(e) {
  const r = e.currentTarget.getBoundingClientRect();
  showMenu(r.left, r.bottom + 4, [{ label: (CFG.viewAll ? "✓  " : "     ") + t("viewAll"), fn: () => setView(true) }, { label: (CFG.viewAll ? "     " : "✓  ") + t("viewNested"), fn: () => setView(false) }]);
}
// ───────── Панели (как в macOS): набор и порядок кнопок настраиваются, см. toolbar.js ─────────
const TB_KINDS = {
  openFolder: { icon: "folder", title: "tbOpen", tip: "tipOpen", run: () => pickFolder(false) },
  findReplace: { icon: "findReplace", title: "tbFindReplace", tip: "tipFindReplace", run: () => findReplaceDlg() },
  append: { icon: "append", title: "tbAppend", tip: "tipAppend", run: () => appendDlg(), cls: "app" },
  importCSV: { icon: "docDown", title: "importCSV", tip: "importCSVTip", run: () => importCSV() },
  exportCSV: { icon: "docUp", title: "exportCSV", tip: "exportCSVTip", run: () => exportCSV() },
  clearMeta: { icon: "eraser", title: "tbClear", tip: "clearSelected", run: () => clearSelectedAsk(), cls: "clr" },
  rewrite: { icon: "rewrite", title: "tbRewrite", tip: "tipRewrite", run: () => rewriteSelected(), cls: "rw" },
  undo: { icon: "undo", title: "undo", tip: "tipUndo", run: () => doUndo(), cls: "undo" },
  redo: { icon: "redo", title: "redo", tip: "tipRedo", run: () => doRedo(), cls: "redo" },
  save: { icon: "save", title: "save", tip: "tipSave", run: () => saveAll(), cls: "save" },
  view: { icon: "eye", title: "tbView", tip: "tipView", run: (e) => viewMenu(e) },
  search: { icon: "findReplace", title: "tbSearch", tip: "searchPlaceholder" },
  separator: { title: "tbSeparator", spacer: true }, space: { title: "tbSpace", spacer: true }, flexibleSpace: { title: "tbFlexible", spacer: true },
};
const uid = () => "e" + Math.random().toString(36).slice(2, 9);
const DEF_TOOLBAR = [["openFolder", 1], ["findReplace", 1], ["append", 1], ["separator"], ["view", 1], ["flexibleSpace"], ["rewrite", 1], ["clearMeta", 1], ["separator"], ["importCSV", 1], ["exportCSV", 1], ["separator"], ["undo", 1], ["redo", 1], ["save", 1]];
const DEF_QUICK = [["search"]];
const mkLayout = (a) => a.map(([kind, label]) => ({ id: uid(), kind, label: !!label }));
function getLayout(bar) { if (!Array.isArray(CFG[bar + "Layout"])) CFG[bar + "Layout"] = mkLayout(bar === "toolbar" ? DEF_TOOLBAR : DEF_QUICK); return CFG[bar + "Layout"]; }
function sanitizeLayout(a) {
  if (!Array.isArray(a)) return null;
  const seen = new Set(), out = [];
  for (const x of a) {
    if (!x || !TB_KINDS[x.kind]) continue;
    if (!TB_KINDS[x.kind].spacer) { if (seen.has(x.kind)) continue; seen.add(x.kind); }
    out.push({ id: typeof x.id === "string" && x.id ? x.id : uid(), kind: x.kind, label: !!x.label });
  }
  return out;
}
function barItem(entry) {
  const k = TB_KINDS[entry.kind]; if (!k) return null;
  const common = { "data-eid": entry.id };
  if (entry.kind === "separator") return el("span", { class: "sep", ...common });
  if (entry.kind === "space") return el("span", { class: "tspace", ...common });
  if (entry.kind === "flexibleSpace") return el("span", { class: "grow", ...common });
  if (entry.kind === "search") return el("input", { class: "search", ...common, placeholder: t("searchPlaceholder"), value: S.search, oninput: (e) => { S.search = e.target.value; renderList(); updateBars(); } });
  return el("button", { class: "tbx " + (k.cls || "") + (entry.label ? "" : " nolabel"), ...common, title: t(k.tip), onclick: (e) => { if (!S.tbEdit) k.run(e); } },
    el("span", { class: "gl", html: icon(k.icon) }), entry.label ? el("span", { class: "lbl" }, t(k.title)) : null);
}
function applyLabelPos() { for (const id of ["topbar", "quickbar"]) { const b = $("#" + id); if (b) b.className = (b.className || "").replace(/\blp-\w+\b/g, "").trim() + " lp-" + (CFG.labelPosition || "bottom"); } }
function renderTop() {
  const bar = $("#topbar"); bar.replaceChildren();
  bar.append(el("button", { class: "tb menu", title: t("menu"), html: icon("menu"), onclick: appMenu }), el("span", { class: "sep" }));
  for (const e of getLayout("toolbar")) { const n = barItem(e); if (n) bar.append(n); }
  applyLabelPos(); updateBars();
}
function renderSidebar() {
  const sb = $("#sidebar"); sb.replaceChildren();
  const countOf = (k) => { const a = S.byFolder.get(k); return a ? String(a.length) : ""; };
  const card = (into, path, { depth = 0, label, loose = false, fav = false, closer = null } = {}) => {
    const k = key(path), kids = loose ? [] : S.subs.get(k) || [], isOpen = S.expanded.has(k), selKey = loose ? key(LOOSE + path) : k;
    into.append(el("div", { class: "sb-card" + (depth ? " sub" : "") + (S.selFolder === selKey ? " sel" : ""), style: depth ? `margin-left:${depth * 14}px` : "", title: path,
      onclick: () => (loose ? ((S.selFolder = selKey), fullRender()) : selectFolder(path)),
      oncontextmenu: (e) => { e.preventDefault(); folderMenu(e, path, loose); } },
      el("span", { class: "ar", html: kids.length ? icon(isOpen ? "chevD" : "chevR") : "", onclick: (e) => { if (!kids.length) return; e.stopPropagation(); isOpen ? S.expanded.delete(k) : S.expanded.add(k); renderSidebar(); } }),
      el("span", { class: "ico", html: icon(fav ? "star" : "folderPlain") }),
      el("span", { class: "nm" }, label || baseName(path)),
      el("span", { class: "cnt2" }, countOf(selKey)),
      closer ? el("button", { class: "xb", title: closer.tip, onclick: (e) => { e.stopPropagation(); closer.fn(); } }, "×") : null));
    if (isOpen) for (const c of kids) card(into, c, { depth: depth + 1 });
  };
  const hb = (ic, tip, fn, on) => el("button", { title: tip, class: on ? "on" : "", html: icon(ic), onclick: fn });
  const head = (title, ...btns) => el("div", { class: "sb-head" }, el("span", {}, title), el("span", { class: "sp" }), ...btns);

  const fav = el("div", { id: "favblock", class: CFG.favoritesPinned ? "pinned" : "" },
    head(t("favorites"), hb("pin", t("tipPin"), () => { CFG.favoritesPinned = !CFG.favoritesPinned; saveCfg(); renderSidebar(); }, CFG.favoritesPinned), hb("plus", t("addFavorite"), () => pickFolder(true))));
  if (!S.favs.length) fav.append(el("div", { class: "sb-empty" }, "—"));
  for (const f of S.favs) card(fav, f, { fav: true, closer: { tip: t("removeFromFavorites"), fn: () => { S.favs = S.favs.filter((x) => key(x) !== key(f)); saveSession(); renderSidebar(); } } });
  sb.append(fav, el("div", { class: "sb-rule" }), head(t("opened"), hb("plus", t("tipOpen"), () => pickFolder(false))));
  const box = el("div", {}); sb.append(box);
  if (!S.folders.length) box.append(el("div", { class: "sb-empty" }, t("placeholderTitle")));
  for (const f of S.folders) card(box, f.loose ? f.real : f.path, { label: f.loose ? f.name : null, loose: f.loose, closer: { tip: t("removeFromList"), fn: () => closeFolder(f) } });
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
  const all = el("input", { type: "checkbox", id: "selall", title: t("selectAll"), onchange: (e) => { S.selected = e.target.checked ? new Set(visibleItems().map((i) => i.id)) : new Set(); paintSelection(); updateBars(); } });
  q.append(el("label", { class: "selall", title: t("selectAll") }, all));
  for (const e of getLayout("quick")) { const n = barItem(e); if (n) q.append(n); }
  q.append(el("span", { class: "info" }), el("span", { class: "flash" }, S.flashText));
  applyLabelPos();
}
function updateBars() {
  const vis = visibleItems(), mod = S.items.filter(isModified).length, sel = S.selected.size;
  const info = $("#quickbar .info");
  if (info) info.replaceChildren(t("itemsCount", vis.length), "  ·  ", t("modifiedCount", mod), sel ? "  ·  " + t("selectedCount", sel) : "");
  const sa = $("#selall");
  if (sa) { sa.checked = vis.length > 0 && vis.every((i) => S.selected.has(i.id)); sa.indeterminate = !sa.checked && vis.some((i) => S.selected.has(i.id)); }
  const sv = $(".tbx.save"); if (sv) sv.classList.toggle("dirty", mod > 0);
  const off = (q, v) => { const b = $(q); if (b) b.disabled = v; };
  if (typeof refreshEditorBadge === "function") refreshEditorBadge();
  off(".tbx.undo", !S.undo.length); off(".tbx.redo", !S.redo.length); off(".tbx.clr", !sel); off(".tbx.rw", !sel); off(".tbx.app", !sel);
}

function cardEl(it) {
  const c = el("div", { class: "card", "data-id": it.id });
  const thumb = el("div", { class: "thumb" });
  const src = convertFileSrc(it.path);
  if (it.kind === "video") {
    const v = el("video", { preload: "metadata", src: (it.proxy ? convertFileSrc(it.proxy) : src) + "#t=0.1" }); v.muted = true;
    v.addEventListener("error", () => { if (!it.proxy) showUnsupported(thumb, t("videoUnsupportedShort"), t("videoUnsupported")); stopPlayer(it); });
    thumb.append(v, el("span", { class: "play" }, "▶"));
  }
  else thumb.append(el("img", { src, loading: "lazy", decoding: "async", draggable: "false" }));
  c.append(
    el("div", { class: "chead" },
      el("input", { type: "checkbox", class: "csel", title: t("tipSelectCard"), onclick: (e) => e.stopPropagation(), onchange: (e) => { e.target.checked ? S.selected.add(it.id) : S.selected.delete(it.id); paintSelection(); updateBars(); } }),
      el("button", { class: "lblb", title: t("tipLabel"), onclick: (e) => { e.stopPropagation(); labelPopover(e.currentTarget, it); } }), el("span", { class: "kind", html: icon(it.kind === "video" ? "film" : "photo") }), el("span", { class: "fname" }, it.name), el("span", { class: "ttl" }), el("span", { class: "mod", title: "●" }, "●"), el("span", { class: "err" }),
      el("button", { class: "rwb", title: t("tipRewriteOne"), html: icon("rewrite"), onclick: (e) => { e.stopPropagation(); rewriteItems([it]); } })),
    el("div", { class: "cbody" }, thumb, buildFields(it)));
  it.el = c; patchCard(it, true); paintLabel(it); return c;
}
// Три поля (заголовок, описание, ключевые слова) — одна и та же разметка в карточке и в редакторе
function buildFields(it) {
  const sp = String(!!CFG.spellCheck);
  const mini = (ic, tip, cls) => el("button", { class: "mini " + cls, title: tip, html: icon(ic) });
  const fh = (name, cls, extra) => el("div", { class: "fh" }, el("b", {}, t(name)), extra || null, el("span", { class: "cnt " + cls, title: t("tipCounter") }), el("span", { class: "pair" }, mini("copy", t("copyField"), "cp"), mini("x", t("clearField"), "cl")));
  return el("div", { class: "fields" },
    fh("title", "ct"), el("input", { class: "fld f-title", spellcheck: sp }),
    fh("description", "cd"), el("textarea", { class: "fld f-desc", rows: "2", spellcheck: sp }),
    fh("keywords", "ck", el("button", { class: "presetb", title: t("tipPresets"), html: icon("tag"), onclick: (e) => { e.stopPropagation(); presetsMenu(e, it); } })), el("div", { class: "kw" }, el("input", { class: "kwin", placeholder: t("addKeyword"), spellcheck: sp })));
}
function fit(ta) { ta.style.height = "auto"; ta.style.height = Math.max(58, ta.scrollHeight + 2) + "px"; }
function patchCard(it, force, setFields) {
  for (const c of [it.el, it.edEl]) if (c && (c.isConnected || force)) patchOne(it, c, setFields);
}
function patchOne(it, c, setFields) {
  const v = it.values, ti = $(".f-title", c), de = $(".f-desc", c);
  if (ti.value !== v.title && (setFields || document.activeElement !== ti)) ti.value = v.title;
  if (de.value !== v.description && (setFields || document.activeElement !== de)) de.value = v.description;
  fit(de);
  const cnt = (sel, n, lim) => { const e = $(sel, c); e.replaceChildren(el("b", {}, String(n)), " / " + lim); e.classList.toggle("over", n > lim); e.classList.toggle("ok", n <= lim); };
  cnt(".ct", chars(v.title), LIMIT_TITLE()); cnt(".cd", chars(v.description), LIMIT_DESC()); cnt(".ck", v.keywords.length, LIMIT_KW());
  c.classList.toggle("dirty", isModified(it)); c.classList.toggle("sel", S.selected.has(it.id)); const cs = $(".csel", c); if (cs) cs.checked = S.selected.has(it.id);
  const ttl = $(".ttl", c); if (ttl) ttl.textContent = v.title;
  const err = $(".err", c); if (err) { err.textContent = it.error || ""; err.title = it.error || ""; }
  renderChips(it, c);
}
function renderChips(it, c = it.el) {
  const area = $(".kw", c), input = $(".kwin", area);
  $$(".chip", area).forEach((x) => x.remove());
  const rep = CFG.highlightDups ? repeatedStems(it.values.keywords, CFG.limitDuplicates) : new Set();
  it.values.keywords.forEach((k, i) => {
    const w = el("span", { class: "w" });
    for (const tk of dtokens(k)) {
      const dup = rep.size && tk.word && isRepeated(tk.text, rep), miss = tk.word && typeof MFSpell !== "undefined" && MFSpell.bad(tk.text);
      if (dup || miss) w.append(el(dup ? "mark" : "span", { class: miss ? "miss" : "" }, tk.text)); else w.append(tk.text);
    }
    area.insertBefore(el("span", { class: "chip" + (CFG.highlightTop10 && i < 10 ? " top" : ""), "data-i": i },
      el("span", { class: "num" }, String(i + 1)), w, el("button", { class: "x", title: t("tipRemoveKeyword"), "data-i": i }, "×")), input);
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
S.crBase = loadCrBase();
const list = $("#list");
// Меню карточки собирается из настроек (вкладка «Контекстное меню»): порядок пунктов, разделители, плитки группы
const MENU_ITEMS = ["edit", "copyAll", "pasteAll", "group", "labels", "meta", "finder", "remove"], MENU_TILES = ["title", "description", "keywords", "name"];
const menuList = (str) => String(str || "").split(",").filter(Boolean);
function sanitizeMenuList(str, known) { const seen = new Set(); return menuList(str).filter((id) => { if (id === "sep" && known === MENU_ITEMS) return true; if (!known.includes(id) || seen.has(id)) return false; seen.add(id); return true; }).join(","); }
function cardMenuItems(it, mine) {
  const cp = (txt) => () => { copyText(txt); flash(t("copied")); };
  const tile = { title: ["textT", it.values.title], description: ["alignleft", it.values.description], keywords: ["tag", it.values.keywords.join(", ")], name: ["doc", it.name] };
  const make = {
    edit: () => ({ label: t("ctxEdit"), fn: () => openEditor(it) }),
    copyAll: () => ({ label: t("ctxCopy"), fn: () => { S.buffer = snap(it); flash(t("copied")); } }),
    pasteAll: () => ({ label: t("ctxPaste"), disabled: !S.buffer, fn: pasteBuffer }),
    group: () => ({ caption: t("copyGroup"), tiles: menuList(CFG.cardMenuTiles).filter((id) => tile[id]).map((id) => ({ icon: tile[id][0], label: t(id === "name" ? "fileName" : id), fn: cp(tile[id][1]) })) }),
    labels: () => ({ dots: true, current: labelOf(it.path), pick: (v) => { setLabel(it.path, v); paintLabel(it); } }),
    meta: () => ({ label: t("showMetadata"), fn: () => showMetadataDlg(it) }),
    finder: () => ({ label: t("showInExplorer"), fn: () => invoke("reveal", { path: it.path }) }),
    remove: () => ({ label: t("removeFromListMenu"), fn: () => removeFromList(mine.length ? mine : [it]) }),
  };
  const out = [];
  for (const id of menuList(CFG.cardMenuItems)) {
    if (id === "sep") { if (out.length && !out[out.length - 1].sep) out.push({ sep: true }); continue; }
    if (!make[id]) continue; const m = make[id](); if (m.tiles && !m.tiles.length) continue; out.push(m);
  }
  while (out.length && out[out.length - 1].sep) out.pop();
  return out;
}
// ───────── Пресеты ключевых слов (как в macOS): сохранить текущие слова, добавить или заменить ими слова выбранных карточек ─────────
function sanitizePresets(a) {
  if (!Array.isArray(a)) return [];
  return a.filter((x) => x && typeof x.name === "string" && x.name.trim() && Array.isArray(x.keywords))
    .map((x) => ({ id: typeof x.id === "string" && x.id ? x.id : uuid4(), name: x.name.trim(), keywords: x.keywords.filter((k) => typeof k === "string" && k.trim()).map((k) => k.trim()) }));
}
const presetTargets = (it) => { const sel = selectedItems(); return sel.length > 1 && sel.some((x) => x.id === it.id) ? sel : [it]; };
function applyPreset(p, it, replace) {
  change(presetTargets(it), (x) => {
    const list = replace ? [] : [...x.values.keywords], seen = new Set(list.map((k) => k.toLowerCase()));
    for (const k of p.keywords) if (!seen.has(k.toLowerCase())) { seen.add(k.toLowerCase()); list.push(k); }
    x.values.keywords = list;
  });
}
function savePresetDlg(it) {
  const inp = el("input", { type: "text", class: "inp", style: "flex:1" });
  inp.addEventListener("keydown", (e) => { if (e.key === "Enter") { const b = $(".dlg .btn.primary"); if (b) b.click(); } });
  modal({ title: t("presetName"), body: [el("div", { class: "row" }, inp)], buttons: [{ label: t("cancel") }, { label: t("save"), primary: true, fn: () => {
    const name = inp.value.trim(); if (name) { CFG.keywordPresets.push({ id: uuid4(), name, keywords: [...it.values.keywords] }); saveCfg(); }
  } }] });
  setTimeout(() => inp.focus(), 30);
}
function presetsMenu(e, it) {
  const r = e.currentTarget.getBoundingClientRect(), x = r.left, y = r.bottom + 4;
  const items = (CFG.keywordPresets || []).map((p) => ({ label: p.name, fn: () => showMenu(x, y, [
    { label: t("presetAdd"), fn: () => applyPreset(p, it, false) }, { label: t("presetReplace"), fn: () => applyPreset(p, it, true) },
    { label: t("presetDelete"), fn: () => { CFG.keywordPresets = CFG.keywordPresets.filter((q) => q.id !== p.id); saveCfg(); } }]) }));
  if (items.length) items.push({ sep: true });
  items.push({ label: t("presetSave"), disabled: !it.values.keywords.length, fn: () => savePresetDlg(it) });
  showMenu(x, y, items);
}
function pasteBuffer() {
  const targets = selectedItems(); if (!S.buffer || !targets.length) return;
  const n = change(targets, (x) => { x.values = { title: S.buffer.title, description: S.buffer.description, keywords: [...S.buffer.keywords] }; });
  flash(t("pasted", n));
}

// Обработчики полей: общие для списка карточек и для редактора (повторно привязываются к его корню)
function bindCardEvents(list) {
  list.addEventListener("dblclick", (e) => {   // двойной клик по превью фото или шапке карточки открывает редактор
    const it = itemOf(e.target); if (!it || e.target.closest("input,textarea,.chip,.vbar,button")) return;
    if (e.target.closest(".chead") || (e.target.closest(".thumb") && it.kind !== "video")) openEditor(it);
  });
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
    const mine = selectedItems();
    const cp = (txt) => () => { copyText(txt); flash(t("copied")); };
    showMenu(e.clientX, e.clientY, cardMenuItems(it, mine));
  });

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
}
bindCardEvents(list);

// ───────────────────────── Окно «Все метаданные» ─────────────────────────
function copyText(str) {
  if (navigator.clipboard && navigator.clipboard.writeText) return navigator.clipboard.writeText(str).catch(() => {});
  const ta = el("textarea", { style: "position:fixed;opacity:0" }, str); document.body.append(ta); ta.select(); try { document.execCommand("copy"); } catch (_) {} ta.remove();
}
async function readAllMeta(path) {
  const r = await exif(["-a", "-G1", "-s", "-t", "-u", "-api", "LargeFileSupport=1", norm(path)]);
  const rows = [];
  for (const line of r.stdout.split(/\r?\n/)) {
    const a = line.indexOf("\t"); if (a < 0) continue; const b = line.indexOf("\t", a + 1); if (b < 0) continue;
    rows.push({ group: line.slice(0, a), name: line.slice(a + 1, b), value: line.slice(b + 1) });
  }
  return rows;
}
function metaHelp(anchor, r) {
  $$(".hpop").forEach((x) => x.remove());
  const pop = el("div", { class: "hpop" }, el("b", {}, r.name), el("p", {}, describeMetaField(r.name, r.group)), el("hr"), el("small", {}, t("mdGroupLabel") + " " + r.group + ": " + describeMetaGroup(r.group)));
  document.body.append(pop);
  const b = anchor.getBoundingClientRect();
  pop.style.left = Math.max(8, Math.min(b.right + 8, innerWidth - pop.offsetWidth - 8)) + "px";
  pop.style.top = Math.max(8, Math.min(b.top - 8, innerHeight - pop.offsetHeight - 8)) + "px";
  const away = (e) => { if (!pop.contains(e.target)) { pop.remove(); document.removeEventListener("mousedown", away, true); } };
  document.addEventListener("mousedown", away, true);
}
async function showMetadataDlg(it) {
  const holder = el("div", { class: "mdwrap" }, el("div", { class: "hint" }, t("mdLoading")));
  let rows = [];
  modal({ title: t("mdTitle", it.name), cls: "meta", body: [holder], buttons: [
    { label: t("mdCopyAll"), soft: true, keep: true, fn: () => { copyText(rows.map((r) => r.group + ":" + r.name + "\t" + r.value).join("\n")); flash(t("copied")); } },
    { label: t("close"), primary: true }] });
  try { rows = await readAllMeta(it.path); } catch (e) { holder.replaceChildren(el("div", { class: "hint" }, String(e))); return; }
  if (!rows.length) { holder.replaceChildren(el("div", { class: "hint" }, t("mdEmpty"))); return; }
  const list = el("div", { class: "mdlist" });
  rows.forEach((r, i) => list.append(el("div", { class: "mdrow" + (i % 2 ? " alt" : "") },
    el("button", { class: "hq", title: "?", onclick: (e) => metaHelp(e.currentTarget, r) }, "?"),
    el("span", { class: "mn" }, el("b", {}, r.name), el("small", {}, r.group)), el("span", { class: "mv" }, r.value))));
  holder.replaceChildren(el("div", { class: "mdrow mdhead" }, el("span", { class: "hq" }), el("span", { class: "mn" }, t("mdField")), el("span", { class: "mv" }, t("mdParam"))), list);
}

// ───────────────────────── Видеоплеер в карточке (как в macOS) ─────────────────────────
// Линейка с засечками по секундам, таймкод с кадрами, маркер позиции и линия под курсором.
// Клик и перетаскивание перематывают; после клика стрелки ← → двигают на кадр, с Shift — на секунду.
const clock = (t) => { t = Math.max(0, t || 0); return String(Math.floor(t / 60)).padStart(2, "0") + ":" + String(Math.floor(t % 60)).padStart(2, "0"); };
function timecode(t, fps) {
  t = Math.max(0, t || 0);
  const total = Math.floor(t), ff = Math.min(Math.max(1, Math.round(fps)) - 1, Math.floor((t - total) * fps)), p = (n) => String(n).padStart(2, "0");
  const h = Math.floor(total / 3600), m = Math.floor((total % 3600) / 60), sec = total % 60;
  return (h ? h + ":" : "") + p(m) + ":" + p(sec) + ":" + p(ff);
}
const majorStep = (pps) => [1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600].find((x) => x * pps >= 64) || 3600;
function drawRuler(cv, v, fps, hoverX) {
  const g = cv.getContext && cv.getContext("2d"); if (!g) return;
  const dpr = window.devicePixelRatio || 1, w = cv.clientWidth, h = cv.clientHeight; if (!w || !h) return;
  if (cv.width !== Math.round(w * dpr) || cv.height !== Math.round(h * dpr)) { cv.width = Math.round(w * dpr); cv.height = Math.round(h * dpr); }
  g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, w, h);
  const D = v.duration, base = 8, accent = getComputedStyle(document.documentElement).getPropertyValue("--accent").trim() || "#19B5C9";
  g.fillStyle = "rgba(255,255,255,.35)"; g.fillRect(0, base, w, 1);
  if (!(D > 0) || !isFinite(D)) return;
  const pps = w / D, major = majorStep(pps), minor = major / 2, showMinor = minor * pps >= 8;
  g.font = "10px 'Segoe UI',sans-serif"; g.textBaseline = "middle"; g.textAlign = "center";
  for (let t = 0; t <= D + 1e-4; t += minor) {
    const x = Math.min(t * pps, w - 1), isMajor = Math.abs(t / major - Math.round(t / major)) < 1e-6;
    if (isMajor || showMinor) { g.fillStyle = isMajor ? "rgba(255,255,255,.55)" : "rgba(255,255,255,.35)"; g.fillRect(x, base + 1, 1, isMajor ? 8 : 4); }
    if (isMajor) { const label = clock(t), lw = g.measureText(label).width, cx = Math.min(Math.max(x, lw / 2), w - lw / 2); g.fillStyle = "rgba(255,255,255,.65)"; g.fillText(label, cx, base + 19); }
  }
  if (hoverX != null) {
    const x = Math.min(Math.max(hoverX, 0), w); g.fillStyle = "rgba(255,255,255,.5)"; g.fillRect(x - 0.5, 0, 1, h);
    const tc = timecode((x / w) * D, fps); g.font = "500 10px 'Segoe UI',sans-serif";
    const pw = g.measureText(tc).width + 12, cx = Math.min(Math.max(x, pw / 2), w - pw / 2);
    g.fillStyle = "rgba(0,0,0,.72)"; g.beginPath(); (g.roundRect ? g.roundRect(cx - pw / 2, base + 11, pw, 16, 5) : g.rect(cx - pw / 2, base + 11, pw, 16)); g.fill();
    g.fillStyle = "#fff"; g.fillText(tc, cx, base + 19);
  }
  const px = Math.min(Math.max((v.currentTime / D) * w, 1), w - 1);
  g.fillStyle = accent; g.fillRect(px - 1, 0, 2, h); g.beginPath(); g.moveTo(px - 5, 0); g.lineTo(px + 5, 0); g.lineTo(px, 7); g.closePath(); g.fill();
}
async function frameRateOf(it) {
  if (it.fps) return it.fps;
  try { const r = await exif(["-j", "-n", "-VideoFrameRate", norm(it.path)]), v = parseFloat(JSON.parse(r.stdout)[0].VideoFrameRate); it.fps = v >= 1 && v <= 240 ? v : 25; }
  catch (_) { it.fps = 25; }
  return it.fps;
}
// Видео, которое встроенный плеер не умеет (HEVC, ProRes…): по клику программа через ffmpeg (если он есть) делает лёгкую копию для просмотра
function showUnsupported(host, text, title, big) {
  host.classList.remove("converting"); host.classList.add("unsupported");
  let n = $(".unsup", host); if (!n) { n = el("div", { class: "unsup" + (big ? " big" : "") }); host.append(n); }
  n.textContent = text; n.title = title || "";
}
async function prepareProxy(it, host, v, big) {
  if (it.proxy) return true;
  if (it.converting) return false;
  it.converting = true; host.classList.add("converting"); host.classList.remove("unsupported");
  showUnsupported(host, t("videoConverting"), "", big); host.classList.remove("unsupported"); host.classList.add("converting");
  try {
    it.proxy = await invoke("transcode_preview", { path: it.path });
    const u = $(".unsup", host); if (u) u.remove(); host.classList.remove("converting", "unsupported");
    if (v) { v.src = convertFileSrc(it.proxy); v.load(); }
    return true;
  } catch (e) {
    showUnsupported(host, String(e).includes("no-ffmpeg") ? t("videoNeedFfmpeg") : t("videoUnsupported"), String(e), big);
    return false;
  } finally { it.converting = false; }
}
let activePlayer = null;
function stopPlayer(it) {
  if (!it || !it.player) return;
  const { bar, v, host } = it.player; try { v.pause(); } catch (_) {} bar.remove();
  if (host) host.classList.remove("playing");
  it.player = null; if (activePlayer === it) activePlayer = null;
}
async function startPlayer(it, host) {
  const thumb = host || $(".thumb", it.el), v = thumb && $("video", thumb);
  if (!v || it.player) return;
  if (activePlayer && activePlayer !== it) stopPlayer(activePlayer);
  activePlayer = it; thumb.classList.add("playing"); v.muted = false;
  const fps = await frameRateOf(it);
  const play = el("button", { class: "vplay", title: "Space", html: icon("play") }), tcEl = el("span", { class: "vtc" }), cv = el("canvas", { class: "vruler", tabindex: "0" });
  const bar = el("div", { class: "vbar" }, el("div", { class: "vrow" }, play, tcEl), cv);
  thumb.append(bar); it.player = { bar, v, host: thumb };
  let hover = null, dragging = false, idle = null;
  const redraw = () => {
    drawRuler(cv, v, fps, hover);
    tcEl.textContent = timecode(v.currentTime, fps) + " / " + timecode(v.duration || 0, fps);
    play.innerHTML = icon(v.paused ? "play" : "pause");
  };
  const loop = () => { redraw(); if (!v.paused && it.player) requestAnimationFrame(loop); };
  const wake = () => { bar.classList.remove("hide"); clearTimeout(idle); idle = setTimeout(() => { if (!v.paused && !dragging) bar.classList.add("hide"); }, 3000); };
  const toggle = () => { if (v.paused) { const pr = v.play(); if (pr && pr.catch) pr.catch(() => {}); } else v.pause(); };
  const seekX = (x) => { if (v.duration > 0) v.currentTime = Math.min(v.duration, Math.max(0, (x / cv.clientWidth) * v.duration)); redraw(); };
  cv.addEventListener("pointerdown", (e) => { capture(cv, e); dragging = true; cv.focus(); seekX(e.offsetX); });
  cv.addEventListener("pointermove", (e) => { hover = e.offsetX; if (dragging) seekX(e.offsetX); else redraw(); wake(); });
  cv.addEventListener("pointerup", () => { dragging = false; });
  cv.addEventListener("pointerleave", () => { if (!dragging) { hover = null; redraw(); } });
  cv.addEventListener("keydown", (e) => {
    if (e.key === "ArrowRight" || e.key === "ArrowLeft") {
      e.preventDefault(); v.pause(); const d = (e.shiftKey ? 1 : 1 / fps) * (e.key === "ArrowRight" ? 1 : -1);
      v.currentTime = Math.min(v.duration || 0, Math.max(0, v.currentTime + d)); redraw();
    } else if (e.key === " ") { e.preventDefault(); toggle(); }
  });
  play.addEventListener("click", (e) => { e.stopPropagation(); toggle(); });
  for (const ev of ["seeked", "pause", "loadedmetadata", "durationchange", "ended"]) v.addEventListener(ev, redraw);
  v.addEventListener("play", () => { wake(); loop(); });
  thumb.addEventListener("mousemove", wake);
  redraw(); toggle();
}
list.addEventListener("click", (e) => {
  const th = e.target.closest && e.target.closest(".thumb"), it = th && itemOf(th);
  if (!it || it.kind !== "video" || e.target.closest(".vbar")) return;
  if (th.classList.contains("unsupported") && !it.proxy) { prepareProxy(it, th, $("video", th), false).then((ok) => { if (ok) startPlayer(it); }); return; }
  if (!it.player) startPlayer(it); else { const v = it.player.v; if (v.paused) { const pr = v.play(); if (pr && pr.catch) pr.catch(() => {}); } else v.pause(); }
});

// ───────────────────────── Цветные метки файлов (как в macOS) ─────────────────────────
const LABEL_COLORS = ["#FF3B30", "#FF9500", "#FFCC00", "#34C759", "#007AFF", "#AF52DE"];
const labelOf = (path) => { try { return (JSON.parse(localStorage.getItem("mf.labels") || "{}"))[path] || 0; } catch (_) { return 0; } };
function setLabel(path, v) {
  let d = {}; try { d = JSON.parse(localStorage.getItem("mf.labels") || "{}"); } catch (_) {}
  if (v) d[path] = v; else delete d[path]; localStorage.setItem("mf.labels", JSON.stringify(d));
}
function paintLabel(it) {
  const b = it.el && $(".lblb", it.el); if (!b) return; const v = labelOf(it.path);
  b.style.background = v ? LABEL_COLORS[v - 1] : "transparent"; b.style.borderColor = v ? LABEL_COLORS[v - 1] : "var(--secondary)";
}
function labelPopover(anchor, it) {
  $$(".lpop").forEach((x) => x.remove());
  const pop = el("div", { class: "lpop" });
  for (let v = 0; v <= 6; v++) pop.append(el("button", { class: "ldot" + (v === 0 ? " none" : ""), style: v ? `background:${LABEL_COLORS[v - 1]}` : "", title: v ? "" : "—", onclick: () => { setLabel(it.path, v); paintLabel(it); pop.remove(); } }));
  document.body.append(pop);
  const r = anchor.getBoundingClientRect(); pop.style.left = Math.max(8, Math.min(r.left - 10, innerWidth - pop.offsetWidth - 8)) + "px"; pop.style.top = r.bottom + 6 + "px";
  const away = (e) => { if (!pop.contains(e.target)) { pop.remove(); document.removeEventListener("mousedown", away, true); } };
  document.addEventListener("mousedown", away, true);
}
// «Убрать из списка» (файл остаётся на диске)
function removeFromList(items) {
  const go = () => {
    const ids = new Set(items.map((i) => i.id));
    for (const i of items) stopPlayer(i);
    S.items = S.items.filter((i) => !ids.has(i.id));
    for (const [k, arr] of S.byFolder) S.byFolder.set(k, arr.filter((i) => !ids.has(i.id)));
    for (const id of ids) S.selected.delete(id);
    fullRender();
  };
  const dirty = items.filter(isModified).length;
  if (!dirty) return go();
  modal({ title: t("removeFromListMenu"), body: [el("div", { class: "hint" }, t("removeConfirm", dirty))], buttons: [{ label: t("cancel") }, { label: t("removeAction"), primary: true, danger: true, fn: go }] });
}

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
  await importCSVFile(p);
}
async function importCSVFile(p) {
  if (!S.items.length) return alertBox(t("csvReadError"), t("csvNoItems"));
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
const CSV_DEF_W = [300, 220, 300, 380];
function csvTable(rows) {
  const n = rows[0].length;
  let saved = {}; try { saved = JSON.parse(localStorage.getItem("mf.csvWidths") || "{}"); } catch (_) {}
  const widths = Array.from({ length: n }, (_, i) => clampN(+saved[i] || CSV_DEF_W[i] || 240, 60, 600));
  const wrap = el("div", { class: "csvwrap" }), tbl = el("div", { class: "csvtbl" });
  const apply = () => tbl.style.setProperty("--cols", widths.map((w) => w + "px").join(" "));
  const head = el("div", { class: "csvrow csvhead" });
  rows[0].forEach((h, i) => {
    const rz = el("span", { class: "rz", title: "↔" });
    rz.addEventListener("pointerdown", (e) => {
      e.preventDefault(); capture(rz, e);
      const x0 = e.clientX, w0 = widths[i];
      const move = (ev) => { widths[i] = clampN(w0 + ev.clientX - x0, 60, 600); apply(); };
      const up = () => { rz.removeEventListener("pointermove", move); rz.removeEventListener("pointerup", up); localStorage.setItem("mf.csvWidths", JSON.stringify(Object.assign({}, widths))); };
      rz.addEventListener("pointermove", move); rz.addEventListener("pointerup", up);
    });
    head.append(el("span", { class: "csvc" }, h, rz));
  });
  tbl.append(head);
  rows.slice(1, 201).forEach((r, k) => tbl.append(el("div", { class: "csvrow" + (k % 2 ? " alt" : "") }, r.map((x) => el("span", { class: "csvc", title: x }, x)))));
  apply(); wrap.append(tbl); return wrap;
}
function exportCSV() {
  const items = selectedItems().length ? selectedItems() : visibleItems(); if (!items.length) return;
  const rows = [["Filename", "Title", "Description", "Keywords"], ...items.map((it) => [it.name, it.values.title, it.values.description, it.values.keywords.join(", ")])];
  modal({ title: `${t("csvPreview")} (${items.length})`, cls: "csv", body: [csvTable(rows)], buttons: [{ label: t("cancel") }, { label: t("export"), primary: true, fn: async () => {
    const first = selectedItems()[0];
    const path = await dialogApi.save({ defaultPath: (first ? first.name.replace(/\.[^.]+$/, "") : "metadata") + ".csv", filters: [{ name: "CSV", extensions: ["csv"] }] });
    if (!path) return;
    try { await invoke("write_text", { path, content: CSVX.encode(rows, ";") }); flash(t("csvExported", items.length)); } catch (e) { alertBox(t("erroring"), String(e)); } } }] });
}

// ───────────────────────── Настройки ─────────────────────────
// ───────────────────────── Найти и заменить / Добавить в конец ─────────────────────────
function formRow(labelKey, node) { return el("div", { class: "row" }, el("label", {}, t(labelKey)), node); }
function checkbox(label, on) { const i = el("input", { type: "checkbox", checked: !!on }); return { i, node: el("label", { class: "chk" }, i, label) }; }
function findReplaceDlg() {
  const targets = selectedItems().length ? selectedItems() : visibleItems();
  if (!targets.length) return;
  const f = el("input", { type: "text", class: "inp", style: "flex:1" }), r = el("input", { type: "text", class: "inp", style: "flex:1" });
  const ct = checkbox(t("title"), true), cd = checkbox(t("description"), true), ck = checkbox(t("keywords"), true), cc = checkbox(t("matchCase"), false), cw = checkbox(t("wholeWords"), false);
  modal({ title: t("findReplace"), body: [formRow("findLabel", f), formRow("replaceLabel", r), el("div", { class: "checks" }, ct.node, cd.node, ck.node), el("div", { class: "checks" }, cc.node, cw.node), el("div", { class: "hint" }, t("replaceTarget", targets.length))],
    buttons: [{ label: t("cancel") }, { label: t("replaceAction"), primary: true, fn: () => {
      const find = f.value; if (!find) return;
      let pat = find.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
      if (cw.i.checked) pat = "(?<![\\p{L}\\p{N}_])" + pat + "(?![\\p{L}\\p{N}_])";
      const re = new RegExp(pat, "gu" + (cc.i.checked ? "" : "i")), rep = r.value;
      let occ = 0, files = 0;
      const apply = (str) => { let n = 0; const out = str.replace(re, () => { n++; return rep; }); return [out, n]; };
      change(targets, (it) => {
        let hit = 0;
        if (ct.i.checked) { const [o, n] = apply(it.values.title); if (n) { it.values.title = o; hit += n; } }
        if (cd.i.checked) { const [o, n] = apply(it.values.description); if (n) { it.values.description = o; hit += n; } }
        if (ck.i.checked) { let tot = 0; const list = it.values.keywords.map((k) => { const [o, n] = apply(k); tot += n; return o; }); if (tot) { it.values.keywords = cleanKeywords(list); hit += tot; } }
        if (hit) { occ += hit; files++; }
      });
      flash(t("replaceResult", occ, files)); } }] });
}
function appendDlg() {
  const targets = selectedItems(); if (!targets.length) return;
  const mk = (st) => el("input", { type: "text", class: "inp", style: st || "flex:1" });
  const ti = mk(), de = mk(), kw = mk(), pos = el("input", { type: "number", class: "inp", min: "1", style: "width:90px" });
  modal({ title: t("appendToEnd"), body: [el("div", { class: "hint" }, t("appendHint")), el("div", { class: "hint" }, t("appendSelected", targets.length)), formRow("title", ti), formRow("description", de), formRow("keywords", kw), formRow("appendPosition", pos)],
    buttons: [{ label: t("cancel") }, { label: t("apply"), primary: true, fn: () => {
      const words = cleanKeywords(kw.value.split(/[,;\n]+/)), p = parseInt(pos.value, 10) > 0 ? parseInt(pos.value, 10) : null;
      change(targets, (it) => {
        if (ti.value) it.values.title += ti.value;
        if (de.value) it.values.description += de.value;
        if (words.length) {
          const have = new Set(it.values.keywords.map((k) => k.toLowerCase())), fresh = words.filter((w) => !have.has(w.toLowerCase()));
          if (fresh.length) { const a = [...it.values.keywords]; a.splice(p ? Math.min(p - 1, a.length) : a.length, 0, ...fresh); it.values.keywords = a; }
        }
      });
      flash(t("appendResult", targets.length)); } }] });
}

function refreshPrefs(kind) {
  applyPrefs();
  $$(".csw").forEach((b) => { b.style.background = kwColor(b.dataset.kind); });
  if (kind === "spell") { $$(".fld,.kwin").forEach((x) => { x.spellcheck = !!CFG.spellCheck; }); if (CFG.spellCheck && typeof MFSpell !== "undefined") MFSpell.load(); }
  if (kind === "kw" || kind === "all" || kind === "spell") S.items.forEach((i) => patchCard(i));
}
// Цвет: готовая палитра, цветовой круг (оттенок и насыщенность), ползунок яркости, шестнадцатеричный код
function hsv2hex(h, s, v) {
  const f = (n) => { const k = (n + h / 60) % 6; return v - v * s * Math.max(0, Math.min(k, 4 - k, 1)); };
  return "#" + [f(5), f(3), f(1)].map((x) => Math.round(x * 255).toString(16).padStart(2, "0")).join("").toUpperCase();
}
function hex2hsv(hex) {
  const r = parseInt(hex.slice(1, 3), 16) / 255, g = parseInt(hex.slice(3, 5), 16) / 255, b = parseInt(hex.slice(5, 7), 16) / 255;
  const mx = Math.max(r, g, b), mn = Math.min(r, g, b), d = mx - mn; let h = 0;
  if (d) h = mx === r ? ((g - b) / d) % 6 : mx === g ? (b - r) / d + 2 : (r - g) / d + 4;
  return { h: (h * 60 + 360) % 360, s: mx ? d / mx : 0, v: mx };
}
function colorPopover(anchor, kind) {
  $$(".cpop").forEach((x) => x.remove());
  let pending = kwColor(kind), hsv = hex2hsv(pending);
  const SIZE = 150, pop = el("div", { class: "cpop" }), prev = el("div", { class: "prev" }), hex = el("span", { class: "hexv" });
  const pal = el("div", { class: "pal" }), cv = el("canvas", { class: "wheel", width: SIZE, height: SIZE }), mark = el("i", { class: "wmark" });
  const wheel = el("div", { class: "wheelwrap" }, cv, mark);
  const br = el("input", { type: "range", min: "0.3", max: "1", step: "0.01", value: String(Math.max(0.3, hsv.v)), title: t("colorBrightness") });
  const draw = () => {   // диск: угол — оттенок, расстояние от центра — насыщенность
    const g = cv.getContext && cv.getContext("2d"); if (!g) return;
    const img = g.createImageData(SIZE, SIZE), R = SIZE / 2;
    for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
      const dx = x - R + 0.5, dy = y - R + 0.5, d = Math.hypot(dx, dy), i = (y * SIZE + x) * 4;
      if (d > R) { img.data[i + 3] = 0; continue; }
      const c = hsv2hex(((Math.atan2(dy, dx) * 180) / Math.PI + 360) % 360, d / R, 1);
      img.data[i] = parseInt(c.slice(1, 3), 16); img.data[i + 1] = parseInt(c.slice(3, 5), 16); img.data[i + 2] = parseInt(c.slice(5, 7), 16); img.data[i + 3] = 255;
    }
    g.putImageData(img, 0, 0);
  };
  const sync = () => {
    pending = hsv2hex(hsv.h, hsv.s, hsv.v); prev.style.background = pending; hex.textContent = pending;
    const R = SIZE / 2, a = (hsv.h * Math.PI) / 180; mark.style.left = R + Math.cos(a) * hsv.s * R + "px"; mark.style.top = R + Math.sin(a) * hsv.s * R + "px";
    br.value = String(Math.max(0.3, hsv.v)); $$("button", pal).forEach((b) => b.classList.toggle("on", b.dataset.c === pending));
  };
  const set = (c) => { hsv = hex2hsv(c.toUpperCase()); sync(); };
  KW_PRESETS.forEach((c) => pal.append(el("button", { "data-c": c, style: `background:${c}`, "aria-label": c, onclick: () => set(c) })));
  const pick = (e) => {
    const r = cv.getBoundingClientRect(), R = r.width / 2 || SIZE / 2, dx = e.clientX - r.left - R, dy = e.clientY - r.top - R;
    hsv.h = ((Math.atan2(dy, dx) * 180) / Math.PI + 360) % 360; hsv.s = Math.min(1, Math.hypot(dx, dy) / R); sync();
  };
  let down = false;
  wheel.addEventListener("pointerdown", (e) => { down = true; capture(wheel, e); pick(e); });
  wheel.addEventListener("pointermove", (e) => { if (down) pick(e); });
  wheel.addEventListener("pointerup", () => { down = false; });
  br.addEventListener("input", () => { hsv.v = +br.value; sync(); });
  const away = (e) => { if (!pop.contains(e.target) && e.target !== anchor) { pop.remove(); document.removeEventListener("mousedown", away, true); } };
  const done = (fn) => () => { pop.remove(); document.removeEventListener("mousedown", away, true); if (fn) fn(); };
  pop.append(pal, el("hr"), el("div", { class: "mid" }, wheel, el("div", { class: "side" }, prev, hex, br)),
    el("div", { class: "btns" },
      el("button", { class: "btn soft", onclick: done(() => { CFG["color" + kind] = ""; saveCfg(); refreshPrefs("kw"); }) }, t("colorReset")), el("span", { class: "sp" }),
      el("button", { class: "btn", onclick: done() }, t("cancel")),
      el("button", { class: "btn primary", onclick: done(() => { CFG["color" + kind] = pending; saveCfg(); refreshPrefs("kw"); }) }, t("colorApply"))));
  document.body.append(pop); draw(); sync();
  const r = anchor.getBoundingClientRect();
  pop.style.left = Math.max(8, Math.min(r.left - 20, innerWidth - pop.offsetWidth - 8)) + "px";
  pop.style.top = Math.max(8, Math.min(r.bottom + 8, innerHeight - pop.offsetHeight - 8)) + "px";
  document.addEventListener("mousedown", away, true);
}
function appearanceTab(rebuild) {
  const root = el("div", { class: "set" });
  const lang = el("span", { class: "seg" }, ["ru", "en"].map((l) => el("button", { class: CFG.language === l ? "on" : "", onclick: () => { CFG.language = l; saveCfg(); fullRender(); renderTop(); rebuild(0); } }, l === "ru" ? "Русский" : "English")));
  root.append(el("div", { class: "grp" }, el("div", { class: "line" }, el("span", {}, t("settingsLanguage")), el("span", { class: "sp" }), lang)));
  root.append(el("div", { class: "cap" }, t("settingsTheme")));
  root.append(el("div", { class: "grp" }, el("div", { class: "tswatches" }, THEMES.map((th) => el("div", { class: "ts" + (CFG.theme === th.id ? " on" : ""), onclick: (e) => {
      CFG.theme = th.id; saveCfg(); applyTheme(); $$(".ts").forEach((x) => x.classList.remove("on")); e.currentTarget.classList.add("on"); refreshPrefs("all"); } },
    el("div", { class: "tpv", style: `background:#${th.window}` }, el("i", { class: "s", style: `background:#${th.sidebar}` }),
      el("div", { class: "m" }, [0, 1].map(() => el("i", { style: `background:#${th.card}` }, el("b", { style: `background:#${th.accent}` }))))),
    CFG.language === "en" ? th.en : th.ru)))));
  const slider = (ic, label, key, min, max, step, fmt) => {
    const val = el("span", { class: "val" }, fmt(CFG[key]));
    return el("div", { class: "line" }, el("span", { class: "ic", html: icon(ic) }), el("span", {}, label), el("span", { class: "sp" }),
      el("input", { type: "range", min, max, step, value: CFG[key], oninput: (e) => { CFG[key] = +e.target.value; val.textContent = fmt(CFG[key]); saveCfg(); applyPrefs(); } }), val);
  };
  root.append(el("div", { class: "grp" },
    slider("image", t("settingsThumb"), "thumbSize", 100, 320, 20, (v) => Math.round(v) + " px"),
    slider("textsize", t("settingsKeywordSize"), "keywordScale", 0.8, 1.6, 0.1, (v) => Math.round(v * 100) + "%")));
  root.append(el("div", { class: "hint" }, t("settingsKeywordHint")));
  const tog = (label, key, kind, kindColor) => el("div", { class: "line" }, el("span", {}, label),
    kindColor ? el("button", { class: "csw", "data-kind": kindColor, title: t("colorTip"), style: `background:${kwColor(kindColor)}`, onclick: (e) => colorPopover(e.currentTarget, kindColor) }) : null,
    el("span", { class: "sp" }), el("label", { class: "tog" }, el("input", { type: "checkbox", checked: !!CFG[key], onchange: (e) => { CFG[key] = e.target.checked; saveCfg(); refreshPrefs(kind); } })));
  root.append(el("div", { class: "grp" },
    tog(t("kwNumbers"), "showKeywordNumbers", "kw"),
    tog(t("kwTop10"), "highlightTop10", "kw", "Top10"),
    tog(t("spellCheck"), "spellCheck", "spell", "Spell"),
    tog(t("kwDups"), "highlightDups", "kw", "Dup")));
  return root;
}
function copyrightTab() {
  const root = el("div", { class: "set" }), msg = el("div", { class: "cmsg" }), res = el("div", { class: "cres" });
  const input = el("input", { type: "text", class: "inp wide", placeholder: t("copyrightPlaceholder"), value: CFG.copyrightText });
  const show = () => {
    const txt = CFG.copyrightText.trim();
    res.className = "cres " + (txt ? "ok" : "wn");
    res.textContent = txt ? t("copyrightSet") + " " + txt : t("copyrightEmpty");
  };
  input.addEventListener("input", () => {
    if (/^\s/.test(input.value)) {                       // пробел первым символом не вводится: сразу удаляется
      input.value = input.value.replace(/^\s+/, ""); input.classList.add("bad"); msg.textContent = t("copyrightLeadingSpace");
      clearTimeout(input._t); input._t = setTimeout(() => { input.classList.remove("bad"); msg.textContent = ""; }, 3000);
    }
    CFG.copyrightText = input.value; saveCfg(); show(); copyrightChanged();
  });
  root.append(el("div", { class: "grp" },
    el("div", { class: "line" }, el("span", {}, t("settingsCopyrightToggle")), el("span", { class: "sp" }), el("label", { class: "tog" }, el("input", { type: "checkbox", checked: CFG.copyrightEnabled, onchange: (e) => { CFG.copyrightEnabled = e.target.checked; saveCfg(); copyrightChanged(); } }))),
    el("div", { class: "line col" }, input, msg, res)));
  show(); return root;
}
function limitsTab() {
  const root = el("div", { class: "set" });
  const row = (label, key, tip) => {
    const inp = el("input", { type: "number", class: "inp num", min: "1", max: "9999", value: CFG[key], oninput: (e) => { const n = parseInt(e.target.value, 10); if (n > 0) { CFG[key] = n; saveCfg(); S.items.forEach((i) => patchCard(i)); } } });
    return el("div", { class: "line", title: t(tip) }, el("span", {}, label), el("span", { class: "sp" }), inp);
  };
  root.append(el("div", { class: "grp" }, row(t("title"), "limitTitle", "tipLimitTitle"), row(t("description"), "limitDescription", "tipLimitDescription"),
    row(t("keywords"), "limitKeywords", "tipLimitKeywords"), row(t("duplicates"), "limitDuplicates", "tipLimitDuplicates")));
  root.append(el("div", { class: "hint" }, t("limitsHint")));
  root.append(el("div", { class: "rowend" }, el("button", { class: "btn", onclick: () => { Object.assign(CFG, { limitTitle: 100, limitDescription: 200, limitKeywords: 49, limitDuplicates: 4 }); saveCfg(); S.items.forEach((i) => patchCard(i)); $$(".ov").forEach((x) => x.remove()); openSettings(2); } }, t("resetLimits"))));
  return root;
}
function openSettings(tab = 0) {
  const rebuild = (n) => { $$(".ov").forEach((x) => x.remove()); openSettings(n); };
  modal({ title: t("settings"), cls: "settings", tab, buttons: [{ label: t("close"), primary: true }], tabs: [
    { label: t("tabAppearance"), icon: "paint", render: () => appearanceTab(rebuild) },
    { label: t("tabCopyright"), icon: "copyright", render: copyrightTab },
    { label: t("tabLimits"), icon: "num", render: limitsTab },
    { label: t("tabMenu"), icon: "listrect", render: () => menuTab() },
  ] });
}
// Файл настроек общий с версией для macOS (одинаковые имена ключей, версия 3): настройки можно переносить между системами.
// Привязанное к системе (пути избранного, размер окна, пресеты ключевых слов, цвет орфографии) переносится только там, где имеет смысл.
const SETTING_KEYS = ["language", "theme", "copyrightEnabled", "copyrightText", "limitTitle", "limitDescription", "limitKeywords", "limitDuplicates", "thumbSize", "keywordScale",
  "showKeywordNumbers", "spellCheck", "highlightTop10", "highlightDups", "colorTop10", "colorDup", "colorSpell", "keywordPresets", "favoritesPinned", "sidebarWidth", "editorHeight", "cardMenuItems", "cardMenuTiles", "labelPosition", "viewAll"];
const uuid4 = () => (window.crypto && crypto.randomUUID ? crypto.randomUUID() : "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, (c) => { const r = (Math.random() * 16) | 0; return (c === "x" ? r : (r & 3) | 8).toString(16); })).toUpperCase();
const isWinPath = (p) => typeof p === "string" && /^([A-Za-z]:[\\/]|\\\\)/.test(p);
function readLs(key) { try { return JSON.parse(localStorage.getItem(key) || "null"); } catch (_) { return null; } }
async function exportSettings() {
  const path = await dialogApi.save({ defaultPath: "MetaFlow-settings.json", filters: [{ name: "JSON", extensions: ["json"] }] }); if (!path) return;
  const out = { version: 3 }; for (const k of SETTING_KEYS) out[k] = CFG[k];
  const lay = (bar) => getLayout(bar).map((x) => ({ id: uuid4(), kind: x.kind, showLabel: !!x.label }));
  out.toolbarLayout = lay("toolbar"); out.quickLayout = lay("quick");
  out.sidebarHidden = !!CFG.sidebarCollapsed; out.favorites = [...S.favs];
  out.windowWidth = window.innerWidth; out.windowHeight = window.innerHeight;
  const nw = +localStorage.getItem("mf.metaNameW"); if (nw > 0) out.metaTableNameWidth = nw;
  const cw = readLs("mf.csvWidths"); if (cw && Object.keys(cw).length) out.csvColumnWidths = Object.keys(cw).sort().map((i) => i + ":" + Math.round(cw[i])).join(",");
  await invoke("write_text", { path, content: JSON.stringify(out, null, 2) });
  flash(t("settingsExported"));
}
async function importSettings() {
  const p = await dialogApi.open({ multiple: false, filters: [{ name: "JSON", extensions: ["json"] }] }); if (!p) return;
  try {
    const s = JSON.parse(await invoke("read_text_auto", { path: p }));
    for (const k of SETTING_KEYS) {
      if (s[k] == null || typeof s[k] !== typeof DEFAULTS[k]) continue;
      if (k === "theme" && !THEMES.some((x) => x.id === s[k])) continue;
      if ((k === "colorTop10" || k === "colorDup" || k === "colorSpell") && s[k] && !/^#[0-9A-Fa-f]{6}$/.test(s[k])) continue;
      if (k === "labelPosition" && !["left", "right", "bottom"].includes(s[k])) continue;
      if (k === "keywordPresets") { CFG[k] = sanitizePresets(s[k]); continue; }
      if (k === "cardMenuItems" || k === "cardMenuTiles") { CFG[k] = sanitizeMenuList(s[k], k === "cardMenuItems" ? MENU_ITEMS : MENU_TILES); continue; }
      if (k === "thumbSize") { CFG[k] = clampN(s[k], 100, 320); continue; }
      if (k === "keywordScale") { CFG[k] = clampN(s[k], 0.8, 1.6); continue; }
      if (k === "sidebarWidth") { CFG[k] = clampN(s[k], 180, 480); continue; }
      if (/^limit/.test(k)) { CFG[k] = Math.max(1, Math.round(s[k])); continue; }
      CFG[k] = k === "copyrightText" ? s[k].replace(/^\s+/, "") : s[k];
    }
    for (const bar of ["toolbar", "quick"]) {   // раскладки панелей: и «label» (этот файл), и «showLabel» (macOS)
      const a = s[bar + "Layout"]; if (!Array.isArray(a)) continue;
      CFG[bar + "Layout"] = sanitizeLayout(a.map((x) => (x ? { ...x, label: x.showLabel ?? x.label } : x)));
    }
    if (typeof s.sidebarHidden === "boolean") CFG.sidebarCollapsed = s.sidebarHidden;
    if (Array.isArray(s.favorites)) { const add = s.favorites.filter(isWinPath).filter((f) => !S.favs.some((x) => key(x) === key(f))); if (add.length) { S.favs = [...S.favs, ...add]; saveSession(); } }
    if (typeof s.metaTableNameWidth === "number") localStorage.setItem("mf.metaNameW", String(Math.round(clampN(s.metaTableNameWidth, 70, 520))));
    if (typeof s.csvColumnWidths === "string") {
      const o = {}; for (const part of s.csvColumnWidths.split(",")) { const [i, w] = part.split(":").map(Number); if (Number.isInteger(i) && i >= 0 && i < 20 && w > 0) o[i] = clampN(w, 60, 600); }
      localStorage.setItem("mf.csvWidths", JSON.stringify(o));
    }
    saveCfg(); applyTheme(); applySidebar(); renderTop(); renderQuickbar(); renderSidebar(); fullRender(); S.items.forEach((i) => patchCard(i)); flash(t("settingsImported"));
  } catch (e) { alertBox(t("erroring"), String(e)); }
}
async function about() {
  let v = "0.82", ev = "—";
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
  else if (k === "o") { e.preventDefault(); pickFolder(e.shiftKey); }
  else if (k === ",") { e.preventDefault(); openSettings(); }
  else if (k === "a" && !inField) { e.preventDefault(); S.selected = new Set(visibleItems().map((i) => i.id)); paintSelection(); updateBars(); }
});
document.addEventListener("contextmenu", (e) => { if (!e.target.closest("#list,#sidebar")) e.preventDefault(); });
const clampN = (x, a, b) => Math.min(b, Math.max(a, x));
const capture = (node, e) => { try { node.setPointerCapture(e.pointerId); } catch (_) {} };
function applySidebar() {
  document.documentElement.style.setProperty("--sw", clampN(CFG.sidebarWidth || 250, 180, 480) + "px");
  document.body.classList.toggle("collapsed", !!CFG.sidebarCollapsed);
  $("#handle").textContent = CFG.sidebarCollapsed ? "›" : "‹ ›";
}
{
  // Ручка у границы сайдбара: тянуть — менять ширину (180–480 px), двойной клик — свернуть, клик по свёрнутому — развернуть
  const hnd = $("#handle"); let drag = null;
  hnd.addEventListener("pointerdown", (e) => { capture(hnd, e); drag = { x: e.clientX, w: CFG.sidebarWidth || 250, moved: false, was: !!CFG.sidebarCollapsed }; });
  hnd.addEventListener("pointermove", (e) => {
    if (!drag || drag.was) return; const dx = e.clientX - drag.x;
    if (Math.abs(dx) > 2) drag.moved = true;
    if (drag.moved) { CFG.sidebarWidth = clampN(drag.w + dx, 180, 480); document.body.classList.add("sbdrag"); applySidebar(); }
  });
  hnd.addEventListener("pointerup", () => {
    if (!drag) return; const d = drag; drag = null; document.body.classList.remove("sbdrag");
    if (d.was && !d.moved) CFG.sidebarCollapsed = false;
    saveCfg(); applySidebar();
  });
  hnd.addEventListener("dblclick", () => { if (!CFG.sidebarCollapsed) { CFG.sidebarCollapsed = true; saveCfg(); applySidebar(); } });
}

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
