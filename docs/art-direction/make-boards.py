#!/usr/bin/env python3
"""Build boards/<file>.html (one overview board per direction) from directions.json.
Then run render.sh to turn mockups + boards into PNGs."""
import json, html, pathlib

here = pathlib.Path(__file__).resolve().parent
dirs = json.loads((here / "directions.json").read_text())
(here / "boards").mkdir(exist_ok=True)
W, H = 2560, 1440

for d in dirs:
    b, disp, ui = d["board"], d["display"], d["ui"]
    fonts = f'<link href="https://fonts.googleapis.com/css2?{d["fonts"]}&display=block" rel="stylesheet">' if d["fonts"] else ""
    pals = "".join(
        f'<div class="pl"><div class="pll">{html.escape(p["label"])}</div><div class="sw">'
        + "".join(f'<div><i style="background:{c}"></i><b>{html.escape(n)}</b><span>{c}</span></div>' for n, c in p["colors"])
        + "</div></div>" for p in d["palettes"])
    rules = "".join(f"<li>{html.escape(r)}</li>" for r in d["rules"])
    page = f"""<!doctype html><html data-size="{W}x{H}"><head><meta charset="utf-8">{fonts}
<style>
@font-face{{font-family:NY;src:url("file:///System/Library/Fonts/NewYork.ttf")}}
*{{box-sizing:border-box;margin:0;padding:0}}
html,body{{width:{W}px;height:{H}px;overflow:hidden}}
body{{background:{b["texture"]},{b["bg"]};color:{b["fg"]};font-family:system-ui;-webkit-font-smoothing:antialiased;display:flex;gap:64px;padding:80px 84px}}
.disp{{font-family:"{disp["family"]}";{disp["css"]}}}
.ui{{font-family:"{ui["family"]}";{ui["css"]}}}
.info{{width:700px;flex:none;display:flex;flex-direction:column}}
.tag{{font:600 22px/1 system-ui;letter-spacing:.2em;text-transform:uppercase;color:{b["accent"]}}}
h1{{font-size:104px;line-height:1;margin:18px 0 22px}}
.pitch{{font:400 27px/1.45 system-ui;color:{b["fg"]};opacity:.92}}
h4{{font:700 17px/1 system-ui;letter-spacing:.2em;text-transform:uppercase;color:{b["mute"]};margin:40px 0 16px}}
.pl+.pl{{margin-top:18px}}
.pll{{font:500 18px/1 system-ui;color:{b["mute"]};margin-bottom:10px}}
.sw{{display:flex;gap:12px}}
.sw div{{width:104px}}
.sw i{{display:block;height:64px;border-radius:12px;box-shadow:inset 0 0 0 1.5px {b["line"]}}}
.sw b{{display:block;font:600 16px/1.2 system-ui;margin-top:8px}}
.sw span{{font:500 14px/1 ui-monospace,monospace;color:{b["mute"]}}}
.type .s1{{font-size:64px;line-height:1}}
.type .s2{{font-size:28px;margin-top:12px}}
.type small{{display:block;font:500 16px/1.3 system-ui;color:{b["mute"]};margin-top:6px}}
ul{{list-style:none;font:400 20px/1.4 system-ui}}
li{{padding-left:22px;position:relative;margin-bottom:10px}}
li:before{{content:"";position:absolute;left:0;top:11px;width:9px;height:9px;border-radius:2px;background:{b["accent"]}}}
.phones{{display:flex;gap:40px;flex:none}}
.ph{{display:flex;flex-direction:column;align-items:center;gap:20px}}
.dev{{width:570px;height:1239px;border-radius:92px;padding:12px;background:#050505;box-shadow:0 0 0 2px #3a3a3a,0 40px 80px rgba(0,0,0,.45)}}
.dev img{{width:546px;height:1215px;border-radius:80px;display:block}}
.cap{{font:600 18px/1 system-ui;letter-spacing:.2em;text-transform:uppercase;color:{b["mute"]}}}
.art{{width:384px;flex:none;display:flex;flex-direction:column;gap:20px}}
.ill{{width:100%;aspect-ratio:4/5;object-position:50% 70%;object-fit:cover;border-radius:18px;box-shadow:0 30px 60px rgba(0,0,0,.35)}}
.more{{display:flex;gap:16px}}.more img{{flex:1;min-width:0;aspect-ratio:1;object-fit:cover;object-position:50% 70%;border-radius:14px}}
.iconrow{{display:flex;gap:26px;align-items:center}}
.icon{{width:180px;height:180px;border-radius:40px;outline:1.5px solid {b["line"]};box-shadow:0 20px 40px rgba(0,0,0,.4),inset 0 0 0 1px rgba(255,255,255,.1)}}
.small{{width:76px;height:76px;border-radius:17px}}
</style></head><body>
<section class="info">
  <div class="tag">Direction {d["id"].upper()} · {html.escape(d["kind"])}</div>
  <h1 class="disp">{html.escape(d["name"])}</h1>
  <p class="pitch">{html.escape(d["pitch"])}</p>
  <h4>Palette</h4>{pals}
  <h4>Type</h4>
  <div class="type"><div class="disp s1">Negroni 60</div><small>{html.escape(disp["label"])}</small>
  <div class="ui s2">Stir · 20 sec · Rocks glass</div><small>{html.escape(ui["label"])}</small></div>
  <h4>Texture &amp; light</h4><ul>{rules}</ul>
</section>
<section class="phones">
  <div class="ph"><div class="dev"><img src="../../../artifacts/art-direction/screens/{d["id"]}-browse.png"></div><div class="cap">Browse</div></div>
  <div class="ph"><div class="dev"><img src="../../../artifacts/art-direction/screens/{d["id"]}-detail.png"></div><div class="cap">Recipe detail</div></div>
</section>
<section class="art">
  <img class="ill" src="../assets/{d["id"]}_negroni.jpg">
  <div class="more"><img src="../assets/{d["id"]}_lastword.jpg"><img src="../assets/{d["id"]}_espresso.jpg"></div>
  <div class="cap">Sample illustrations</div>
  <div class="iconrow"><img class="icon" src="../assets/{d["id"]}_icon.jpg"><img class="icon small" src="../assets/{d["id"]}_icon.jpg"><div class="cap">App icon<br>concept</div></div>
</section>
</body></html>"""
    (here / "boards" / f'{d["file"]}.html').write_text(page)
    print("board", d["file"])
