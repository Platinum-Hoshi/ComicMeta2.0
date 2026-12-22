# ComicMeta

ComicMeta is a small tool with a graphical interface for **renaming comic files and writing `ComicInfo.xml` metadata** into them, ready for comic servers like [Kavita](https://www.kavitareader.com/), Komga or any reader that understands ComicInfo.

You enter the series information once at the top, add your `.cbz` / `.cbr` files to the list, put them in the right order, fill in a release date per issue – and ComicMeta numbers, renames and tags everything in one go.

ComicMeta comes in two versions with the same features and the same result:

| Version | File | Runs on |
|---|---|---|
| **PowerShell** (original) | `ComicMeta-GUI.ps1` | Windows |
| **Python** | `comicmeta.py` | Windows, Linux, macOS |

> [!NOTE]
> The **Python version was translated from the PowerShell version with AI** (Claude by Anthropic). The PowerShell version is the original that was built step by step.

---

## Features

- **One form for the whole series** – universe, series, arc, publisher, genre and language are entered once and apply to every file.
- **Automatic numbering** – issue numbers follow the order of the list. Change the start number and everything updates instantly.
- **Arc support** – separate, independent arc numbering (shown in the title only).
- **Live preview** of the new file name for every entry.
- **Input validation** – the *Run* button only becomes active when all required fields, dates and start numbers are valid. Problems are listed in red.
- **Add files one by one or in bulk** – multi-select is sorted naturally (`2` before `10`). With a row selected, new files are inserted directly below it.
- **Reorder and remove** entries with ↑ / ↓ / Remove.
- **CBR support** – RAR-based `.cbr` files are converted to `.cbz` automatically (requires 7-Zip). `.cbr` files that are actually ZIP archives are detected and handled without conversion.
- **Page metadata** – page count, image sizes, front cover and double-page spreads are written to `ComicInfo.xml`.
- **Safe by design**
  - never overwrites an existing file
  - with a target folder, originals stay untouched (files are copied)
  - converted original `.cbr` files go to the **Recycle Bin**, not deleted permanently, and only after the new file was tagged successfully
  - one failing comic doesn't stop the rest of the batch

---

## PowerShell version (Windows)

### Requirements

| Requirement | Notes |
|---|---|
| Windows | WPF is Windows-only |
| Windows PowerShell 5.1 or PowerShell 7 | 5.1 is pre-installed on Windows 10/11 |
| [7-Zip](https://www.7-zip.org/) | **Only needed for RAR-based `.cbr` files** |

### Installation

1. Download `ComicMeta-GUI.ps1` into a folder of your choice, e.g. `C:\ComicMeta`.
2. *(Optional)* Install 7-Zip if you want to process `.cbr` files.
3. If 7-Zip is not installed in the default location, adjust the path at the top of the script:

   ```powershell
   # --- Einstellungen ---
   $SevenZip = "C:\Program Files\7-Zip\7z.exe"
   ```

> [!IMPORTANT]
> The script must be saved as **UTF-8 with BOM**. Windows PowerShell 5.1 otherwise misreads the umlauts in the interface (e.g. `fÃ¼r` instead of `für`).

### Start

Open the folder in Explorer, type `powershell` into the address bar, press Enter and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\ComicMeta-GUI.ps1
```

---

## Python version (Windows, Linux, macOS)

### Requirements

| Requirement | Notes |
|---|---|
| [Python](https://www.python.org/) 3.8 or newer | with Tkinter (included in the Windows and macOS installers; on Linux e.g. `sudo apt install python3-tk`) |
| [Pillow](https://pypi.org/project/Pillow/) | reads the image sizes |
| [Send2Trash](https://pypi.org/project/Send2Trash/) | moves converted `.cbr` files to the Recycle Bin / trash |
| [7-Zip](https://www.7-zip.org/) | **Only needed for RAR-based `.cbr` files** (Linux: package `7zip` or `p7zip-full`) |

### Installation

```bash
pip install -r requirements.txt
```

7-Zip is found automatically (in `PATH` or the default Windows installation folders). If it is somewhere else, set the path at the top of `comicmeta.py`:

```python
SEVEN_ZIP = r"D:\Tools\7-Zip\7z.exe"
```

### Start

```bash
python comicmeta.py
```

On Windows you can also double-click `comicmeta.py`, or rename it to `comicmeta.pyw` to start it without a console window.

### Differences to the PowerShell version

The workflow and the result are the same. Small differences:

- **Editing dates:** double-click a date cell or press **Enter** on a row. **Enter** saves and jumps straight to the next row's date, **Esc** cancels.
- **Writing `ComicInfo.xml`:** Python's `zipfile` can't remove single entries, so the archive is rewritten into a temporary file, which then replaces the original.
- If Send2Trash is missing, a converted original `.cbr` simply stays where it is (a note appears in the log).

---

## Usage

1. **Fill in the general section**

   | Field | Required | Example |
   |---|---|---|
   | Universum (universe) | yes | `Star Wars` |
   | Serie (series) | yes | `Dawn of the Jedi` |
   | Arc | no | `Force Storm` |
   | Publisher | yes | `Dark Horse Comics` |
   | Genre | yes | `Star Wars, Science Fiction` (separate with `, `) |
   | Sprache (language ISO) | no | `en` (default) |
   | Start-Nr. Serie | yes | number of the first issue in the list |
   | Start-Nr. Arc | with arc | arc number of the first issue in the list |
   | Zielordner (target folder) | no | empty = rename in place |

2. **Add files** with **+** (single file) or **Mehrere hinzufügen…** (multiple files).
3. **Check the order** and fix it with ↑ / ↓ if needed.
4. **Enter the release date** for each issue in the *Datum* column (`dd.MM.yyyy`).
5. Check the **Neuer Name** (new name) preview.
6. Click **Ausführen** (Run) once the status shows *Alles bereit* and confirm the dialog.

The log at the bottom shows the progress and any errors per file.

> [!TIP]
> For a series with several arcs, run one batch per arc and set the matching *Start-Nr. Serie* each time.

---

## Naming scheme

The new file name is always:

```
{Number}. {Title} ({Year}).cbz
```

The title depends on whether an arc is set:

| Case | Title |
|---|---|
| Without arc | `{Series} - {Number, 2 digits}` |
| With arc | `{Series} - {Arc} - {Arc number, 2 digits}` |

**Examples**

| Input | Result |
|---|---|
| Series `Darth Maul (2000)`, no arc, number 1, 2000 | `1. Darth Maul (2000) - 01 (2000).cbz` |
| Series `Dawn of the Jedi`, arc `Force Storm`, number 0, arc no. 0, 2012 | `0. Dawn of the Jedi - Force Storm - 00 (2012).cbz` |
| Series `Dawn of the Jedi`, arc `Prisoner of Bogan`, number 6, arc no. 1, 2012 | `6. Dawn of the Jedi - Prisoner of Bogan - 01 (2012).cbz` |

The universe is not part of the file name – it only appears in the metadata, so it may contain characters like `:`.
Series and arc must not contain characters that are invalid in Windows file names: `\ / : * ? " < > |`

---

## Written metadata (`ComicInfo.xml`)

| Field | Value |
|---|---|
| `Series` | `{Universe}: {Series}` – e.g. `Star Wars: Dawn of the Jedi` |
| `Number` | running issue number of the series |
| `Title` | same as the title in the file name |
| `Genre` | as entered |
| `Publisher` | as entered |
| `Day` / `Month` / `Year` | from the release date |
| `LanguageISO` | as entered (default `en`) |
| `PageCount` | number of images in the archive |
| `Pages` | one entry per page with width, height and size; the first page is marked as `FrontCover`, pages wider than 1.25 × the median width as `DoublePage` |

An existing `ComicInfo.xml` inside the archive is replaced.

---

## How files are processed

| Source file | With target folder | Without target folder |
|---|---|---|
| `.cbz` (ZIP) | copied to the target folder, copy is tagged | renamed in place, then tagged |
| `.cbr` that is actually ZIP | copied as `.cbz`, then tagged | renamed to `.cbz`, then tagged |
| `.cbr` (RAR) | converted to `.cbz` in the target folder, original stays | converted to `.cbz`, original moved to the Recycle Bin |

The real file type is detected from the first bytes of the file (`PK` = ZIP, `Rar!` = RAR), not from the extension.

---

## Recommended Kavita settings

For a comic library tagged with ComicMeta:

| Setting | Recommendation |
|---|---|
| Library type | **Comic (Flexible)** – keeps all issues of a series together even with custom numbering |
| Enable Metadata (ComicInfo/Epub/PDF) | **On** – otherwise Kavita ignores the written metadata |
| File types | Archive |
| Allow Metadata Matching | Off – your own metadata should take precedence |
| Default language | `en` (or your library's language) |

---

## Troubleshooting

| Problem | Solution |
|---|---|
| Umlauts look broken (`fÃ¼r`) – PowerShell | Save the script as **UTF-8 with BOM** |
| Script won't run / is blocked – PowerShell | Start it with `-ExecutionPolicy Bypass` as shown above |
| `No module named 'tkinter'` – Python | Install Tkinter, e.g. `sudo apt install python3-tk` on Linux |
| `Pillow fehlt` – Python | Run `pip install -r requirements.txt` |
| `7-Zip nicht gefunden` | Install 7-Zip or set the path at the top of the script |
| `7-Zip konnte die Datei nicht entpacken … Data Error` | The `.cbr` file is damaged (usually an incomplete download). The original stays untouched – download it again. |
| `Zieldatei existiert bereits` | A file with the new name already exists – ComicMeta never overwrites. Remove or rename it manually. |
| `Keine Bilddateien im CBZ gefunden` | The archive contains no `jpg`, `png`, `webp`, `gif` or `bmp` images |
| A converted `.cbz` remains after an error | If something fails after a RAR conversion, the untagged `.cbz` stays in place while the original is kept. Delete the `.cbz` and run again. |# ComicMeta

ComicMeta is a small Windows tool with a graphical interface for **renaming comic files and writing `ComicInfo.xml` metadata** into them, ready for comic servers like [Kavita](https://www.kavitareader.com/), Komga or any reader that understands ComicInfo.

You enter the series information once at the top, add your `.cbz` / `.cbr` files to the list, put them in the right order, fill in a release date per issue – and ComicMeta numbers, renames and tags everything in one go.

> [!NOTE]
> ComicMeta is written in PowerShell (WPF). It replaces the earlier text-file based version that downloaded and tagged comics in one step.

---

## Features

- **One form for the whole series** – universe, series, arc, publisher, genre and language are entered once and apply to every file.
- **Automatic numbering** – issue numbers follow the order of the list. Change the start number and everything updates instantly.
- **Arc support** – separate, independent arc numbering (shown in the title only).
- **Live preview** of the new file name for every entry.
- **Input validation** – the *Run* button only becomes active when all required fields, dates and start numbers are valid. Problems are listed in red.
- **Add files one by one or in bulk** – multi-select is sorted naturally (`2` before `10`). With a row selected, new files are inserted directly below it.
- **Reorder and remove** entries with ↑ / ↓ / Remove.
- **CBR support** – RAR-based `.cbr` files are converted to `.cbz` automatically (requires 7-Zip). `.cbr` files that are actually ZIP archives are detected and handled without conversion.
- **Page metadata** – page count, image sizes, front cover and double-page spreads are written to `ComicInfo.xml`.
- **Safe by design**
  - never overwrites an existing file
  - with a target folder, originals stay untouched (files are copied)
  - converted original `.cbr` files go to the **Recycle Bin**, not deleted permanently, and only after the new file was tagged successfully
  - one failing comic doesn't stop the rest of the batch

---

## Requirements

| Requirement | Notes |
|---|---|
| Windows | WPF is Windows-only |
| Windows PowerShell 5.1 or PowerShell 7 | 5.1 is pre-installed on Windows 10/11 |
| [7-Zip](https://www.7-zip.org/) | **Only needed for RAR-based `.cbr` files** |

---

## Installation

1. Download `ComicMeta-GUI.ps1` into a folder of your choice, e.g. `C:\ComicMeta`.
2. *(Optional)* Install 7-Zip if you want to process `.cbr` files.
3. If 7-Zip is not installed in the default location, adjust the path at the top of the script:

   ```powershell
   # --- Einstellungen ---
   $SevenZip = "C:\Program Files\7-Zip\7z.exe"
   ```

> [!IMPORTANT]
> If you edit the script, save it as **UTF-8 with BOM**. Windows PowerShell 5.1 otherwise misreads the umlauts in the interface (e.g. `fÃ¼r` instead of `für`).

---

## Usage

### Start the tool

Open the folder in Explorer, type `powershell` into the address bar, press Enter and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\ComicMeta-GUI.ps1
```

### Workflow

1. **Fill in the general section**

   | Field | Required | Example |
   |---|---|---|
   | Universum (universe) | yes | `Star Wars` |
   | Serie (series) | yes | `Dawn of the Jedi` |
   | Arc | no | `Force Storm` |
   | Publisher | yes | `Dark Horse Comics` |
   | Genre | yes | `Star Wars, Science Fiction` (separate with `, `) |
   | Sprache (language ISO) | no | `en` (default) |
   | Start-Nr. Serie | yes | number of the first issue in the list |
   | Start-Nr. Arc | with arc | arc number of the first issue in the list |
   | Zielordner (target folder) | no | empty = rename in place |

2. **Add files** with **+** (single file) or **Mehrere hinzufügen…** (multiple files).
3. **Check the order** and fix it with ↑ / ↓ if needed.
4. **Enter the release date** for each issue in the *Datum* column (`dd.MM.yyyy`).
5. Check the **Neuer Name** (new name) preview.
6. Click **Ausführen** (Run) once the status shows *Alles bereit* and confirm the dialog.

The log at the bottom shows the progress and any errors per file.

> [!TIP]
> For a series with several arcs, run one batch per arc and set the matching *Start-Nr. Serie* each time.

---

## Naming scheme

The new file name is always:

```
{Number}. {Title} ({Year}).cbz
```

The title depends on whether an arc is set:

| Case | Title |
|---|---|
| Without arc | `{Series} - {Number, 2 digits}` |
| With arc | `{Series} - {Arc} - {Arc number, 2 digits}` |

**Examples**

| Input | Result |
|---|---|
| Series `Darth Maul (2000)`, no arc, number 1, 2000 | `1. Darth Maul (2000) - 01 (2000).cbz` |
| Series `Dawn of the Jedi`, arc `Force Storm`, number 0, arc no. 0, 2012 | `0. Dawn of the Jedi - Force Storm - 00 (2012).cbz` |
| Series `Dawn of the Jedi`, arc `Prisoner of Bogan`, number 6, arc no. 1, 2012 | `6. Dawn of the Jedi - Prisoner of Bogan - 01 (2012).cbz` |

The universe is not part of the file name – it only appears in the metadata, so it may contain characters like `:`.
Series and arc must not contain characters that are invalid in Windows file names: `\ / : * ? " < > |`

---

## Written metadata (`ComicInfo.xml`)

| Field | Value |
|---|---|
| `Series` | `{Universe}: {Series}` – e.g. `Star Wars: Dawn of the Jedi` |
| `Number` | running issue number of the series |
| `Title` | same as the title in the file name |
| `Genre` | as entered |
| `Publisher` | as entered |
| `Day` / `Month` / `Year` | from the release date |
| `LanguageISO` | as entered (default `en`) |
| `PageCount` | number of images in the archive |
| `Pages` | one entry per page with width, height and size; the first page is marked as `FrontCover`, pages wider than 1.25 × the median width as `DoublePage` |

An existing `ComicInfo.xml` inside the archive is replaced.

---

## How files are processed

| Source file | With target folder | Without target folder |
|---|---|---|
| `.cbz` (ZIP) | copied to the target folder, copy is tagged | renamed in place, then tagged |
| `.cbr` that is actually ZIP | copied as `.cbz`, then tagged | renamed to `.cbz`, then tagged |
| `.cbr` (RAR) | converted to `.cbz` in the target folder, original stays | converted to `.cbz`, original moved to the Recycle Bin |

The real file type is detected from the first bytes of the file (`PK` = ZIP, `Rar!` = RAR), not from the extension.

---

## Recommended Kavita settings

For a comic library tagged with ComicMeta:

| Setting | Recommendation |
|---|---|
| Library type | **Comic (Flexible)** – keeps all issues of a series together even with custom numbering |
| Enable Metadata (ComicInfo/Epub/PDF) | **On** – otherwise Kavita ignores the written metadata |
| File types | Archive |
| Allow Metadata Matching | Off – your own metadata should take precedence |
| Default language | `en` (or your library's language) |

---

## Troubleshooting

| Problem | Solution |
|---|---|
| Umlauts look broken (`fÃ¼r`) | Save the script as **UTF-8 with BOM** |
| Script won't run / is blocked | Start it with `-ExecutionPolicy Bypass` as shown above |
| `7-Zip nicht gefunden` | Install 7-Zip or fix `$SevenZip` at the top of the script |
| `Zieldatei existiert bereits` | A file with the new name already exists – ComicMeta never overwrites. Remove or rename it manually. |
| `Keine Bilddateien im CBZ gefunden` | The archive contains no `jpg`, `png`, `webp`, `gif` or `bmp` images |
| A converted `.cbz` remains after an error | If something fails after a RAR conversion, the untagged `.cbz` stays in place while the original is kept. Delete the `.cbz` and run again. |
