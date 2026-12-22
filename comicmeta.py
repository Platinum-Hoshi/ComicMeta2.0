#!/usr/bin/env python3
"""
ComicMeta - Python-Version

Benennt Comic-Dateien (.cbz / .cbr) um und schreibt eine ComicInfo.xml hinein.

Diese Datei ist eine Übersetzung der PowerShell-Version (ComicMeta-GUI.ps1)
und wurde mit KI (Claude von Anthropic) erstellt.

Benötigt:
    Python 3.8+ mit Tkinter
    pip install -r requirements.txt   (Pillow, Send2Trash)
    7-Zip, nur für RAR-basierte .cbr-Dateien
"""

import itertools
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from dataclasses import dataclass
from datetime import datetime
from xml.sax.saxutils import escape

import tkinter as tk
from tkinter import filedialog, messagebox, ttk

try:
    from PIL import Image
except ImportError:  # wird beim Start gemeldet
    Image = None

try:
    from send2trash import send2trash
except ImportError:  # dann bleibt die originale CBR einfach liegen
    send2trash = None


# =====================================================================
#  Einstellungen
# =====================================================================

# Pfad zu 7-Zip. None = automatisch suchen (PATH und Standard-Installationsorte)
SEVEN_ZIP = None

INVALID_CHARS = re.compile(r'[\\/:*?"<>|]')
IMAGE_FILE = re.compile(r"\.(jpe?g|png|webp|gif|bmp)$", re.IGNORECASE)
DOUBLE_PAGE_THRESHOLD = 1.25
DATE_FORMAT = "%d.%m.%Y"


class ComicError(Exception):
    """Ein erwarteter Fehler, der im Log verständlich angezeigt wird."""


# =====================================================================
#  Datenmodell
# =====================================================================

_ids = itertools.count(1)


@dataclass
class ComicEntry:
    path: str
    date: str = ""
    number: int = 0
    arc_number: str = ""
    new_name: str = ""

    def __post_init__(self):
        self.iid = "e{}".format(next(_ids))  # Kennung der Zeile in der Tabelle

    @property
    def file_name(self):
        return os.path.basename(self.path)


@dataclass
class Page:
    index: int
    width: int
    height: int
    size_bytes: int


# =====================================================================
#  Hilfsfunktionen
# =====================================================================

def parse_date(text):
    """Datum im Format dd.MM.yyyy lesen. Gibt None zurück, wenn es ungültig ist."""
    try:
        return datetime.strptime((text or "").strip(), DATE_FORMAT)
    except ValueError:
        return None


def natural_key(name):
    """Zum Sortieren: Zahlen auf 10 Stellen auffüllen, damit 2 vor 10 kommt."""
    return re.sub(r"\d+", lambda m: m.group().zfill(10), name.lower())


def same_path(a, b):
    """Gleiche Datei? Unter Windows ohne Beachtung der Gross-/Kleinschreibung."""
    return os.path.normcase(os.path.abspath(a)) == os.path.normcase(os.path.abspath(b))


def ps_round(value):
    """Runden wie [int] in PowerShell (auf die gerade Zahl, wie Pythons round)."""
    return int(round(value))


