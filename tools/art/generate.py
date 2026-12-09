#!/usr/bin/env python3
"""Cocktail illustration pipeline (#8), built on the illustration style guide (#13).

Prompts and generation are #13's, reused as-is:
  docs/illustration-style/fill-cocktail.sh   fills prompts/cocktail.txt's slots
  docs/illustration-style/generate.sh        master prompt + subject -> Codex image gen -> JPEG
  docs/illustration-style/check-edges.sh     edges must fall off to black
This script picks the slot values per recipe (tools/art/glassware.json + tools/art/shots.json),
keeps the sources in Assets/cocktails/<id>.jpg with a manifest, and bundles a compressed HEIC per
recipe into the app (AppFeatures' Cocktails.xcassets, image set named by recipe ID).

  tools/art/generate.py print iba.negroni               # the full prompt, nothing generated
  tools/art/generate.py gen iba.kir iba.zombie -j 4     # generate, check, keep, bundle
  tools/art/generate.py gen --missing -j 4              # every recipe without art
  tools/art/generate.py gen iba.kir -n 2                # 2 candidates in artifacts/art/, keep none
  tools/art/generate.py pick iba.kir artifacts/art/iba.kir-2.jpg   # keep a candidate (or any image)
  tools/art/generate.py bundle [ids]                    # re-encode sources into the app + manifest
"""
import argparse, concurrent.futures as cf, datetime, hashlib, json, os, re, shutil, subprocess, sys, tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
STYLE = os.path.join(ROOT, "docs/illustration-style")
SHOTS = os.path.join(ROOT, "tools/art/shots.json")
GLASSWARE = os.path.join(ROOT, "tools/art/glassware.json")
SOURCES = os.path.join(ROOT, "Assets/cocktails")
MANIFEST = os.path.join(SOURCES, "manifest.json")
CATALOG = os.path.join(ROOT, "Packages/AppFeatures/Sources/AppFeatures/Resources/Cocktails.xcassets")
CANDIDATES = os.path.join(ROOT, "artifacts/art")
RECIPES = os.path.join(ROOT, "Packages/RecipeKit/Sources/RecipeKit/Resources/iba-cocktails.json")
MAX_BYTES = 200_000          # app-size budget per bundled image
BUNDLE_SIZE = (1024, 1536)   # 2:3 master; never upscaled


def load():
    recipes = {r["id"]: r for r in json.load(open(RECIPES))["recipes"]}
    shots = {k: v for k, v in json.load(open(SHOTS)).items() if not k.startswith("_")}
    return recipes, shots, json.load(open(GLASSWARE))


def slots(recipe, shot, gw):
    glass = shot.get("glass") or gw["glass"][recipe["glass"]]
    ice = shot.get("ice") or gw["iceByGlass"].get(f"{recipe['ice']}/{recipe['glass']}") or gw["ice"][recipe["ice"]]
    return [recipe["name"], glass, shot["liquid"], ice, shot["garnish"]]


def subject(recipe, shot, gw):
    return subprocess.check_output([os.path.join(STYLE, "fill-cocktail.sh"), *slots(recipe, shot, gw)], text=True)


def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, **kw)


def check_edges(path):
    r = run([os.path.join(STYLE, "check-edges.sh"), path])
    return r.returncode == 0, r.stdout.strip().split("  ")[0]


def generate_one(recipe, shot, gw, dest):
    with tempfile.TemporaryDirectory(prefix="art-") as tmp:
        subj = os.path.join(tmp, "subject.txt")
        open(subj, "w").write(subject(recipe, shot, gw))
        out = os.path.join(tmp, "out.jpg")
        r = run([os.path.join(STYLE, "generate.sh"), out, subj])
        if r.returncode != 0 or not os.path.exists(out):
            log = os.path.join(tmp, "out.log")
            tail = open(log).read()[-800:] if os.path.exists(log) else r.stdout + r.stderr
            return False, f"generation failed: {tail}"
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        shutil.copy(out, dest)
    ok, edges = check_edges(dest)
    return True, ("" if ok else "EDGE CHECK FAILED ") + edges


def dims(path):
    out = run(["sips", "-g", "pixelWidth", "-g", "pixelHeight", path]).stdout
    return int(re.search(r"pixelWidth: (\d+)", out).group(1)), int(re.search(r"pixelHeight: (\d+)", out).group(1))


def bundle_one(rid):
    """Source JPEG -> HEIC data set in the app's asset catalog, under MAX_BYTES."""
    src = os.path.join(SOURCES, f"{rid}.jpg")
    iset = os.path.join(CATALOG, f"{rid}.dataset")
    os.makedirs(iset, exist_ok=True)
    for f in os.listdir(iset):
        os.remove(os.path.join(iset, f))
    heic = os.path.join(iset, f"{rid}.heic")
    w, h = dims(src)
    with tempfile.TemporaryDirectory() as tmp:
        work = os.path.join(tmp, "in.jpg")
        shutil.copy(src, work)
        if w > BUNDLE_SIZE[0]:
            run(["sips", "-z", str(BUNDLE_SIZE[1]), str(BUNDLE_SIZE[0]), work], check=True)
        for q in (85, 75, 65, 55, 45):
            run(["sips", "-s", "format", "heic", "-s", "formatOptions", str(q), work, "--out", heic], check=True)
            if os.path.getsize(heic) <= MAX_BYTES:
                break
    json.dump({"data": [{"filename": f"{rid}.heic", "idiom": "universal", "universal-type-identifier": "public.heic"}],
               "info": {"author": "xcode", "version": 1}},
              open(os.path.join(iset, "Contents.json"), "w"), indent=2)
    return os.path.getsize(heic), q


