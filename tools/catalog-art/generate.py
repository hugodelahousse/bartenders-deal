#!/usr/bin/env python3
"""Catalog bottle art (#23), built on the illustration style guide (#13).

Each CatalogKit item gets one 2:3 painting in Assets/catalog/<id>.jpg (the 1024x1536 source). The app
bundles a copy sized for its largest slot (210 pt, 3x) in AppFeatures' Resources/Catalog/. The prompt is #13's master
prompt + prompts/bottle.txt (bottled items) or prompts/object.txt (produce, eggs, pantry still lifes),
with the slots from shots.json. Generation and the edge check are #13's scripts:
  docs/illustration-style/generate.sh       master + subject -> image -> JPEG
  docs/illustration-style/check-edges.sh    edges must fall off to black

  tools/catalog-art/generate.py print cat.campari           # the full prompt, nothing generated
  tools/catalog-art/generate.py gen cat.campari cat.aperol -j 4
  tools/catalog-art/generate.py gen --missing -j 4          # every item without art
  tools/catalog-art/generate.py gen cat.campari -n 2        # 2 candidates in artifacts/catalog-art/, keep none
  tools/catalog-art/generate.py pick cat.campari artifacts/catalog-art/cat.campari-2.jpg
  tools/catalog-art/generate.py manifest                    # refresh Assets/catalog/manifest.json
  tools/catalog-art/generate.py bundle [ids]                # re-encode sources into the app (gen/pick do it)
  tools/catalog-art/generate.py sheet [ids]                 # contact sheet -> docs/screenshots/issue-23/
"""
import argparse, concurrent.futures as cf, datetime, hashlib, json, os, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
STYLE = os.path.join(ROOT, "docs/illustration-style")
CATALOG = os.path.join(ROOT, "Packages/CatalogKit/Sources/CatalogKit/Resources/catalog.json")
SHOTS = os.path.join(HERE, "shots.json")
SOURCES = os.path.join(ROOT, "Assets/catalog")
MANIFEST = os.path.join(SOURCES, "manifest.json")
# What the app ships: CatalogThumbnails.height (210 pt) at 3x, so the largest slot decodes it as is.
BUNDLE = os.path.join(ROOT, "Packages/AppFeatures/Sources/AppFeatures/Resources/Catalog")
BUNDLE_LONG_SIDE = 630
BUNDLE_QUALITY = 82
CANDIDATES = os.path.join(ROOT, "artifacts/catalog-art")
SHEET = os.path.join(ROOT, "docs/screenshots/issue-23/catalog.jpg")


def load():
    items = {i["id"]: i for i in json.load(open(CATALOG))["items"]}
    shots = json.load(open(SHOTS))
    bottles = shots.pop("_bottles")
    shots = {k: v for k, v in shots.items() if not k.startswith("_")}
    return items, shots, bottles


def subject(item, shot, bottles):
    if "subject" in shot:
        template, values = "object.txt", {"SUBJECT": shot["subject"], "EXTRA": shot.get("extra", "")}
    else:
        bottle = (shot.get("bottle") or bottles.get(f"{item['category']}/{item['subcategory']}")
                  or bottles[item["category"]])
        template = "bottle.txt"
        values = {"BOTTLE": bottle, "LIQUID": shot["liquid"], "LABEL": shot["label"],
                  "WORDS": shot["words"], "EXTRA": shot.get("extra", "")}
    text = open(os.path.join(HERE, "prompts", template)).read()
    for k, v in values.items():
        text = text.replace("{" + k + "}", v)
    return text.replace("  ", " ")


def style_script(name):
    path = os.path.join(STYLE, name)
    if not os.path.exists(path):
        sys.exit(f"missing {os.path.relpath(path, ROOT)}: needs the #13 style guide (PR #20) on this branch")
    return path


def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, **kw)


def check_edges(path):
    r = run([style_script("check-edges.sh"), path])
    return r.returncode == 0, r.stdout.strip().split("  ")[0]


def generate_one(item, shot, bottles, dest):
    with tempfile.TemporaryDirectory(prefix="catalog-art-") as tmp:
        subj = os.path.join(tmp, "subject.txt")
        open(subj, "w").write(subject(item, shot, bottles))
        out = os.path.join(tmp, "out.jpg")
        r = run([style_script("generate.sh"), out, subj])
        if r.returncode != 0 or not os.path.exists(out):
            log = os.path.join(tmp, "out.log")
            tail = open(log).read()[-800:] if os.path.exists(log) else r.stdout + r.stderr
            return False, f"generation failed: {tail}"
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        shutil.copy(out, dest)
    ok, edges = check_edges(dest)
    return True, ("" if ok else "EDGE CHECK FAILED ") + edges


def bundle_one(item_id):
    """Source JPEG -> the app's copy, BUNDLE_LONG_SIDE px on the long side."""
    os.makedirs(BUNDLE, exist_ok=True)
    out = os.path.join(BUNDLE, f"{item_id}.jpg")
    run(["sips", "-Z", str(BUNDLE_LONG_SIDE), "-s", "format", "jpeg", "-s", "formatOptions", str(BUNDLE_QUALITY),
         os.path.join(SOURCES, f"{item_id}.jpg"), "--out", out], check=True)
    return os.path.getsize(out)


