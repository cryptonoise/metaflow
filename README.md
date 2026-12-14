<div align="center">

<img src="icon.png" width="140" alt="MetaFlow">

# MetaFlow

**Быстрый редактор метаданных для микростоков на macOS**<br>
Заголовок · Описание · Ключевые слова · Copyright — для фото и видео, в одном окне.

<p>
  <img src="https://img.shields.io/badge/version-1.7-19B5C9?style=for-the-badge" alt="version">
  <img src="https://img.shields.io/badge/macOS-14%2B-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS">
  <img src="https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift">
  <img src="https://img.shields.io/badge/SwiftUI-native-0A84FF?style=for-the-badge" alt="SwiftUI">
  <img src="https://img.shields.io/badge/ExifTool-latest-8A9499?style=for-the-badge" alt="ExifTool">
</p>

<p>
  <a href="#-возможности">Возможности</a> ·
  <a href="#-сборка">Сборка</a> ·
  <a href="#-поля-метаданных">Поля метаданных</a> ·
  <a href="#-csv">CSV</a> ·
  <a href="#-структура-проекта">Структура</a>
</p>

</div>

---

## ✨ Возможности

| | Что умеет |
|---|---|
| 📁 **Папки и файлы** | Избранные папки и открытые. Можно добавить папку целиком или отдельные файлы (в сайдбаре появляется папка, где они лежат, с добавленными файлами). Перетаскивание на окно или на иконку в Dock |
| 🖼 **Фото и видео** | JPG, JPEG, MOV, MP4. Превью через QuickLook, размер настраивается ползунком |
| ✏️ **Три поля** | Заголовок, описание, ключевые слова с живыми счётчиками символов |
| 🏷 **Блоки ключевых слов** | Добавление по <kbd>Enter</kbd> или запятой, перетаскивание, удаление крестиком, первые 10 слов подсвечены коралловым |
| 🔎 **Найти и заменить** | Массовая замена текста в заголовках, описаниях и ключевых словах: с учётом регистра и только целые слова |
| ➕ **Добавить в конец** | Дописать текст в конец заголовков и описаний и добавить ключевые слова всем выбранным файлам, в том числе на нужную позицию |
| ©️ **Copyright** | Один раз вписал: пишется во все сохраняемые файлы |
| 📋 **Буфер метаданных** | Копировать метаданные одной карточки и вставить в другие |
| 📑 **CSV** | Импорт и экспорт метаданных, формат `Filename;Title;Description;Keywords` |
| 🧹 **Очистка** | Очистка заголовка, описания, ключевых слов и copyright у выбранных файлов |
| ↩️ **Отмена / повтор** | Для всех правок до сохранения. В файлы изменения пишутся только по кнопке «Сохранить» |
| 🎨 **Темы и языки** | 6 цветовых тем, интерфейс на русском и английском |
| 🪟 **Редактор файла** | Двойной клик по превью открывает редактор на всё окно: превью в оригинальном качестве с масштабированием, три поля, листание стрелками по кругу, «Сохранить» и «Отмена» |
| ⚙️ **Настройки** | Три вкладки: «Оформление», «Copyright», «Лимиты». Импорт и экспорт настроек в JSON: меню «Файл» |

### Лимиты и счётчики

Лимиты меняются в **Настройки → Лимиты**, ниже значения по умолчанию.

| Поле | Лимит | Цвет счётчика |
|---|---|---|
| Заголовок | 100 символов | 🟢 до 100 · 🔴 больше |
| Описание | 200 символов | 🟢 до 200 · 🔴 больше |
| Ключевые слова | 49 штук | серый до 49 · 🔴 50 и больше. Сверх лимита добавлять можно |

---

## 🛠 Сборка

**Требования:** macOS 14 или новее, Xcode (или Command Line Tools) со Swift 5.9+.

### Установка одной командой

Команда скачает скрипт `install.sh` в текущую папку, он скачает репозиторий в `./metaflow`, соберёт приложение и запустит его:

```bash
curl -fsSLO https://raw.githubusercontent.com/cryptonoise/metaflow/main/install.sh && bash install.sh
```

### Вручную

```bash
git clone https://github.com/cryptonoise/metaflow.git
cd metaflow
./build.sh
```

Что делает `build.sh`:

