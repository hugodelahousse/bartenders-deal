#!/usr/bin/env python3
"""Generate cocktail illustrations with Codex image generation.

Builds one prompt per recipe from tools/art/prompt-template.txt (the style's master prompt),
tools/art/glassware.json (glass + ice per RecipeKit value) and tools/art/shots.json (per-drink
subject lines), runs `codex exec` for each, and writes Assets/cocktails/<id>.jpg plus
Assets/cocktails/manifest.json (keyed by recipe ID). The first image (REFERENCE_ID) is the series
master and is attached as a reference to every other generation for consistency.

  tools/art/generate.py iba.negroni iba.last-word   # specific drinks
  tools/art/generate.py --missing -j 4              # everything without an image, 4 in parallel
  tools/art/generate.py --all -j 4                  # regenerate the whole menu
  tools/art/generate.py --print iba.negroni         # show the prompt, generate nothing
  tools/art/generate.py --manifest                  # rebuild manifest.json only

Recipes come from RecipeKit's iba-cocktails.json (in the working tree if present, otherwise from
the git ref in $RECIPES_REF, default origin/issue-3-data-model) or --recipes PATH.
"""
import argparse, concurrent.futures as cf, datetime, hashlib, json, os, re, shutil, subprocess, sys, tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEMPLATE = os.path.join(ROOT, "tools/art/prompt-template.txt")
GLASSWARE = os.path.join(ROOT, "tools/art/glassware.json")
SHOTS = os.path.join(ROOT, "tools/art/shots.json")
OUT = os.path.join(ROOT, "Assets/cocktails")
RECIPES_PATH = "Packages/RecipeKit/Sources/RecipeKit/Resources/iba-cocktails.json"
REFERENCE_ID = "iba.negroni"
MODEL = os.environ.get("CODEX_MODEL", "gpt-5.6-sol")
SIZE = (1024, 1536)
REFERENCE_LINE = ("Match the attached reference image exactly for style, surface, lighting, framing and color; "
                  "only the glass, drink and garnish change.")


def load_recipes(path=None):
    if path:
        return json.load(open(path))["recipes"]
    local = os.path.join(ROOT, RECIPES_PATH)
    if os.path.exists(local):
        return json.load(open(local))["recipes"]
    ref = os.environ.get("RECIPES_REF", "origin/issue-3-data-model")
    raw = subprocess.check_output(["git", "-C", ROOT, "show", f"{ref}:{RECIPES_PATH}"])
    return json.loads(raw)["recipes"]


def load_style():
    raw = open(TEMPLATE).read()
    pending = "STYLE-PENDING" in raw
    template = "\n".join(l for l in raw.splitlines() if not l.startswith("#"))
    gw = json.load(open(GLASSWARE))
    return gw, template, pending


def garnish_text(recipe, shot):
    if "garnish" in shot:
        g = shot["garnish"]
        return "None, a clean drink." if g == "none" else g
    gs = [i for i in recipe["ingredients"] if i.get("garnish")]
    if not gs:
        return "None, a clean drink."
    parts = []
    for i in gs:
        name = i["name"].split(" or ")[0]
        parts.append(f"{name} ({i['note']})" if i.get("note") else name)
    return ", ".join(parts) + "."


def build_prompt(recipe, shot, gw, template, with_reference):
    ice = recipe["ice"]
    ice_desc = gw["ice"][ice]
    if ice == "cubes" and recipe["glass"] in ("rocks", "doubleRocks"):
        ice_desc = gw["cubesInRocks"]
    ice_desc = shot.get("iceText") or ice_desc
    fields = {
        "reference_line": REFERENCE_LINE if with_reference else "",
        "name": recipe["name"],
        "drink": shot["drink"],
        "glass_description": shot.get("glass") or gw["glass"][recipe["glass"]],
        "ice_description": ice_desc,
        "garnish": garnish_text(recipe, shot),
        "notes": shot.get("notes", ""),
    }
    p = template
    for k, v in fields.items():
        p = p.replace("{" + k + "}", v)
    return re.sub(r"\n{2,}", "\n", p).strip()


def dims(path):
    out = subprocess.check_output(["sips", "-g", "pixelWidth", "-g", "pixelHeight", path], text=True)
    w = int(re.search(r"pixelWidth: (\d+)", out).group(1))
    h = int(re.search(r"pixelHeight: (\d+)", out).group(1))
    return w, h


def generate(recipe, prompt, reference):
    rid = recipe["id"]
    dest = os.path.join(OUT, f"{rid}.jpg")
    with tempfile.TemporaryDirectory(prefix=f"art-{rid}-") as tmp:
        instr = ("Use your image generation tool to create exactly one image, portrait 1024x1536, from the "
                 "brief below. Pass the brief to the tool as-is (you may tighten wording, never drop a rule). "
                 + ("The attached image is the series reference: give it to the image tool as the reference. "
                    if reference else "")
                 + "Then copy the generated PNG into the current directory as exactly `out.png`. "
                 "Do not write any other files and do not generate more than one image.\n\nBRIEF:\n" + prompt)
        cmd = ["codex", "exec", "-m", MODEL, "--skip-git-repo-check", "-s", "workspace-write", "-C", tmp]
        if reference:
            cmd += ["-i", reference]
        cmd += ["--", instr]
        log = os.path.join(tmp, "codex.log")
        with open(log, "w") as lf:
            rc = subprocess.run(cmd, stdout=lf, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL).returncode
        src = os.path.join(tmp, "out.png")
        if rc != 0 or not os.path.exists(src):
            tail = open(log).read()[-1500:]
            return rid, False, f"codex rc={rc}, no out.png\n{tail}"
        w, h = dims(src)
        if (w, h) != SIZE:
            # scale to cover then center-crop to 2:3
            scale = max(SIZE[0] / w, SIZE[1] / h)
            subprocess.run(["sips", "-z", str(round(h * scale)), str(round(w * scale)), src], check=True, capture_output=True)
            subprocess.run(["sips", "-c", str(SIZE[1]), str(SIZE[0]), src], check=True, capture_output=True)
        subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "80", src, "--out", dest],
                       check=True, capture_output=True)
    return rid, True, f"{w}x{h}"