def median(values):
    values = sorted(values)
    n = len(values)
    if n == 0:
        return 0
    if n % 2 == 1:
        return values[n // 2]
    return ps_round((values[n // 2 - 1] + values[n // 2]) / 2)


def xml_escape(text):
    return escape(text or "", {'"': "&quot;", "'": "&apos;"})


def find_seven_zip():
    if SEVEN_ZIP:
        return SEVEN_ZIP if os.path.isfile(SEVEN_ZIP) else None
    for name in ("7z", "7zz", "7za"):
        found = shutil.which(name)
        if found:
            return found
    for candidate in (r"C:\Program Files\7-Zip\7z.exe", r"C:\Program Files (x86)\7-Zip\7z.exe"):
        if os.path.isfile(candidate):
            return candidate
    return None


# =====================================================================
#  Verarbeitung (gleiche Logik wie in der PowerShell-Version)
# =====================================================================

def get_comic_pages(cbz_path):
    """Seiten aus der CBZ lesen (Breite, Höhe, Grösse)."""
    with zipfile.ZipFile(cbz_path) as zf:
        infos = sorted(
            (i for i in zf.infolist() if not i.is_dir() and IMAGE_FILE.search(i.filename)),
            key=lambda i: i.filename.lower(),
        )
        if not infos:
            raise ComicError("Keine Bilddateien im CBZ gefunden.")

        pages = []
        for index, info in enumerate(infos):
            try:
                with zf.open(info) as f, Image.open(f) as img:
                    width, height = img.size
            except Exception as ex:
                raise ComicError("Bild nicht lesbar: {} ({})".format(info.filename, ex))
            pages.append(Page(index, int(width), int(height), int(info.compress_size)))
        return pages


def build_comicinfo_xml(series, number, title, genre, publisher, date, language_iso, pages):
    """ComicInfo.xml als Text zusammenbauen."""
    median_width = median([p.width for p in pages])

    lines = [
        "<?xml version='1.0' encoding='utf-8'?>",
        '<ComicInfo xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xmlns:xsd="http://www.w3.org/2001/XMLSchema">',
        "  <Series>{}</Series>".format(xml_escape(series)),
        "  <Number>{}</Number>".format(number),
        "  <Title>{}</Title>".format(xml_escape(title)),
        "  <Genre>{}</Genre>".format(xml_escape(genre)),
        "  <Publisher>{}</Publisher>".format(xml_escape(publisher)),
        "  <Day>{}</Day>".format(date.day),
        "  <Month>{}</Month>".format(date.month),
        "  <Year>{}</Year>".format(date.year),
        "  <LanguageISO>{}</LanguageISO>".format(xml_escape(language_iso)),
        "  <PageCount>{}</PageCount>".format(len(pages)),
        "  <Pages>",
    ]

    limit = ps_round(median_width * DOUBLE_PAGE_THRESHOLD)
    for p in pages:
        is_double = median_width > 0 and p.width > limit
        type_attr = ' Type="FrontCover"' if p.index == 0 else ""
        lines.append(
            '    <Page DoublePage="{}" Image="{}" ImageHeight="{}" ImageSize="{}" ImageWidth="{}"{} />'.format(
                "True" if is_double else "False", p.index, p.height, p.size_bytes, p.width, type_attr
            )
        )

    lines += ["  </Pages>", "</ComicInfo>", ""]
    return "\n".join(lines)


def write_comicinfo(cbz_path, xml):
    """ComicInfo.xml in die CBZ schreiben (eine vorhandene wird ersetzt).

    Pythons zipfile kann keine Einträge löschen. Darum wird das Archiv in eine
    temporäre Datei neu geschrieben und ersetzt danach das Original.
    """
    tmp_path = cbz_path + ".comicmeta-tmp"
    try:
        with zipfile.ZipFile(cbz_path) as src, zipfile.ZipFile(tmp_path, "w") as dst:
            for item in src.infolist():
                if item.filename.lower() == "comicinfo.xml":
                    continue
                dst.writestr(item, src.read(item))
            dst.writestr("ComicInfo.xml", xml.encode("utf-8"), compress_type=zipfile.ZIP_DEFLATED)
        os.replace(tmp_path, cbz_path)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

    # Prüfen, ob es wirklich drin ist
    with zipfile.ZipFile(cbz_path) as check:
        if "ComicInfo.xml" not in check.namelist():
            raise ComicError("ComicInfo.xml wurde nicht ins CBZ geschrieben.")


def get_archive_type(path):
    """Erkennen, was die Datei wirklich ist (anhand der ersten Bytes)."""
    with open(path, "rb") as f:
        head = f.read(4)
    if head[:2] == b"PK":
        return "zip"
    if head == b"Rar!":
        return "rar"
    return "unknown"


def convert_rar_to_cbz(rar_path, cbz_path):
    """RAR mit 7-Zip entpacken und als CBZ (ZIP) neu packen."""
    seven_zip = find_seven_zip()
    if not seven_zip:
        raise ComicError("7-Zip nicht gefunden. Bitte installieren oder SEVEN_ZIP oben im Skript setzen.")

    flags = getattr(subprocess, "CREATE_NO_WINDOW", 0)  # unter Windows kein Konsolenfenster
    with tempfile.TemporaryDirectory(prefix="ComicMeta_") as tmp:
        result = subprocess.run(
            [seven_zip, "x", rar_path, "-o" + tmp, "-y"],
            capture_output=True, text=True, errors="replace", creationflags=flags,
        )
        if result.returncode != 0:
            details = "; ".join(
                line.strip() for line in (result.stdout + result.stderr).splitlines() if "ERROR" in line
            )
            raise ComicError(
                "7-Zip konnte die Datei nicht entpacken (Code {}). {}".format(result.returncode, details).strip()
            )

        try:
            with zipfile.ZipFile(cbz_path, "w", zipfile.ZIP_DEFLATED) as zf:
                for root, dirs, files in os.walk(tmp):
                    dirs.sort()
                    for name in sorted(files):
                        full = os.path.join(root, name)
                        zf.write(full, os.path.relpath(full, tmp))
        except Exception:
            if os.path.exists(cbz_path):  # keine halbfertige CBZ liegen lassen
                os.remove(cbz_path)
            raise


# =====================================================================
#  Oberfläche
# =====================================================================

class ComicMetaApp:
    COLUMNS = ("nr", "arc", "file", "date", "new")

    def __init__(self, root):
        self.root = root
        self.entries = []
        self.busy = False
        self.editor = None  # Eingabefeld für das Datum, wenn gerade bearbeitet wird

        root.title("ComicMeta")
        root.geometry("1100x760")
        root.minsize(850, 600)

        self.vars = {
            "universe": tk.StringVar(),
            "serie": tk.StringVar(),
            "arc": tk.StringVar(),
            "publisher": tk.StringVar(),
            "genre": tk.StringVar(),
            "language": tk.StringVar(value="en"),
            "start": tk.StringVar(value="1"),
            "arc_start": tk.StringVar(value="1"),
            "target": tk.StringVar(),
        }

        self._build_header()
        self._build_file_list()
        self._build_bottom()

        # Auslöser: was muss bei welcher Änderung neu berechnet werden?
        for key in ("start", "arc_start", "arc"):
            self.vars[key].trace_add("write", lambda *_: self.update_numbers())
        self.vars["serie"].trace_add("write", lambda *_: self.update_names())
        for key in ("universe", "publisher", "genre", "target"):
            self.vars[key].trace_add("write", lambda *_: self.update_state())

        self.update_state()
        self.log("ComicMeta bereit.")

    # ---------------------------------------------------------------
    #  Aufbau der Oberfläche
    # ---------------------------------------------------------------

    def _build_header(self):
        frame = ttk.LabelFrame(self.root, text="Allgemein (gilt für alle Comics)", padding=8)
        frame.pack(fill="x", padx=12, pady=(12, 6))
        frame.columnconfigure(1, weight=1)
        frame.columnconfigure(3, weight=1)

        def field(row, col, label, key, width=None):
            ttk.Label(frame, text=label).grid(row=row, column=col, sticky="w", padx=(0, 8), pady=4)
            entry = ttk.Entry(frame, textvariable=self.vars[key], width=width or 20)
            entry.grid(row=row, column=col + 1, sticky="w" if width else "ew", padx=(0, 16), pady=4)
            return entry

        self.inputs = [
            field(0, 0, "Universum *", "universe"),
            field(0, 2, "Serie *", "serie"),
            field(1, 0, "Arc (optional)", "arc"),
            field(1, 2, "Publisher *", "publisher"),
            field(2, 0, "Genre *", "genre"),
            field(2, 2, "Sprache (ISO)", "language"),
            field(3, 0, "Start-Nr. Serie", "start", width=8),
            field(3, 2, "Start-Nr. Arc", "arc_start", width=8),
        ]

        ttk.Label(frame, text="Zielordner (optional)").grid(row=4, column=0, sticky="w", padx=(0, 8), pady=4)
        target_frame = ttk.Frame(frame)
        target_frame.grid(row=4, column=1, columnspan=3, sticky="ew", padx=(0, 16), pady=4)
        target_frame.columnconfigure(0, weight=1)
        target_entry = ttk.Entry(target_frame, textvariable=self.vars["target"])
        target_entry.grid(row=0, column=0, sticky="ew", padx=(0, 6))
        self.btn_browse = ttk.Button(target_frame, text="...", width=4, command=self.browse_target)
        self.btn_browse.grid(row=0, column=1)
        self.inputs.append(target_entry)

    def _build_file_list(self):
        frame = ttk.LabelFrame(self.root, text="Dateien", padding=8)
        frame.pack(fill="both", expand=True, padx=12, pady=6)

        buttons = ttk.Frame(frame)
        buttons.pack(side="bottom", fill="x", pady=(8, 0))
        self.btn_add = ttk.Button(buttons, text="+", width=4, command=self.add_one)
        self.btn_add_many = ttk.Button(buttons, text="Mehrere hinzufügen...", command=self.add_many)
        self.btn_up = ttk.Button(buttons, text="\u2191", width=4, command=lambda: self.move(-1))
        self.btn_down = ttk.Button(buttons, text="\u2193", width=4, command=lambda: self.move(1))
        self.btn_remove = ttk.Button(buttons, text="Entfernen", command=self.remove)
        for b in (self.btn_add, self.btn_add_many, self.btn_up, self.btn_down, self.btn_remove):
            b.pack(side="left", padx=(0, 6))
        ttk.Label(
            buttons, text="Datum: Doppelklick oder Enter zum Bearbeiten, Enter springt zur nächsten Zeile",
            foreground="gray",
        ).pack(side="right")

        table = ttk.Frame(frame)
        table.pack(fill="both", expand=True)
        self.tree = ttk.Treeview(table, columns=self.COLUMNS, show="headings", selectmode="browse")
        headings = {
            "nr": ("Nr.", 50, False),
            "arc": ("Arc-Nr.", 60, False),
            "file": ("Datei", 300, True),
            "date": ("Datum (dd.MM.yyyy)", 150, False),
            "new": ("Neuer Name", 450, True),
        }
        for col, (text, width, stretch) in headings.items():
            self.tree.heading(col, text=text, anchor="w")
            self.tree.column(col, width=width, minwidth=40, stretch=stretch, anchor="w")

        scroll = ttk.Scrollbar(table, orient="vertical", command=self.tree.yview)
        self.tree.configure(yscrollcommand=scroll.set)
        self.tree.pack(side="left", fill="both", expand=True)
        scroll.pack(side="right", fill="y")

        self.tree.bind("<Double-1>", self._on_double_click)
        self.tree.bind("<Return>", lambda e: self._edit_selected_date())

    def _build_bottom(self):
        frame = ttk.Frame(self.root, height=140)
        frame.pack(fill="x", padx=12, pady=(6, 12))
        frame.pack_propagate(False)

        right = ttk.Frame(frame, width=280)
        right.pack(side="right", fill="y")
        right.pack_propagate(False)
        self.btn_run = ttk.Button(right, text="Ausführen", command=self.run)
        self.btn_run.pack(side="bottom", fill="x", ipady=6)
        self.status = tk.Label(right, justify="left", anchor="nw", wraplength=270)
        self.status.pack(side="top", fill="both", expand=True, pady=(0, 8))

        log_frame = ttk.Frame(frame)
        log_frame.pack(side="left", fill="both", expand=True, padx=(0, 10))
        font = ("Consolas", 9) if sys.platform == "win32" else ("Courier", 9)
        self.log_text = tk.Text(log_frame, wrap="word", font=font, state="disabled", height=6)
        log_scroll = ttk.Scrollbar(log_frame, orient="vertical", command=self.log_text.yview)
        self.log_text.configure(yscrollcommand=log_scroll.set)
        self.log_text.pack(side="left", fill="both", expand=True)
        log_scroll.pack(side="right", fill="y")

    # ---------------------------------------------------------------
    #  Log
    # ---------------------------------------------------------------

    def log(self, msg):
        line = "[{:%H:%M:%S}] {}\n".format(datetime.now(), msg)
        self.log_text.configure(state="normal")
        self.log_text.insert("end", line)
        self.log_text.see("end")
        self.log_text.configure(state="disabled")
        if self.busy:
            self.root.update()  # Fenster neu zeichnen, damit das Log live erscheint

    # ---------------------------------------------------------------
    #  Nummern, Namen, Prüfung
    # ---------------------------------------------------------------

    def _int_or_zero(self, key):
        try:
            return int(self.vars[key].get().strip())
        except ValueError:
            return 0

    def get_title(self, entry):
        serie = self.vars["serie"].get().strip()
        arc = self.vars["arc"].get().strip()
        if arc:
            return "{} - {} - {}".format(serie, arc, entry.arc_number)
        return "{} - {:02d}".format(serie, entry.number)

    def update_numbers(self):
        start = self._int_or_zero("start")
        arc_start = self._int_or_zero("arc_start")
        has_arc = bool(self.vars["arc"].get().strip())

        for i, entry in enumerate(self.entries):
            entry.number = start + i
            entry.arc_number = "{:02d}".format(arc_start + i) if has_arc else ""
        self.update_names()

    def update_names(self):
        for entry in self.entries:
            date = parse_date(entry.date)
            year = date.year if date else "????"
            entry.new_name = "{}. {} ({}).cbz".format(entry.number, self.get_title(entry), year)
            if self.tree.exists(entry.iid):
                self.tree.item(entry.iid, values=self._row_values(entry))
        self.update_state()

    def get_problems(self):
        problems = []
        v = {k: var.get() for k, var in self.vars.items()}

        if not v["universe"].strip():
            problems.append("Universum fehlt")
        if not v["serie"].strip():
            problems.append("Serie fehlt")
        if not v["publisher"].strip():
            problems.append("Publisher fehlt")
        if not v["genre"].strip():
            problems.append("Genre fehlt")

        if INVALID_CHARS.search(v["serie"]):
            problems.append('Serie enthält ungültige Zeichen: \\ / : * ? " < > |')
        if INVALID_CHARS.search(v["arc"]):
            problems.append('Arc enthält ungültige Zeichen: \\ / : * ? " < > |')

        if not re.fullmatch(r"\s*\d+\s*", v["start"]):
            problems.append("Start-Nr. Serie muss eine Zahl >= 0 sein")
        if v["arc"].strip() and not re.fullmatch(r"\s*\d+\s*", v["arc_start"]):
            problems.append("Start-Nr. Arc muss eine Zahl >= 0 sein")

        target = v["target"].strip()
        if target and not os.path.isdir(target):
            problems.append("Zielordner existiert nicht")

        if not self.entries:
            problems.append("Keine Dateien in der Liste")
        else:
            bad = [str(e.number) for e in self.entries if parse_date(e.date) is None]
            if bad:
                problems.append("Datum fehlt/ungültig bei Nr. " + ", ".join(bad))
        return problems

    def update_state(self):
        problems = self.get_problems()
        if problems:
            self.status.configure(text="\n".join("- " + p for p in problems), fg="firebrick")
            self.btn_run.state(["disabled"])
        else:
            self.status.configure(text="Alles bereit.", fg="forest green")
            if not self.busy:
                self.btn_run.state(["!disabled"])

    # ---------------------------------------------------------------
    #  Tabelle
    # ---------------------------------------------------------------

    def _row_values(self, e):
        return (e.number, e.arc_number, e.file_name, e.date, e.new_name)

    def _render_rows(self, select=None):
        self.tree.delete(*self.tree.get_children())
        for e in self.entries:
            self.tree.insert("", "end", iid=e.iid, values=self._row_values(e))
        if select is not None and self.tree.exists(select.iid):
            self.tree.selection_set(select.iid)
            self.tree.focus(select.iid)
            self.tree.see(select.iid)

    def _selected_index(self):
        sel = self.tree.selection()
        if not sel:
            return -1
        for i, e in enumerate(self.entries):
            if e.iid == sel[0]:
                return i
        return -1

    # ---------------------------------------------------------------
    #  Datum direkt in der Tabelle bearbeiten
    # ---------------------------------------------------------------

    def _on_double_click(self, event):
        if self.busy:
            return
        row = self.tree.identify_row(event.y)
        if row and self.tree.identify_column(event.x) == "#4":
            self._open_date_editor(row)

    def _edit_selected_date(self):
        sel = self.tree.selection()
        if sel and not self.busy:
            self._open_date_editor(sel[0])

    def _entry_by_iid(self, iid):
        return next((e for e in self.entries if e.iid == iid), None)

    def _open_date_editor(self, iid):
        self.close_editor()
        entry = self._entry_by_iid(iid)
        if entry is None:
            return
        self.tree.selection_set(iid)
        self.tree.see(iid)
        self.tree.update_idletasks()
        bbox = self.tree.bbox(iid, "#4")
        if not bbox:
            return

        x, y, w, h = bbox
        old_value = entry.date
        var = tk.StringVar(value=entry.date)
        editor = ttk.Entry(self.tree, textvariable=var)
        editor.place(x=x, y=y, width=w, height=h)
        editor.focus_set()
        editor.select_range(0, "end")

        def live_update(*_):
            entry.date = var.get().strip()
            self.update_names()

        def next_row(_event=None):
            self.close_editor()
            i = self.entries.index(entry)
            if i + 1 < len(self.entries):
                self._open_date_editor(self.entries[i + 1].iid)
            return "break"

        def cancel(_event=None):
            entry.date = old_value
            self.close_editor()
            self.update_names()
            return "break"

        var.trace_add("write", live_update)
        editor.bind("<Return>", next_row)
        editor.bind("<Tab>", next_row)
        editor.bind("<Escape>", cancel)
        # Nur dieses Eingabefeld schliessen (nicht ein inzwischen neu geöffnetes)
        editor.bind("<FocusOut>", lambda e: self.close_editor() if self.editor is editor else None)
        self.editor = editor

    def close_editor(self):
        if self.editor is not None:
            editor, self.editor = self.editor, None
            editor.destroy()

    # ---------------------------------------------------------------
    #  Knöpfe der Liste
    # ---------------------------------------------------------------

    def _insert_position(self):
        idx = self._selected_index()
        return idx + 1 if idx >= 0 else len(self.entries)

    def _add_files(self, paths, position):
        added = []
        for path in paths:
            if any(same_path(e.path, path) for e in self.entries):
                self.log("Schon in der Liste: " + os.path.basename(path))
                continue
            entry = ComicEntry(path)
            self.entries.insert(position, entry)
            position += 1
            added.append(entry)
            self.log("Hinzugefügt: " + entry.file_name)

        self._render_rows(select=added[-1] if added else None)
        self.update_numbers()
        return added

    def add_one(self):
        self.close_editor()
        path = filedialog.askopenfilename(
            title="Comic hinzufügen", filetypes=[("Comics", "*.cbz *.cbr"), ("Alle Dateien", "*.*")]
        )
        if path:
            self._add_files([os.path.normpath(path)], self._insert_position())

    def add_many(self):
        self.close_editor()
        paths = filedialog.askopenfilenames(
            title="Mehrere Comics hinzufügen", filetypes=[("Comics", "*.cbz *.cbr"), ("Alle Dateien", "*.*")]
        )
        if paths:
            paths = sorted((os.path.normpath(p) for p in paths), key=lambda p: natural_key(os.path.basename(p)))
            added = self._add_files(paths, self._insert_position())
            self.log("{} Datei(en) hinzugefügt.".format(len(added)))

    def move(self, step):
        self.close_editor()
        idx = self._selected_index()
        new_idx = idx + step
        if idx < 0 or not (0 <= new_idx < len(self.entries)):
            return
        entry = self.entries.pop(idx)
        self.entries.insert(new_idx, entry)
        self._render_rows(select=entry)
        self.update_numbers()

    def remove(self):
        self.close_editor()
        idx = self._selected_index()
        if idx < 0:
            return
        entry = self.entries.pop(idx)
        self.log("Entfernt: " + entry.file_name)
        next_entry = self.entries[min(idx, len(self.entries) - 1)] if self.entries else None
        self._render_rows(select=next_entry)
        self.update_numbers()

    def browse_target(self):
        folder = filedialog.askdirectory(title="Zielordner wählen")
        if folder:
            folder = os.path.normpath(folder)
            self.vars["target"].set(folder)
            self.log("Zielordner: " + folder)

    # ---------------------------------------------------------------
    #  Ausführen
    # ---------------------------------------------------------------

    def _set_busy(self, busy):
        self.busy = busy
        state = ["disabled"] if busy else ["!disabled"]
        for widget in self.inputs + [self.btn_browse, self.btn_add, self.btn_add_many,
                                     self.btn_up, self.btn_down, self.btn_remove, self.btn_run]:
            widget.state(state)
        if not busy:
            self.update_state()

    def run(self):
        self.close_editor()
        if self.get_problems():
            self.update_state()
            return

        target = self.vars["target"].get().strip()
        if target:
            mode = "nach\n{}\nkopiert (Originale bleiben)".format(target)
        else:
            mode = "im selben Ordner umbenannt"
        if not messagebox.askyesno("ComicMeta", "{} Comic(s) werden {}.\n\nFortfahren?".format(len(self.entries), mode)):
            return

        series = "{}: {}".format(self.vars["universe"].get().strip(), self.vars["serie"].get().strip())
        genre = self.vars["genre"].get().strip()
        publisher = self.vars["publisher"].get().strip()
        lang = self.vars["language"].get().strip() or "en"

        ok = failed = 0
        self._set_busy(True)
        try:
            total = len(self.entries)
            for i, entry in enumerate(self.entries):
                self.log("[{}/{}] {}".format(i + 1, total, entry.file_name))
                try:
                    pages = self._process(entry, target, series, genre, publisher, lang)
                    self.log("    OK: {} Seiten -> {}".format(pages, entry.new_name))
                    ok += 1
                except Exception as ex:
                    self.log("    FEHLER: {}".format(ex))
                    failed += 1
        finally:
            self._set_busy(False)

        self.log("Fertig: {} OK, {} Fehler.".format(ok, failed))
        self.update_names()

    def _process(self, entry, target, series, genre, publisher, lang):
        src = entry.path
        folder = target or os.path.dirname(src)
        dest = os.path.join(folder, entry.new_name)
        recycle = None

        # --- 1) Kopieren / Umbenennen / Umwandeln ---
        kind = get_archive_type(src)
        if kind == "rar":
            if os.path.exists(dest):
                raise ComicError("Zieldatei existiert bereits: " + entry.new_name)
            convert_rar_to_cbz(src, dest)
            self.log("    RAR in CBZ umgewandelt")
            if not target:
                recycle = src  # Original später in den Papierkorb
        elif kind == "zip":
            if same_path(src, dest):
                if src != dest:  # nur Gross-/Kleinschreibung anders -> über Zwischennamen
                    os.rename(src, dest + ".tmp")
                    os.rename(dest + ".tmp", dest)
            elif os.path.exists(dest):
                raise ComicError("Zieldatei existiert bereits: " + entry.new_name)
            elif target:
                shutil.copy2(src, dest)
            else:
                shutil.move(src, dest)
        else:
            raise ComicError("Unbekanntes Dateiformat (weder ZIP noch RAR).")
        entry.path = dest

        # --- 2) Seiten lesen + XML bauen ---
        pages = get_comic_pages(dest)
        xml = build_comicinfo_xml(
            series=series,
            number=entry.number,
            title=self.get_title(entry),
            genre=genre,
            publisher=publisher,
            date=parse_date(entry.date),
            language_iso=lang,
            pages=pages,
        )

        # --- 3) XML in die CBZ schreiben ---
        write_comicinfo(dest, xml)

        # Original-CBR erst in den Papierkorb, wenn alles geklappt hat
        if recycle:
            if send2trash:
                send2trash(recycle)
                self.log("    Original-CBR in den Papierkorb verschoben")
            else:
                self.log("    Hinweis: Send2Trash nicht installiert, Original-CBR bleibt liegen")

        return len(pages)


# =====================================================================
#  Start
# =====================================================================

def main():
    if sys.platform == "win32":
        try:  # scharfe Schrift auf hochauflösenden Bildschirmen
            import ctypes
            ctypes.windll.shcore.SetProcessDpiAwareness(1)
        except Exception:
            pass

    root = tk.Tk()
    if Image is None:
        root.withdraw()
        messagebox.showerror("ComicMeta", "Pillow fehlt.\n\nBitte installieren mit:\npip install -r requirements.txt")
        return
    ComicMetaApp(root)
    root.mainloop()


if __name__ == "__main__":
    main()
