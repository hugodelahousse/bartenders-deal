#!/usr/bin/env python3
"""The app's translations: String Catalog upkeep and the copy review document (#247).

  l10n.py sync <stringsdata-dir>   merge the strings the compiler extracted into the catalog
  l10n.py review                   write the review document from the catalog
  l10n.py apply                    read the review document's French back into the catalog
  l10n.py check                    fail when the review document and the catalog disagree,
                                   or a string has no French
  l10n.py plurals <tsv>            give keys English plural forms: key<TAB>one<TAB>other
  l10n.py translate <tsv>          set French: key<TAB>French, or key<TAB>one<TAB>other

The catalog (App/Localizable.xcstrings) is what the app builds from. The review document
(docs/l10n/fr.md) is generated from it, one table per screen, and is also where the French is
edited: change a row's French (a PR suggestion works), then `scripts/l10n apply`. Notes in the
document are kept across regenerations. Stdlib only (macOS's python3).
"""

import hashlib
import json
import os
import plistlib
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CATALOG = os.path.join(ROOT, "App", "Localizable.xcstrings")
SOURCES = os.path.join(ROOT, "docs", "l10n", "sources.json")
REVIEW = os.path.join(ROOT, "docs", "l10n", "fr.md")
LANG = "fr"

# Debug-only code: routes, fixtures, the design gallery, automation. Never shipped, never translated.
DEBUG_ONLY = re.compile(
    r"/(DesignSystem/Gallery|Automation|Simless)/|/(Fixtures|Routes|WholeShebang|ScanFixtures|"
    r"LiveActivityPreview|SimlessFixtures)\.swift$")

# Where a string shows, by source file, in the order Hugo should read them (most-seen first).
# (section title, journey note, path patterns)
SECTIONS = [
    ("Recipes: what can I make tonight", "Journey 1, the first screen",
     [r"MyBar/RecipesView", r"MyBar/CoverageText", r"Components/RecipeListRow", r"MyBar/BarMatcher"]),
    ("Everywhere: tabs, amounts, methods, glasses", "Shared words, seen on most screens",
     [r"HomeView", r"AppRoot", r"Data/RecipeFormatting", r"RecipeDetail/IngredientQuantity",
      r"DesignSystem/", r"CardNavigation", r"Data/"]),
    ("A recipe's page", "Journey 2", [r"RecipeDetail/"]),
    ("Making it, step by step", "Journey 3, including the Live Activity",
     [r"MakeIt/", r"MakeItKit/", r"MakeItWidget/"]),
    ("Search and Explore", "Journeys 2 and 6", [r"Browse/", r"Taste/"]),
    ("Ingredients and the shopping list", "Journey 1",
     [r"MyBar/MyBarView", r"MyBar/MyBarModel", r"MyBar/Shopping", r"MyBar/Edits",
      r"CatalogItemDetailView", r"CatalogThumbnail", r"MyBar/IngredientCatalog",
      r"MyBar/BundledIngredientCatalog"]),
    ("Bars", "Switching and managing bars", [r"MyBar/"]),
    ("First launch", "Onboarding", [r"Onboarding/"]),
    ("Adding a recipe", "Editor, Describe It, links, menus",
     [r"Editor/", r"Freeform/", r"URLImport/", r"MenuScan/", r"ShareExtension/"]),
    ("Scanning your shelf", "Bar scan", [r"Scan/"]),
    ("Sharing", "Share links and shared favorites", [r"Sharing/", r"Book/"]),
    ("Siri and Spotlight", "", [r"Siri/"]),
    ("About and settings", "", [r"About/", r"AppIcon", r"App/"]),
    ("Other", "", [r""]),
]

PLACEHOLDER_NOTE = (
    "`%@` stands for a name or a phrase, `%lld` for a number. Keep each one (French may move it). "
    "`%1$@`, `%2$@`… are numbered when a line has several.")


def load_json(path, default=None):
    if not os.path.exists(path):
        return default
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def write_json(path, data, xcode=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    text = json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True,
                      separators=(",", " : ") if xcode else (",", ": "))
    with open(path, "w", encoding="utf-8") as f:
        f.write(text + "\n")


def load_catalog():
    return load_json(CATALOG, {"sourceLanguage": "en", "strings": {}, "version": "1.0"})