def write_manifest(recipes, notes):
    old = {}
    if os.path.exists(MANIFEST):
        old = {e["id"]: e for e in json.load(open(MANIFEST)).get("images", [])}
    images = []
    for rid in sorted(recipes):
        src = os.path.join(SOURCES, f"{rid}.jpg")
        if not os.path.exists(src):
            continue
        sha = hashlib.sha256(open(src, "rb").read()).hexdigest()[:16]
        e = old.get(rid, {})
        if e.get("sha256") != sha:
            e = {"added": datetime.date.today().isoformat()}
        e.update(notes.get(rid, {}))
        w, h = dims(src)
        heic = os.path.join(CATALOG, f"{rid}.dataset", f"{rid}.heic")
        images.append({"id": rid, "name": recipes[rid]["name"], "glass": recipes[rid]["glass"], "source": f"{rid}.jpg",
                       "width": w, "height": h, "sha256": sha,
                       "bundledBytes": os.path.getsize(heic) if os.path.exists(heic) else None,
                       **{k: e[k] for k in ("added", "origin", "edges") if k in e}})
    os.makedirs(SOURCES, exist_ok=True)
    with open(MANIFEST, "w") as f:
        json.dump({"schemaVersion": 1, "style": "docs/illustration-style.md", "generator": "tools/art/generate.py",
                   "catalog": os.path.relpath(CATALOG, ROOT), "images": images}, f, indent=2)
        f.write("\n")
    print(f"manifest: {len(images)}/{len(recipes)} recipes have art")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("print"); p.add_argument("ids", nargs="+")
    g = sub.add_parser("gen")
    g.add_argument("ids", nargs="*"); g.add_argument("--missing", action="store_true")
    g.add_argument("-j", "--jobs", type=int, default=1)
    g.add_argument("-n", "--candidates", type=int, default=1, help=">1: write candidates to artifacts/art/ for review")
    k = sub.add_parser("pick"); k.add_argument("id"); k.add_argument("image")
    k.add_argument("--origin", default="picked candidate")
    b = sub.add_parser("bundle"); b.add_argument("ids", nargs="*")
    a = ap.parse_args()

    recipes, shots, gw = load()
    ids = getattr(a, "ids", None) or ([a.id] if a.cmd == "pick" else [])
    if a.cmd == "gen" and a.missing:
        ids = [i for i in recipes if not os.path.exists(os.path.join(SOURCES, f"{i}.jpg"))]
    if a.cmd == "bundle" and not ids:
        ids = [i for i in recipes if os.path.exists(os.path.join(SOURCES, f"{i}.jpg"))]
    bad = [i for i in ids if i not in recipes or i not in shots]
    if bad:
        sys.exit(f"unknown recipe id (not in RecipeKit or shots.json): {' '.join(bad)}")

    if a.cmd == "print":
        master = open(os.path.join(STYLE, "prompts/master.txt")).read()
        for i in ids:
            print(f"=== {i}\n{master}\n\n{subject(recipes[i], shots[i], gw)}")
        return

    notes = {}
    if a.cmd == "pick":
        os.makedirs(SOURCES, exist_ok=True)
        shutil.copy(a.image, os.path.join(SOURCES, f"{a.id}.jpg"))
        ok, edges = check_edges(os.path.join(SOURCES, f"{a.id}.jpg"))
        notes[a.id] = {"origin": a.origin, "edges": edges}
        print(("ok  " if ok else "EDGE CHECK FAILED ") + a.id, edges)

    if a.cmd == "gen":
        if not ids:
            sys.exit("nothing to do (pass ids or --missing)")
        jobs = [(i, n) for i in ids for n in range(1, a.candidates + 1)]

        def dest(i, n):
            return os.path.join(SOURCES, f"{i}.jpg") if a.candidates == 1 else os.path.join(CANDIDATES, f"{i}-{n}.jpg")

        failed = []
        with cf.ThreadPoolExecutor(max_workers=max(1, a.jobs)) as ex:
            futs = {ex.submit(generate_one, recipes[i], shots[i], gw, dest(i, n)): (i, n) for i, n in jobs}
            for f in cf.as_completed(futs):
                i, n = futs[f]
                ok, msg = f.result()
                print(("ok  " if ok else "FAIL"), os.path.relpath(dest(i, n), ROOT), msg, flush=True)
                if not ok:
                    failed.append(i)
                elif a.candidates == 1:
                    notes[i] = {"origin": "generated", "edges": msg}
        if a.candidates > 1:
            print(f"review the candidates in {os.path.relpath(CANDIDATES, ROOT)}/, then: tools/art/generate.py pick <id> <file>")
            return
        ids = [i for i in ids if i not in failed]

    for i in ids:
        size, q = bundle_one(i)
        print(f"bundled {i}: {size // 1000} KB HEIC (q {q})" + ("  OVER BUDGET" if size > MAX_BYTES else ""))
    write_manifest(recipes, notes)


if __name__ == "__main__":
    main()
