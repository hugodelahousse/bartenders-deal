# Generates kit-a/b/c.html: the material kit per direction (components ↔ Low Light components).
import html
NEG = "../../illustration-style/moodboard/hits/negroni.jpg"
heart = '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4"><path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/></svg>'
mag = '<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4"><circle cx="11" cy="11" r="6.5"/><path d="M16 16l5 5"/></svg>'
glass = '<svg viewBox="0 0 24 24" width="18" height="18" fill="currentColor"><path d="M5 3h14l-1 6a6 6 0 0 1-5 5v5h4v2H7v-2h4v-5a6 6 0 0 1-5-5z"/></svg>'
D = {
 "a": dict(name="A · Bar Top", css="a.css", page='<div class="counter"></div>',
  tagline="A working bar seen from above: oiled walnut counter, a brass foot rail, slate tiles for the drinks, cream enamel keys like an old register, and the recipe as an order chit clipped to the rail.",
  rows=[
   ("Page", "Walnut counter plate", '<div style="height:90px;width:300px;position:relative;border-radius:8px;overflow:hidden"><div class="counter"></div></div>', "One full-screen painted plate (2:3). Lamp pool upper left, wood falls to black at every edge, so it stays Low Light."),
   ("RecipeCard", "Slate tile, 9-slice", f'<div class="slate" style="height:120px;width:200px"><div class="art" style="background:url({NEG}) 50% 62%/120% auto no-repeat"></div><div style="position:absolute;left:4px;bottom:0;font:400 22px NY">Negroni</div></div>', "Matte slate; art composited with <i>lighten</i>, so its black falls into the stone. Chipped edges catch a warm line top-left, cool line bottom-right."),
   ("PrimaryAction", "Ember enamel key", '<span class="key ember" style="height:54px;width:220px;border-width:10px 26px">Start mixing</span>', "The cream key recoloured to ember. Only glow in the app. Pressed: key travels 2 pt down, cast shadow shrinks."),
   ("GlassIconButton", "Round enamel key, brass bezel", f'<div class="knob">{heart}</div>', "Replaces glass. Bezel catches the key light top-left; <i>isOn</i> turns the glyph ember."),
   ("TagChip", "Enamel key: lit / unlit", '<span class="key">Spirit-forward</span> <span class="key dim">Bitter</span>', "Selected = lit cream key; unselected = the same key in shadow (one asset, brightness)."),
   ("SegmentedToggle", "Two keys", '<span class="key" style="height:34px;border-width:7px 14px">ml</span><span class="key dim" style="height:34px;border-width:7px 14px">oz</span>', "Selected key lit and raised, other key pressed into shadow."),
   ("ServingsStepper", "Round keys on the chit", '<div style="display:flex;align-items:center;gap:8px;font:600 15px SF"><div class="knob" style="width:36px;height:36px;font:600 20px SF">−</div>2 drinks<div class="knob" style="width:36px;height:36px;font:600 20px SF">+</div></div>', "Count set in SF on whatever surface it sits on (paper or slate)."),
   ("SearchField", "Slate strip", f'<div class="slate" style="height:44px;width:260px;border-width:10px;border-image-width:10px;display:flex;align-items:center;gap:8px;color:rgba(245,239,230,.6);font:400 16px SF">{mag} Search drinks, spirits, moods</div>', "A thin slate tile; placeholder in cream at 60%."),
   ("Tab bar", "Brass rail + ember key", f'<div style="position:relative;height:66px;width:320px"><div class="rail" style="top:0;left:0;right:0"></div><span class="key ember" style="position:absolute;top:24px;left:6px">{glass}Tonight</span></div>', "The foot rail runs across the screen; the selected tab is the one lit key hanging under it."),
  ]),
 "b": dict(name="B · Menu Book", css="b.css", page='<div class="leather"></div>',
  tagline="The house menu: oxblood leather with gilt tooling around ivory pages set in ink, drinks as tipped-in plates with brass photo corners, leather tabs and a silk ribbon. The one take where content is dark ink on lit paper.",
  rows=[
   ("Page", "Leather cover + ivory page", '<div style="display:flex;gap:8px"><div style="height:90px;width:130px;position:relative;border-radius:4px;overflow:hidden"><div class="leather"></div></div><div class="page" style="height:90px;width:130px;border-width:12px;border-image-width:12px"></div></div>', "Leather is the chrome (dark, falls to black); pages are 9-sliced ivory with a lamp-lit vignette."),
   ("RecipeCard", "Tipped-in plate on a page", f'<div class="page" style="width:210px;padding:4px 6px 2px"><div class="plate" style="height:110px"><div class="art" style="background:url({NEG}) 50% 62%/120% auto no-repeat"></div></div><div style="font:400 22px NY;margin-top:6px">Negroni</div></div>', "Black art window = the art's own black, so the plate needs no scrim. Brass corners are 9-slice corners."),
   ("PrimaryAction", "Ember-dyed leather", '<div class="tab on" style="height:54px;width:220px;border-width:10px 28px;font-size:17px">Start mixing</div>', "The leather tab, dyed ember. Stitching is the edge detail that sells it."),
   ("GlassIconButton", "Leather stud, gilt ring", f'<div class="stud">{heart}</div>', "Cheap: CSS/SwiftUI gradients + a gilt stroke; no bitmap needed."),
   ("TagChip", "Leather index tab", '<span class="tab on">Spirit-forward</span> <span class="tab">Bitter</span>', "Selected tab is ember-dyed; others oxblood with gilt type."),
   ("SegmentedToggle", "Two tabs", '<span class="tab on" style="height:34px">ml</span><span class="tab" style="height:34px">oz</span>', "Same asset as the chip."),
   ("ServingsStepper", "Studs on the page", '<div style="display:flex;align-items:center;gap:8px;font:600 15px SF;color:#2A1A10" class="page" ><div class="stud" style="width:34px;height:34px">−</div>2 drinks<div class="stud" style="width:34px;height:34px">+</div></div>', "Set in ink on the page."),
   ("SearchField", "Blind-debossed leather well", f'<div style="height:44px;width:260px;border-radius:22px;background:url(assets/b1-leather-cover.png) 30% 40%/400px;box-shadow:inset 2px 3px 5px rgba(0,0,0,.7),inset -1px -1px 0 rgba(246,215,154,.25);display:flex;align-items:center;gap:8px;padding:0 14px;color:#D9B97E;font:italic 400 16px NY;filter:brightness(.8)">{mag} Search the menu</div>', "Pressed into the cover: inner shadow bottom-right of the key light, gilt catch-light on the lower lip."),
   ("Tab bar", "Stitched leather band", f'<div style="height:58px;width:320px;border-style:solid;border-width:12px 30px;border-image:url(assets/b3-leather-tab.png) 120 230 fill / 12px 30px stretch;display:flex;align-items:center;gap:30px;color:#D9B97E;font:600 11px SF"><span style="color:var(--ember);display:grid;justify-items:center">{glass}Tonight</span><span>Library</span><span>My Bar</span></div>', "Gilt-stamped icons; selected in ember."),
  ]),
 "c": dict(name="C · Back Bar", css="c.css", page='<div class="backbar"></div>',
  tagline="The cabinet behind the bar: smoked antique mirror, glass shelves on brass brackets, drinks behind bevelled glass doors, bottles with paper labels as navigation, hang tags for filters, brass label frames for state.",
  rows=[
   ("Page", "Smoked-mirror back bar", '<div style="height:90px;width:300px;position:relative;border-radius:8px;overflow:hidden"><div class="backbar" style="background-position:center 45%"></div></div>', "Foxed mirror reflects only warm haze; shelves give a natural vertical rhythm."),
   ("RecipeCard", "Glass-door cabinet", f'<div class="door" style="height:130px;width:210px"><div class="art" style="background:url({NEG}) 50% 60%/100% auto no-repeat"></div><div class="pull"></div><div style="position:absolute;left:2px;bottom:0;font:400 22px NY">Negroni</div></div>', "Frame is 9-slice; the bevel streak is painted, the art sits behind it with <i>lighten</i>. Pull is its own layer so it never stretches."),
   ("PrimaryAction", "Ember glass", '<div style="position:relative;height:54px;width:220px;border-radius:27px;display:grid;place-items:center;font:600 17px SF;color:var(--char);background:linear-gradient(180deg,#FFA45A,#FF7A1A 45%,#D95A08);box-shadow:inset 0 1.5px 0 rgba(255,230,190,.8),inset 0 -2px 4px rgba(90,30,0,.5),0 0 22px rgba(255,122,26,.35)">Start mixing</div>', "Lit amber glass; procedural (gradient + painted highlight), or a shader."),
   ("GlassIconButton", "Cut-glass knob", f'<div class="knob">{heart}</div>', "Facets lit upper left, teal lower right. Glyph sits on the dark centre facet."),
   ("TagChip", "Paper hang tag", '<span class="tag on">Spirit-forward</span> <span class="tag">Bitter</span>', "Selected tag in the light, others in shadow. Eyelet + string is the fixed left cap."),
   ("SegmentedToggle", "Brass label frames", '<span class="frame">ml</span><span class="frame" style="filter:brightness(.55)">oz</span>', "Apothecary drawer labels; selected one lit."),
   ("ServingsStepper", "Knobs + label frame", '<div style="display:flex;align-items:center;gap:6px"><div class="knob" style="width:36px;height:36px;font:600 18px SF">−</div><span class="frame">2 drinks</span><div class="knob" style="width:36px;height:36px;font:600 18px SF">+</div></div>', "The count lives in a brass frame, like a drawer label."),
   ("SearchField", "Long brass frame", f'<span class="frame" style="width:260px;height:44px;justify-content:flex-start;gap:8px;color:rgba(245,239,230,.6);font:400 16px SF">{mag} Search the shelves</span>', "Same frame asset stretched; text on its dark inset."),
   ("Tab bar", "Shelf edge + brass frame", f'<div style="height:62px;width:320px;background:#050403;border-top:1px solid rgba(160,200,190,.25);box-shadow:inset 0 1px 0 rgba(255,180,107,.35);display:flex;align-items:center;gap:30px;padding-left:8px;color:rgba(245,239,230,.6);font:500 10px SF"><span class="frame" style="height:48px;flex-direction:column;font-size:10px">{glass}Tonight</span><span>Library</span><span>My Bar</span></div>', "The bottom shelf's lit glass edge; selected tab framed in brass."),
  ]),
}
for k, d in D.items():
    rows = "".join(f'<div class="row"><div class="l"><div class="c">{c}</div><div class="m">{m}</div></div><div class="v">{v}</div><div class="n">{n}</div></div>' for c, m, v, n in d["rows"])
    open(f"kit-{k}.html", "w").write(f'''<!doctype html><html><head><meta charset="utf-8"><meta name="size" content="760x1120"><link rel="stylesheet" href="base.css"><link rel="stylesheet" href="{d["css"]}">
<style>html,body{{width:760px;height:1120px}} body{{background:#000}} .bg{{position:absolute;inset:0;opacity:.35}}
.wrap{{position:absolute;inset:0;padding:34px 34px}} h1{{font:400 40px NY}} .tl{{font:400 15px/1.45 SF;color:rgba(245,239,230,.72);margin:8px 0 18px;max-width:640px}}
.light{{display:flex;gap:8px;align-items:center;font:600 11px SF;letter-spacing:.12em;text-transform:uppercase;color:var(--tungsten);margin-bottom:10px}}
.row{{display:grid;grid-template-columns:150px 330px 1fr;gap:16px;align-items:center;padding:12px 0;border-top:1px solid rgba(245,239,230,.12)}}
.c{{font:600 13px SF;color:var(--text)}} .m{{font:400 12px SF;color:rgba(245,239,230,.55);margin-top:3px}} .n{{font:400 12.5px/1.4 SF;color:rgba(245,239,230,.7)}} .v{{display:flex;align-items:center;gap:6px;flex-wrap:wrap}}
</style></head><body><div class="bg">{d["page"]}</div><div class="wrap"><h1>{d["name"]} <span style="font:400 22px NY;color:rgba(245,239,230,.5)">material kit</span></h1><div class="tl">{d["tagline"]}</div>
<div class="light">↘ Key light upper left · warm highlight top-left edges · cool teal shadow bottom-right · cast shadow down-right</div>{rows}</div></body></html>''')
print("ok")