def relpath(path):
    return os.path.relpath(path, ROOT)


# ---- sync ----------------------------------------------------------------------------------------

def sync(stringsdata_dir):
    """Every Localizable key the compiler extracted from shipped code, with where it's used."""
    found = {}  # key -> {"comment": str, "where": [path:line]}
    for dirpath, _, files in os.walk(stringsdata_dir):
        if "/arm64" not in dirpath:  # one architecture is enough
            continue
        for name in files:
            if not name.endswith(".stringsdata"):
                continue
            with open(os.path.join(dirpath, name), "rb") as f:
                raw = f.read()
            data = json.loads(raw) if raw.lstrip()[:1] == b"{" else plistlib.loads(raw)
            source = data.get("source", "")
            if not source.startswith(ROOT) or DEBUG_ONLY.search(source):
                continue
            for entry in data.get("tables", {}).get("Localizable", []):
                key = entry["key"]
                item = found.setdefault(key, {"comment": "", "where": set()})
                if entry.get("comment") and not item["comment"]:
                    item["comment"] = entry["comment"]
                line = entry.get("location", {}).get("startingLine", 0)
                item["where"].add(f"{relpath(source)}:{line}")
    if not found:
        sys.exit(f"no strings found under {stringsdata_dir}")

    catalog = load_catalog()
    strings = catalog["strings"]
    added = [k for k in found if k not in strings]
    removed = [k for k in strings if k not in found]
    for key in removed:
        del strings[key]
    for key, item in found.items():
        entry = strings.setdefault(key, {})
        if item["comment"]:
            entry["comment"] = item["comment"]
        else:
            entry.pop("comment", None)
        entry.pop("extractionState", None)
        if not re.search(r"[^\W\d_]", re.sub(r"%(\d+\$)?(lld|@)", "", key)):
            entry["shouldTranslate"] = False  # only placeholders and punctuation: "%@ · %@"
    write_json(CATALOG, catalog, xcode=True)

    def order(where):  # path, then line as a number
        path, _, line = where.rpartition(":")
        return (path, int(line or 0))

    write_json(SOURCES, {k: sorted(v["where"], key=order) for k, v in sorted(found.items())})
    untranslated = [k for k, e in strings.items() if not french(e)]
    print(f"{len(strings)} strings: {len(added)} new, {len(removed)} gone, "
          f"{len(untranslated)} without French")


# ---- plural forms --------------------------------------------------------------------------------

def plural_entry(one, other):
    return {"variations": {"plural": {
        "one": {"stringUnit": {"state": "translated", "value": one}},
        "other": {"stringUnit": {"state": "translated", "value": other}},
    }}}


def plurals(tsv):
    catalog = load_catalog()
    strings = catalog["strings"]
    count = 0
    with open(tsv, encoding="utf-8") as f:
        for line in f:
            parts = line.rstrip("\n").split("\t")
            if len(parts) != 3 or not parts[0]:
                continue
            key, one, other = parts
            entry = strings.setdefault(key, {})
            entry.setdefault("localizations", {})["en"] = plural_entry(one, other)
            count += 1
    write_json(CATALOG, catalog, xcode=True)
    print(f"{count} English plural forms")


# ---- review document -----------------------------------------------------------------------------

def row_id(key, variant=None):
    base = hashlib.sha1(key.encode("utf-8")).hexdigest()[:6]
    return f"{base}.{variant}" if variant else base


def french(entry):
    """The French as {None: text} or {"one": …, "other": …}; empty when untranslated."""
    loc = entry.get("localizations", {}).get(LANG)
    if not loc:
        return {}
    if "stringUnit" in loc:
        return {None: loc["stringUnit"]["value"]}
    forms = loc.get("variations", {}).get("plural", {})
    return {k: v["stringUnit"]["value"] for k, v in forms.items()}


def english(key, entry):
    forms = entry.get("localizations", {}).get("en", {}).get("variations", {}).get("plural")
    if forms:
        return {k: v["stringUnit"]["value"] for k, v in forms.items()}
    return {None: key}


def section_of(wheres):
    for index, (_, _, patterns) in enumerate(SECTIONS):
        for where in wheres:
            if any(re.search(p, where) for p in patterns):
                return index
    return len(SECTIONS) - 1