def write_manifest(recipes, prompts):
    path = os.path.join(OUT, "manifest.json")
    old = {}
    if os.path.exists(path):
        old = {e["id"]: e for e in json.load(open(path)).get("images", [])}
    images = []
    for r in sorted(recipes, key=lambda r: r["id"]):
        f = os.path.join(OUT, f"{r['id']}.jpg")
        if not os.path.exists(f):
            continue
        e = old.get(r["id"], {})
        sha = hashlib.sha256(open(f, "rb").read()).hexdigest()[:16]
        if r["id"] in prompts or e.get("sha256") != sha:
            e = {"generated": datetime.date.today().isoformat(), "model": MODEL,
                 "promptSHA": hashlib.sha256(prompts.get(r["id"], "").encode()).hexdigest()[:16] if r["id"] in prompts else e.get("promptSHA")}
        w, h = dims(f)
        images.append({"id": r["id"], "name": r["name"], "file": f"{r['id']}.jpg", "glass": r["glass"],
                       "width": w, "height": h, "sha256": sha, "generated": e.get("generated"),
                       "model": e.get("model", MODEL), "promptSHA": e.get("promptSHA")})
    json.dump({"schemaVersion": 1, "style": "tools/art/prompt-template.txt", "reference": f"{REFERENCE_ID}.jpg",
               "generator": "tools/art/generate.py", "images": images}, open(path, "w"), indent=2)
    open(path, "a").write("\n")
    missing = sorted(r["id"] for r in recipes if not os.path.exists(os.path.join(OUT, f"{r['id']}.jpg")))
    print(f"manifest: {len(images)} images, {len(missing)} missing" + (f": {' '.join(missing)}" if 0 < len(missing) <= 10 else ""))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--missing", action="store_true")
    ap.add_argument("--manifest", action="store_true", help="only rebuild manifest.json")
    ap.add_argument("--print", action="store_true", help="print prompts, generate nothing")
    ap.add_argument("--no-reference", action="store_true", help="don't attach the master reference image")
    ap.add_argument("--recipes")
    ap.add_argument("-j", "--jobs", type=int, default=1)
    a = ap.parse_args()

    recipes = load_recipes(a.recipes)
    by_id = {r["id"]: r for r in recipes}
    shots = json.load(open(SHOTS))
    gw, template, pending = load_style()
    os.makedirs(OUT, exist_ok=True)

    if a.manifest:
        return write_manifest(recipes, {})
    if a.all:
        ids = list(by_id)
    elif a.missing:
        ids = [i for i in by_id if not os.path.exists(os.path.join(OUT, f"{i}.jpg"))]
    else:
        ids = a.ids
    unknown = [i for i in ids if i not in by_id or i not in shots]
    if unknown:
        sys.exit(f"unknown id (not in recipes or shots.json): {' '.join(unknown)}")
    if not ids:
        sys.exit("nothing to do (pass ids, --missing or --all)")

    ref_path = os.path.join(OUT, f"{REFERENCE_ID}.jpg")
    prompts = {}
    for i in ids:
        use_ref = not a.no_reference and i != REFERENCE_ID and os.path.exists(ref_path)
        prompts[i] = build_prompt(by_id[i], shots[i], gw, template, use_ref)
    if a.print:
        for i in ids:
            print(f"=== {i}\n{prompts[i]}\n")
        return
    if pending:
        sys.exit("prompt-template.txt is STYLE-PENDING: fill in the style from docs/illustration-style.md (#13) first")

    # The master reference goes first so the rest can match it.
    if REFERENCE_ID in ids and len(ids) > 1:
        ids.remove(REFERENCE_ID)
        rid, ok, msg = generate(by_id[REFERENCE_ID], prompts[REFERENCE_ID], None)
        print(("ok  " if ok else "FAIL"), rid, msg, flush=True)
        prompts = {k: build_prompt(by_id[k], shots[k], gw, template, not a.no_reference) for k in ids} | {REFERENCE_ID: prompts[REFERENCE_ID]}

    done = {}
    with cf.ThreadPoolExecutor(max_workers=max(1, a.jobs)) as ex:
        futs = {ex.submit(generate, by_id[i], prompts[i],
                          None if (a.no_reference or i == REFERENCE_ID or not os.path.exists(ref_path)) else ref_path): i
                for i in ids}
        for f in cf.as_completed(futs):
            rid, ok, msg = f.result()
            done[rid] = ok
            print(("ok  " if ok else "FAIL"), rid, msg, flush=True)
    write_manifest(recipes, {k: v for k, v in prompts.items() if done.get(k, k == REFERENCE_ID)})
    if not all(done.values()):
        sys.exit(1)


if __name__ == "__main__":
    main()
