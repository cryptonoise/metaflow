<div align="center">

<img src="icon.png" width="140" alt="MetaFlow">

# MetaFlow

**Быстрый редактор метаданных для микростоков на macOS**<br>
Заголовок · Описание · Ключевые слова · Copyright — для фото и видео, в одном окне.

<p>
  <img src="https://img.shields.io/badge/version-1.3-19B5C9?style=for-the-badge" alt="version">
  <img src="https://img.shields.io/badge/macOS-14%2B-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS">
  <img src="https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift">
  <img src="https://img.shields.io/badge/SwiftUI-native-0A84FF?style=for-the-badge" alt="SwiftUI">
  <img src="https://img.shields.io/badge/ExifTool-13.68-8A9499?style=for-the-badge" alt="ExifTool">
</p>

<p>
  <a href="#-возможности">Возможности</a> ·
  <a href="#-сборка">Сборка</a> ·
  <a href="#-интерфейс">Интерфейс</a> ·
  <a href="#-поля-метаданных">Поля метаданных</a> ·
  <a href="#-csv">CSV</a> ·
  <a href="#-структура-проекта">Структура</a>
</p>

</div>

---

## ✨ Возможности

| | Что умеет |
|---|---|
| 📁 **Папки** | Избранные папки и временно открытые. Папки можно перетащить на окно или иконку в Dock |
| 🖼 **Фото и видео** | JPG, JPEG, MOV, MP4. Превью через QuickLook, размер настраивается ползунком |
| ✏️ **Три поля** | Заголовок, описание, ключевые слова с живыми счётчиками символов |
| 🏷 **Блоки ключевых слов** | Добавление по <kbd>Enter</kbd> или запятой, перетаскивание, удаление крестиком, первые 10 слов подсвечены коралловым |
| ©️ **Copyright** | Один раз вписал — пишется во все сохраняемые файлы |
| 📋 **Буфер метаданных** | Копировать метаданные одной карточки и вставить в другие |
| 📑 **CSV** | Импорт и экспорт метаданных, формат `Filename;Title;Description;Keywords` |
| 🧹 **Очистка** | Удаление заголовка, описания, ключевых слов и copyright у выбранных файлов |
| ↩️ **Отмена / повтор** | Для всех правок до сохранения |
| 🎨 **Темы и языки** | 6 цветовых тем, интерфейс на русском и английском |

### Лимиты и счётчики

| Поле | Лимит | Цвет счётчика |
|---|---|---|
| Заголовок | 100 символов | 🟢 до 100 · 🔴 больше |
| Описание | 200 символов | 🟢 до 200 · 🔴 больше |
| Ключевые слова | 49 штук | серый · 🟠 на 49 · 🔴 больше. Сверх лимита добавить нельзя |

---

## 🛠 Сборка

**Требования:** macOS 14 или новее, Xcode (или Command Line Tools) со Swift 5.9+.

```bash
git clone https://github.com/cryptonoise/metaflow.git
cd metaflow
./build.sh
```

Что делает `build.sh`:

1. 📥 скачивает ExifTool и кладёт его внутрь приложения (если ещё не скачан);
2. 🔨 собирает проект через Swift Package Manager (`swift build -c release`);
3. 📦 упаковывает `build/MetaFlow.app`;
4. 🖼 делает иконку приложения из `icon.png` (нужен квадратный PNG);
5. ✍️ подписывает приложение ad-hoc и запускает его.

> Если `swift` не найден: `sudo xcode-select -s /Applications/Xcode.app`
>
> Альтернатива: открыть `Package.swift` в Xcode и нажать **Run**. ExifTool подхватится из `Resources/exiftool`.

Готовое приложение лежит в `build/MetaFlow.app`, его можно перетащить в «Программы».

---

### Быстродействие

- Список ленивый: рисуются только видимые карточки.
- Превью грузятся при появлении карточки и отменяются, если её быстро прокрутили.
- Готовые превью хранятся в кэше (до ~256 МБ), системный кэш QuickLook работает поверх.
- Чем меньше превью (Настройки → Размер превью), тем быстрее прокрутка.

---

## 🧬 Поля метаданных