def cell(text):
    return (text or "").replace("\\", "\\\\").replace("|", "\\|").replace("\n", "\\n")


def uncell(text):
    out, i = [], 0
    while i < len(text):
        c = text[i]
        if c == "\\" and i + 1 < len(text):
            n = text[i + 1]
            out.append({"n": "\n", "|": "|", "\\": "\\"}.get(n, "\\" + n))
            i += 2
            continue
        out.append(c)
        i += 1
    return "".join(out).strip()


ROW = re.compile(r"^\|\s*`([0-9a-f]{6}(?:\.(?:one|other))?)`\s*\|(.*)\|\s*$")


def split_row(rest):
    cells, current, i = [], [], 0
    while i < len(rest):
        c = rest[i]
        if c == "\\" and i + 1 < len(rest):
            current.append(rest[i:i + 2])
            i += 2
            continue
        if c == "|":
            cells.append("".join(current))
            current = []
        else:
            current.append(c)
        i += 1
    cells.append("".join(current))
    return cells


def read_review():
    """{row id: {"fr": text, "note": text}} from the review document."""
    rows = {}
    if not os.path.exists(REVIEW):
        return rows
    with open(REVIEW, encoding="utf-8") as f:
        for line in f:
            m = ROW.match(line.rstrip("\n"))
            if not m:
                continue
            cells = split_row(m.group(2))
            if len(cells) < 4:
                continue
            rows[m.group(1)] = {"fr": uncell(cells[1]), "note": uncell(cells[3])}
    return rows


def where_cell(wheres):
    links = []
    for where in wheres[:2]:
        path, _, line = where.rpartition(":")
        name = os.path.splitext(os.path.basename(path))[0]
        links.append(f"[{name}](../../{path}#L{line})")
    more = f" +{len(wheres) - 2}" if len(wheres) > 2 else ""
    return ", ".join(links) + more


def review():
    catalog = load_catalog()
    sources = load_json(SOURCES, {})
    notes = {k: v["note"] for k, v in read_review().items() if v["note"]}
    buckets = [[] for _ in SECTIONS]
    for key, entry in catalog["strings"].items():
        if entry.get("shouldTranslate") is False:
            continue
        wheres = sources.get(key, [])
        buckets[section_of(wheres)].append((wheres[0] if wheres else "~", key, entry, wheres))

    total = sum(len(b) for b in buckets)
    done = sum(1 for b in buckets for _, _, e, _ in b if french(e))
    out = [
        "# Last Word in French: copy review",
        "",
        "Every string the app shows, English next to French, by screen, most-seen first. "
        "Generated from `App/Localizable.xcstrings` by `scripts/l10n review`; recipes and "
        "ingredients have their own documents.",
        "",
        "**How to review:** comment on a row in the pull request, or rewrite its French "
        "(*Suggest changes* works) and commit. `scripts/l10n apply` then copies the French "
        "column back into the catalog. Leave the first column alone: it ties the row to its "
        "string. The *Note* column is free text and is kept.",
        "",
        f"{PLACEHOLDER_NOTE} Plurals have a row per form: `.one` (0 or 1 in French) and `.other`.",
        "",
        f"{done} of {total} strings translated.",
        "",
    ]
    for (title, journey, _), bucket in zip(SECTIONS, buckets):
        if not bucket:
            continue
        out.append(f"## {title}")
        out.append("")
        if journey:
            out.append(f"*{journey}.*")
            out.append("")
        out.append("| | English | Français | Where | Note |")
        out.append("|---|---|---|---|---|")
        for _, key, entry, wheres in sorted(bucket, key=lambda b: (b[0].rsplit(":", 1)[0],
                                                                   int(b[0].rsplit(":", 1)[-1] or 0)
                                                                   if ":" in b[0] else 0, b[1])):
            en, fr = english(key, entry), french(entry)
            comment = entry.get("comment", "")
            variants = ["one", "other"] if None not in en else [None]
            for variant in variants:
                rid = row_id(key, variant)
                note = notes.get(rid, "")
                where = where_cell(wheres)
                if comment and variant in (None, "one"):
                    where = f"{where}<br>*{cell(comment)}*"
                fr_text = fr.get(variant, fr.get(None, "")) if fr else ""
                out.append(f"| `{rid}` | {cell(en[variant])} | {cell(fr_text)} | {where} | "
                           f"{cell(note)} |")
        out.append("")
    os.makedirs(os.path.dirname(REVIEW), exist_ok=True)
    with open(REVIEW, "w", encoding="utf-8") as f:
        f.write("\n".join(out))
    print(f"{relpath(REVIEW)}: {done}/{total} translated")


