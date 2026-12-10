#!/usr/bin/env python3
"""Contact sheet of every bundled cocktail: the 2:3 master and its 1:1 card crop (top at 22%).
Usage: tools/art/contact-sheet.py [out.png]   (default artifacts/art/cocktails.png)"""
import json, os, subprocess, sys, tempfile
root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
out = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(root, "artifacts/art/cocktails.png"))
os.makedirs(os.path.dirname(out), exist_ok=True)
m = json.load(open(os.path.join(root, "Assets/cocktails/manifest.json")))
src = os.path.join(root, "Assets/cocktails")
cells = "".join(
    f'<figure><div class="pair"><img class="m" src="file://{src}/{e["source"]}">'
    f'<div class="sq"><img src="file://{src}/{e["source"]}"></div></div>'
    f'<figcaption><b>{e["name"]}</b><span>{e["glass"]}{" · seed" if "moodboard" in e.get("origin", "") else ""}</span></figcaption></figure>'
    for e in m["images"])
cols = 5
rows = -(-len(m["images"]) // cols)
w, h = 1720, 120 + rows * 330
html = f"""<html><head><style>
body{{margin:0;background:#000;color:#F5EFE6;font:15px -apple-system,Helvetica;padding:40px}}
h1{{font:600 28px 'New York',Georgia,serif;margin:0 0 24px}}
.grid{{display:grid;grid-template-columns:repeat({cols},1fr);gap:24px}}
figure{{margin:0}} .pair{{display:flex;gap:8px;align-items:flex-start}}
.m{{width:160px;height:240px;display:block}} .sq{{width:150px;height:150px;overflow:hidden;position:relative}}
.sq img{{width:150px;position:absolute;top:-49.5px}}
figcaption{{margin-top:8px;display:flex;flex-direction:column}} span{{color:#FFB46B;font-size:13px}}
</style></head><body><h1>Cocktail art · {len(m["images"])}/102 · master 2:3 + 1:1 card crop</h1><div class="grid">{cells}</div></body></html>"""
with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False) as f:
    f.write(html)
subprocess.run(["/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "--headless=new", f"--screenshot={out}",
                f"--window-size={w},{h}", "--hide-scrollbars", "--allow-file-access-from-files", f"file://{f.name}"],
               capture_output=True)
os.unlink(f.name)
print("wrote", out)