Запись и чтение выполняет встроенный [ExifTool](https://exiftool.org). При чтении берётся **первое непустое** значение по порядку из таблицы. При сохранении данные пишутся в **эталонный набор** полей, а остальные поля файла **не удаляются**.

### 📷 Фото (JPG / JPEG)

| Данные | Читаются (по приоритету) | Записываются |
|---|---|---|
| **Заголовок** | `XMP-dc:Title` → `XMP-photoshop:Headline` → `IPTC:Headline` → `IPTC:ObjectName` → `IFD0:XPTitle` | `XMP-dc:Title`, `XMP-photoshop:Headline`, `IPTC:Headline`, `IPTC:ObjectName` (≤ 64), `IFD0:XPTitle` |
| **Описание** | `XMP-dc:Description` → `IPTC:Caption-Abstract` → `IFD0:ImageDescription` → `IFD0:XPSubject` | те же четыре поля |
| **Ключевые слова** | `XMP-dc:Subject` → `IPTC:Keywords` → `IFD0:XPKeywords` → `XMP-lr:HierarchicalSubject` → `LastKeywordXMP` | `XMP-dc:Subject`, `IPTC:Keywords`, `IFD0:XPKeywords` |
| **Copyright** | не отображается в карточках | `IFD0:Copyright`, `XMP-dc:Rights`, `IPTC:CopyrightNotice`, `IFD0:Artist`, `XMP-dc:Creator`, `IPTC:By-line` (≤ 32) |

### 🎬 Видео (MOV / MP4)

| Данные | Читаются (по приоритету) | Записываются |
|---|---|---|
| **Заголовок** | `XMP-dc:Title` → `ItemList:Title` → `XMP-photoshop:Headline` → `UserData:Title` → `Keys:Title` | `ItemList:Title`, `XMP-dc:Title`, `XMP-photoshop:Headline` |
| **Описание** | `XMP-dc:Description` → `ItemList:Description` → `UserData:Description` → `Keys:Description` → `XMP-iptcCore:Description` | `ItemList:Description`, `XMP-dc:Description` |
| **Ключевые слова** | `XMP-dc:Subject` → `ItemList:Keyword` → `UserData:Keywords` → `Keys:Keywords` → `XMP-lr:HierarchicalSubject` | `ItemList:Keyword` (через запятую), `XMP-dc:Subject` |
| **Copyright и автор** | не отображаются в карточках | `ItemList:Copyright`, `XMP-dc:Rights`, `ItemList:Artist`, `XMP-dc:Creator` |

### ©️ Copyright

Если тумблер включён и текст не пустой, он записывается в поля Copyright и авторства (см. таблицы) каждого **сохраняемого** файла. Если выключен, поля не трогаются.

### 🧽 Очистка

Кнопка-ластик на панели быстрых инструментов удаляет у выбранных файлов только заголовок, описание, ключевые слова и copyright во всех перечисленных выше полях. Остальные метаданные (EXIF съёмки, GPS, дата и т. д.) остаются как были. Перед очисткой показывается подтверждение.

### 💾 Как сохраняются файлы

- файл перезаписывается на месте (`-overwrite_original`), дата изменения файла сохраняется;
- кириллица и другие символы Unicode записываются в UTF-8 (в IPTC выставляется `CodedCharacterSet=UTF8`);
- если ExifTool не смог прочитать папку, файлы не показываются, чтобы пустые поля не затёрли существующие метаданные.

---

## 📑 CSV

Формат совпадает с примером: разделитель `;`, строки CRLF, UTF-8, ключевые слова через запятую.

```csv
Filename;Title;Description;Keywords
photo_001.jpg;Woman holding yoga pose on mat;Woman folds forward in seated yoga stretch on gray mat;yoga, woman, stretching, flexibility
photo_002.jpg;Instructor assists student in aerial yoga;Barefoot instructor supports inverted student in hammock;aerial yoga, instructor, student
```

**Импорт** (`CSV↓`)
- файл разбирается, разделитель определяется сам (`;` `,` или табуляция), кодировка UTF-8 или Windows-1251;
- строки сопоставляются с файлами **текущей папки по имени файла** (регистр не важен; можно и без расширения, если имя однозначно);
- распознаются столбцы `Filename`, `Title`, `Description`, `Keywords` (а также русские названия: «Имя файла», «Заголовок», «Описание», «Ключевые слова»);
- пустые ячейки пропускаются, существующие значения не стираются;
- данные **только подставляются в карточки**, в файлы они не пишутся. Их можно поправить и затем сохранить (<kbd>⌘S</kbd>); импорт можно отменить (<kbd>⌘Z</kbd>).

**Экспорт** (`CSV↑`) · выгружаются выбранные файлы, а если ничего не выбрано, то все файлы текущей папки.

---

## 📂 Структура проекта

```
metaflow/
├── build.sh                    сборка, упаковка, иконка, запуск
├── Package.swift
├── icon.png                    иконка приложения
├── Resources/
│   └── Info.plist
└── Sources/MetaFlow/
    ├── MetaFlowApp.swift       точка входа, меню, окно настроек
    ├── AppState.swift          папки, редактирование, отмена/повтор, сохранение
    ├── AppState+Tools.swift    выделение, очистка, CSV, буфер метаданных
    ├── ExifToolService.swift   маппинг полей, чтение и запись через ExifTool
    ├── CSV.swift               разбор и формирование CSV
    ├── Thumbnails.swift        загрузка превью и кэш
    ├── ContentView.swift       окно, сайдбар, панели
    ├── MediaRowView.swift      карточка файла, блоки ключевых слов
    ├── Settings.swift          настройки, темы, локализация RU/EN
    ├── SettingsView.swift      окно настроек
    ├── FlowLayout.swift        раскладка блоков, иконка дискеты
    └── Models.swift            модели данных и лимиты
```

> Правка списка полей метаданных делается в одном месте: `MetadataMapping` в `ExifToolService.swift`.

---

## ℹ️ Примечания

- Программа работает без песочницы и без установки зависимостей: ExifTool нужен только системный `/usr/bin/perl`, он есть в macOS.
- При первом обращении к папкам «Рабочий стол», «Документы», «Загрузки» macOS спросит разрешение.
- Приложение подписано ad-hoc, поэтому собранная локально копия открывается без предупреждений Gatekeeper.

<div align="center">
<sub>Работает на <a href="https://exiftool.org">ExifTool</a> Фила Харви</sub>
</div>