# ---- apply and check -----------------------------------------------------------------------------

def set_french(entry, variant, text):
    locs = entry.setdefault("localizations", {})
    if variant is None:
        if text:
            locs[LANG] = {"stringUnit": {"state": "translated", "value": text}}
        else:
            locs.pop(LANG, None)
        return
    plural = locs.setdefault(LANG, {}).setdefault("variations", {}).setdefault("plural", {})
    locs[LANG].pop("stringUnit", None)
    if text:
        plural[variant] = {"stringUnit": {"state": "translated", "value": text}}
    else:
        plural.pop(variant, None)


def ids(catalog):
    out = {}
    for key, entry in catalog["strings"].items():
        en = english(key, entry)
        for variant in (["one", "other"] if None not in en else [None]):
            out[row_id(key, variant)] = (key, variant)
    return out


def apply():
    catalog = load_catalog()
    by_id = ids(catalog)
    changed = 0
    for rid, row in read_review().items():
        if rid not in by_id:
            print(f"warning: row {rid} matches no string (stale document? run scripts/l10n)")
            continue
        key, variant = by_id[rid]
        entry = catalog["strings"][key]
        current = french(entry)
        old = current.get(variant, current.get(None, "")) if current else ""
        if row["fr"] != old:
            set_french(entry, variant, row["fr"])
            changed += 1
    write_json(CATALOG, catalog, xcode=True)
    print(f"{changed} French strings updated")


def translate(path):
    """French from a TSV: key<TAB>French, or key<TAB>one<TAB>other for a plural. `~` is a no-break
    space (French puts one before : ; ? and inside « »), `\\n` a line break."""
    catalog = load_catalog()
    count = 0
    with open(path, encoding="utf-8") as f:
        for line in f:
            if not line.strip() or line.startswith("#"):
                continue
            parts = [p.replace("~", "\u00a0").replace("\\n", "\n") for p in line.rstrip("\n").split("\t")]
            key = parts[0].replace("\u00a0", "~")
            entry = catalog["strings"].get(key)
            if entry is None:
                print(f"warning: no string {key!r}")
                continue
            if len(parts) == 3:
                set_french(entry, "one", parts[1])
                set_french(entry, "other", parts[2])
            else:
                set_french(entry, None, parts[1])
            count += 1
    write_json(CATALOG, catalog, xcode=True)
    print(f"{count} French strings set")


def placeholders(text):
    return sorted(re.findall(r"%(?:\d+\$)?(?:lld|ld|d|@|f|\.\df)", text or ""))


def check():
    catalog = load_catalog()
    problems = []
    rows = read_review()
    for rid, (key, variant) in ids(catalog).items():
        entry = catalog["strings"][key]
        if entry.get("shouldTranslate") is False:
            continue
        fr = french(entry)
        text = fr.get(variant, fr.get(None)) if fr else None
        if not text:
            problems.append(f"no French: {key!r}" + (f" ({variant})" if variant else ""))
            continue
        en = english(key, entry).get(variant) or key
        strip = lambda p: [re.sub(r"\d+\$", "", x) for x in p]  # noqa: E731
        if sorted(strip(placeholders(en))) != sorted(strip(placeholders(text))) and variant != "one":
            problems.append(f"placeholders differ: {key!r} -> {text!r}")
        if rows.get(rid, {}).get("fr", None) != text:
            problems.append(f"review document out of date for {key!r} (scripts/l10n review)")
    for problem in problems[:40]:
        print(problem)
    if len(problems) > 40:
        print(f"… and {len(problems) - 40} more")
    if problems:
        sys.exit(1)
    print("French: complete, review document current")


if __name__ == "__main__":
    args = sys.argv[1:]
    commands = {"sync": lambda: sync(args[1]), "review": review, "apply": apply, "check": check,
                "plurals": lambda: plurals(args[1]), "translate": lambda: translate(args[1])}
    if not args or args[0] not in commands:
        sys.exit(__doc__)
    commands[args[0]]()