1. 📥 находит на GitHub ([exiftool/exiftool](https://github.com/exiftool/exiftool)) последнюю версию ExifTool и при необходимости скачивает её внутрь приложения;
2. 🔨 собирает проект через Swift Package Manager (`swift build -c release`);
3. 📦 упаковывает `build/MetaFlow.app`;
4. 🖼 делает иконку приложения из `icon.png` (нужен квадратный PNG);
5. ✍️ подписывает приложение ad-hoc и запускает его.

Долгие шаги идут под анимацией в консоли; если шаг упал, его вывод показывается целиком.

> Если `swift` не найден: `sudo xcode-select -s /Applications/Xcode.app`
>
> Альтернатива: открыть `Package.swift` в Xcode и нажать **Run**. ExifTool подхватится из `Resources/exiftool`.

Готовое приложение лежит в `build/MetaFlow.app`, его можно перетащить в «Программы». Версии MetaFlow и ExifTool показываются в окне «О программе MetaFlow».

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

Кнопка-ластик на панели быстрых инструментов очищает у выбранных файлов только заголовок, описание, ключевые слова и copyright во всех перечисленных выше полях. Остальные метаданные (EXIF съёмки, GPS, дата и т. д.) остаются как были. Перед очисткой показывается подтверждение. Как и остальные правки, очистка применяется к файлам по кнопке «Сохранить».

### 💾 Как сохраняются файлы

- изменения пишутся в файлы только по кнопке «Сохранить» (и по кнопке перезаписи на карточке);
- файл перезаписывается на месте (`-overwrite_original`), дата изменения файла сохраняется;
- кириллица и другие символы Unicode записываются в UTF-8 (в IPTC выставляется `CodedCharacterSet=UTF8`);
- если ExifTool не смог прочитать папку, файлы не показываются, чтобы пустые поля не затёрли существующие метаданные.

---

## 🪟 Редактор файла

Двойной клик по превью (или правый клик → «Открыть в редакторе») открывает редактор поверх всего окна программы:

- вверху иконка типа файла (фото или видео), имя файла, позиция в папке, например `11 / 333`, и крестик закрытия (то же, что «Отмена»);
- большое превью в оригинальном качестве. Масштаб: колесо мыши, щипок на трекпаде или кнопки лупы `+` / `−` в правом нижнем углу изображения, рядом кнопка сброса. При увеличении картинку можно двигать, зажав кнопку мыши;
- три поля на всю ширину окна: заголовок, описание, ключевые слова;
- внизу слева стрелка «предыдущий», по центру «Сохранить» и «Отмена», справа стрелка «следующий». Листание идёт по кругу (<kbd>⌘←</kbd> и <kbd>⌘→</kbd>);
- «Сохранить» записывает в файлы все изменённые файлы, которые открывались в редакторе (<kbd>⌘↩</kbd>), на кнопке горит счётчик несохранённых файлов; «Отмена» возвращает значения всех этих файлов, как до открытия редактора (<kbd>Esc</kbd>).

### Массовые действия

«Найти и заменить», «Добавить в конец», импорт CSV, вставка и очистка для нескольких файлов отменяются одним нажатием «Отменить» (<kbd>⌘Z</kbd>) целиком. Всплывающие окна можно перетаскивать мышью за верхнюю полосу.

---

## 💾 Настройки

Настройки хранятся в `~/Library/Preferences/com.metaflow.app.plist`. Перенести их на другой Mac можно через меню **Файл → Экспорт настроек… / Импорт настроек…** (файл JSON: язык, тема, Copyright, лимиты, размер превью, избранные папки, ширина сайдбара).

---

## 📑 CSV

Формат файла: разделитель `;`, строки CRLF, UTF-8, ключевые слова в одной ячейке через запятую.

| Filename | Title | Description | Keywords |
|---|---|---|---|
| photo_001.jpg | Mountain lake at sunrise | Calm mountain lake reflects the pink sky at sunrise | lake, mountain, sunrise, reflection, nature |
| photo_002.jpg | Old lighthouse on a rocky coast | White lighthouse stands on a rocky coast under a cloudy sky | lighthouse, coast, rocks, sea, clouds |
| video_001.mp4 | Waves rolling onto a sandy beach | Slow motion of gentle waves rolling onto an empty sandy beach | waves, beach, sand, slow motion, sea |

Так выглядит файл:

```csv
Filename;Title;Description;Keywords
photo_001.jpg;Mountain lake at sunrise;Calm mountain lake reflects the pink sky at sunrise;lake, mountain, sunrise, reflection, nature
photo_002.jpg;Old lighthouse on a rocky coast;White lighthouse stands on a rocky coast under a cloudy sky;lighthouse, coast, rocks, sea, clouds
video_001.mp4;Waves rolling onto a sandy beach;Slow motion of gentle waves rolling onto an empty sandy beach;waves, beach, sand, slow motion, sea
```

**Импорт CSV**
- разделитель определяется сам (`;` `,` или табуляция), кодировка UTF-8 или Windows-1251;
- строки сопоставляются с файлами **текущей папки по имени файла** (регистр не важен; можно и без расширения, если имя однозначно);
- распознаются столбцы `Filename`, `Title`, `Description`, `Keywords` (а также русские названия: «Имя файла», «Заголовок», «Описание», «Ключевые слова»);
- пустые ячейки пропускаются, существующие значения не стираются;
- данные **только подставляются в карточки**, в файлы они не пишутся. Их можно поправить и затем сохранить (<kbd>⌘S</kbd>); импорт можно отменить (<kbd>⌘Z</kbd>).

**Экспорт CSV** · выгружаются выбранные файлы, а если ничего не выбрано, то все файлы текущей папки.

---

## 📂 Структура проекта

```
metaflow/
├── install.sh                  установка одной командой (curl)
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
    ├── Dialogs.swift           «Найти и заменить», «Добавить в конец»
    ├── EditorView.swift        редактор файла на всё окно
    ├── MediaRowView.swift      карточка файла, блоки ключевых слов
    ├── Settings.swift          настройки, темы, локализация RU/EN
    ├── SettingsView.swift      настройки (вкладки)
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