def write_manifest(items, notes):
    old = {}
    if os.path.exists(MANIFEST):
        old = {e["id"]: e for e in json.load(open(MANIFEST)).get("images", [])}
    images = []
    for iid, item in items.items():
        src = os.path.join(SOURCES, f"{iid}.jpg")
        if not os.path.exists(src):
            continue
        sha = hashlib.sha256(open(src, "rb").read()).hexdigest()[:16]
        e = old.get(iid, {})
        if e.get("sha256") != sha:
            e = {"added": datetime.date.today().isoformat()}
        e.update(notes.get(iid, {}))
        images.append({"id": iid, "name": item["name"], "category": item["category"], "source": f"{iid}.jpg",
                       "sha256": sha, **{k: e[k] for k in ("added", "origin", "edges") if k in e}})
    with open(MANIFEST, "w") as f:
        json.dump({"schemaVersion": 1, "style": "docs/illustration-style.md", "generator": "tools/catalog-art/generate.py",
                   "images": images}, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print(f"manifest: {len(images)}/{len(items)} items have art")


def sheet(items, ids, out):
    ids = [i for i in ids if os.path.exists(os.path.join(SOURCES, f"{i}.jpg"))]
    magick = shutil.which("magick")
    cmd = [magick, "montage"] if magick else [shutil.which("montage") or sys.exit("needs ImageMagick")]
    with tempfile.TemporaryDirectory() as tmp:
        args = []
        for i in ids:
            args += ["-label", f"{items[i]['name']}\n{items[i]['category']}", os.path.join(SOURCES, f"{i}.jpg")]
        os.makedirs(os.path.dirname(out), exist_ok=True)
        r = run(cmd + args + ["-tile", f"{min(8, len(ids))}x", "-geometry", "240x360+6+6", "-background", "black",
                              "-fill", "#EADBC8", "-pointsize", "14", "-quality", "82", out])
        if r.returncode != 0:
            sys.exit(r.stderr)
    print("wrote", os.path.relpath(out, ROOT), f"({len(ids)} items)")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("print"); p.add_argument("ids", nargs="+")
    g = sub.add_parser("gen")
    g.add_argument("ids", nargs="*"); g.add_argument("--missing", action="store_true")
    g.add_argument("-j", "--jobs", type=int, default=1)
    g.add_argument("-n", "--candidates", type=int, default=1, help=">1: write candidates to artifacts/catalog-art/")
    k = sub.add_parser("pick"); k.add_argument("id"); k.add_argument("image")
    k.add_argument("--origin", default="picked candidate")
    sub.add_parser("manifest")
    b = sub.add_parser("bundle"); b.add_argument("ids", nargs="*")
    s = sub.add_parser("sheet"); s.add_argument("ids", nargs="*"); s.add_argument("-o", "--out", default=SHEET)
    a = ap.parse_args()

    items, shots, bottles = load()
    ids = getattr(a, "ids", None) or ([a.id] if a.cmd == "pick" else [])
    if a.cmd == "gen" and a.missing:
        ids = [i for i in items if not os.path.exists(os.path.join(SOURCES, f"{i}.jpg"))]
    bad = [i for i in ids if i not in items or i not in shots]
    if bad:
        sys.exit(f"unknown item id (not in catalog.json or shots.json): {' '.join(bad)}")

    if a.cmd == "print":
        master = open(os.path.join(STYLE, "prompts/master.txt")).read() if os.path.exists(STYLE) else "<#13 master.txt>"
        for i in ids:
            print(f"=== {i}\n{master}\n\n{subject(items[i], shots[i], bottles)}")
        return
    if a.cmd == "sheet":
        return sheet(items, ids or list(items), a.out)
    if a.cmd == "bundle":
        ids = ids or sorted(i for i in items if os.path.exists(os.path.join(SOURCES, f"{i}.jpg")))
        total = sum(bundle_one(i) for i in ids)
        print(f"bundled {len(ids)} images, {total // 1024} KB, in {os.path.relpath(BUNDLE, ROOT)}/")
        return

    notes = {}
    if a.cmd == "pick":
        dest = os.path.join(SOURCES, f"{a.id}.jpg")
        shutil.copy(a.image, dest)
        ok, edges = check_edges(dest)
        notes[a.id] = {"origin": a.origin, "edges": edges}
        bundle_one(a.id)
        print(("ok  " if ok else "EDGE CHECK FAILED ") + a.id, edges)

    if a.cmd == "gen":
        if not ids:
            sys.exit("nothing to do (pass ids or --missing)")
        jobs = [(i, n) for i in ids for n in range(1, a.candidates + 1)]

        def dest(i, n):
            return os.path.join(SOURCES, f"{i}.jpg") if a.candidates == 1 else os.path.join(CANDIDATES, f"{i}-{n}.jpg")

        with cf.ThreadPoolExecutor(max_workers=max(1, a.jobs)) as ex:
            futs = {ex.submit(generate_one, items[i], shots[i], bottles, dest(i, n)): (i, n) for i, n in jobs}
            for f in cf.as_completed(futs):
                i, n = futs[f]
                ok, msg = f.result()
                print(("ok  " if ok else "FAIL"), os.path.relpath(dest(i, n), ROOT), msg, flush=True)
                if ok and a.candidates == 1:
                    notes[i] = {"origin": "generated", "edges": msg}
                    bundle_one(i)
        if a.candidates > 1:
            print(f"review {os.path.relpath(CANDIDATES, ROOT)}/, then: tools/catalog-art/generate.py pick <id> <file>")
            return

    write_manifest(items, notes)


if __name__ == "__main__":
    main()
