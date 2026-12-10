# Illustration style: painterly-dimensional

Every illustration in Bartenders Deal (the 102 cocktails, bar interiors, bartender characters, empty states, onboarding, App Store art) uses one style: **hand-painted 2D illustration over stylized 3D form**, rendered like oil and gouache, lit like a frame from a mature hand-painted animated film. The inspiration is the painterly-3D look popularized by recent animated series (the team's reference was *Arcane*). **Prompts never name a show, studio or artist.** They describe the technique, which this guide spells out.

The app UI is **C · Low Light** ([art direction](art-direction/README.md)): true black, a tungsten/ember accent, native type and Liquid Glass. Illustrations replace that direction's photo-real drinks. They keep its rules (one warm light, everything falls to black) but are painted, not photographed.

![Approved cocktails](https://gist.githubusercontent.com/hugodelahousse/fffa3efb3d8f8fe2d740788bde803062/raw/9f58222d93b0196f7f0b6f390bc704417292c960/13-moodboard-cocktails.jpg)

- **Source of truth:** the full spec in [`illustration-style/spec.md`](illustration-style/spec.md) (from [#13](https://github.com/hugodelahousse/bartenders-deal/issues/13)). This page adapts it to the app.
- **Prompts:** [`illustration-style/prompts/`](illustration-style/prompts/). Those files are canonical. The copies below are for copy-paste.
- **Moodboard:** [`illustration-style/moodboard/`](illustration-style/moodboard/), with approved hits and annotated misses ([below](#moodboard)).
- **Review checklist:** [at the end](#review-checklist). Every new illustration asset gets checked against it.

## The style in six rules

1. **A painting of a sculpture, not a filtered render.** Forms are simplified, slightly angular 3D volumes, blocked in as a few large, calm planes of color. Brush marks gather where planes turn and on focal details. Big shadow areas stay quiet.
2. **Economy over texture.** The #1 failure is a uniform layer of small dabs, square mosaic strokes or palette-knife marks over everything. That reads as a paint filter (see [misses](#misses)).
3. **One warm light, cool shadows.** One tungsten-amber key from the **upper left**: ember `#FF7A1A` in the hottest light, tungsten `#FFB46B` in the highlights. A cool, desaturated teal / blue-gray fill on the shadow side of every form, plus a thin warm rim.
4. **Everything falls to black.** Backgrounds are a dark painted void that reaches near-black (`#0A0806`) or pure black at **every** edge, the bottom included. That lets art sit on the true-black UI with no visible frame.
5. **Muted palette, one accent.** Charcoal, umber, ochre, aged brass, faded burgundy, dusty teal, aged ivory. The drink's own color is the only saturated thing in the frame.
6. **Lost-and-found edges.** Crisp only on the lit rim, the garnish and other focal edges. Elsewhere contours dissolve into shadow. Never outlines.

### Palette anchors

| Role | Color | Notes |
|---|---|---|
| Hottest light (key core, rim on glass) | Ember `#FF7A1A` | Same as the UI's primary accent. |
| Highlights, lamp glow | Tungsten `#FFB46B`, aged ivory `#EADBC8` | Highlights are never neutral white. |
| Background, frame edges | `#000000` → `#0A0806` | Must melt into the app's black. |
| Shadow fill | Dusty teal `#2F4A4E`, blue-gray `#4A5560`, muted violet `#3D3346` | Visible on every shadow side. |
| Materials | Burnt umber `#4A2E1E` (wood), aged brass `#A8823F`, copper `#9C5A33`, faded burgundy `#6E2A2E` (leather) | Desaturated, several hues per surface. |
| Accent | The drink | Campari red, chartreuse, lime, crema… One per frame. |

The hex values are anchors to aim for, not swatches the model will hit exactly. Judge them by eye against the moodboard.

## Asset types and framing

| Asset | Generate at | Use | Composition |
|---|---|---|---|
| **Cocktail** (master) | 2:3 portrait, 1024×1536 | Recipe hero, full-bleed behind the title | Glass centered, upper ~20% empty, lit pool under the base fading to black. Template below. |
| Cocktail → browse card, thumbnail | 1:1 crop of the master: full width, top edge at **22%** of the height (1024×1024 at y=338) | Grid cards, featured cards, lists, search, widgets | Wide cards: place the 1:1 crop centered on black. The art's edges are already black, so no seam shows. Don't crop tighter: tall garnishes (Collins, flute) get cut. |
| **Bar interior** | 3:2 landscape, 1536×1024 | Section headers, onboarding, "My Bar" | Foreground counter darkest and sharpest, lamp pool slightly left of center, background dissolving into haze. All edges fall to black. |
| **Bartender character** | 4:5 portrait, 1122×1402 | Onboarding, about, tips | Waist-up, three-quarter view, mid-gesture with the work. Face is the most finished area. |
| Empty state *(not yet validated)* | 1:1, 1024×1024 | "No favorites yet", "No results" | One small object (an empty coupe, a jigger, a folded bar towel) at ~35% of the frame width, lots of black. |
| Onboarding / App Store *(not yet validated)* | 2:3 or 9:19.5 | Full-screen scenes | Same as interior or character, with the upper and lower thirds kept dark for text. |

![Framing](https://gist.githubusercontent.com/hugodelahousse/fffa3efb3d8f8fe2d740788bde803062/raw/9f58222d93b0196f7f0b6f390bc704417292c960/13-framing.jpg)

*Left: the 2:3 master, with the area the subject actually lands in (15–85% of the width, 24–84% of the height) and the 1:1 card crop. Right: the 1:1 card, a wide card (the 1:1 on black) and a thumbnail.*

> **Framing calibration.** The cocktail template asks for a box of 35–75% of the height and a base at 75%. The model consistently overshoots, to about 24–84% with the base at about 82%, and that is the zone the 1:1 crop is designed around. When the prompt asked for 24–84% directly, subjects grew to 17–86% and no longer fit a square crop. Keep the template's numbers as they are.

## How to generate

Images are made with Codex image generation (`codex` CLI), driven by two scripts in [`illustration-style/`](illustration-style/):

```bash
cd docs/illustration-style
# 1. Fill the cocktail template: drink, glass, liquid, ice, garnish
./fill-cocktail.sh "Negroni" "heavy faceted rocks glass" \
  "deep translucent Campari-red liquid" "one large clear square ice cube" \
  "a wide twisted orange peel" > /tmp/negroni.txt
# 2. Generate: prompts/master.txt + the subject prompt → one JPEG (~1 min, safe to run several in parallel)
./generate.sh out/negroni.jpg /tmp/negroni.txt
# Other subjects use their own subject prompt
./generate.sh out/bar.jpg prompts/interior.txt
# Tools with a prompt limit: use the short master instead
MASTER=prompts/master-short.txt ./generate.sh out/negroni.jpg /tmp/negroni.txt
```

- `generate.sh` runs `codex exec -m gpt-5.6-sol` (override with `CODEX_MODEL`). The account's default Codex model rejects image generation. A log is written next to each output.
- The prompt is the **master prompt + one subject prompt**, always in that order. Don't edit the master per image: put the specifics in the subject slots.
- Generate two candidates per drink, pick the better one against the [checklist](#review-checklist), and re-roll the rest.
- Other tools (Midjourney, an image model in another app, a human illustrator) take the same text: paste the master prompt, then the subject prompt.

## Cocktail prompt template

[`prompts/cocktail.txt`](illustration-style/prompts/cocktail.txt) has five slots:

| Slot | What to write | Example (Negroni) |
|---|---|---|
| `{DRINK}` | The recipe's `name` | `Negroni` |
| `{GLASS}` | The phrase for the recipe's `glass` from the table below | `heavy faceted rocks glass` |
| `{LIQUID}` | Color + clarity (clear / hazy / cloudy / opaque / creamy) + surface (bubbles, foam, crema, layers). Not in the data; author it per drink. | `deep translucent Campari-red liquid` |
| `{ICE}` | The phrase for the recipe's `ice` from the table below; it can be made specific (a big cube for stirred rocks drinks) | `one large clear square ice cube` |
| `{GARNISH}` | The ingredients with `garnish: true`, described visually; if none, `nothing (no garnish)` | `a wide twisted orange peel` |

### IBA glass types

From `Packages/RecipeKit/Sources/RecipeKit/Resources/iba-cocktails.json` (102 recipes). The phrase is what goes into `{GLASS}`; it is how the glass was described for the moodboard hits.

| `glass` | Drinks | Examples | `{GLASS}` phrase |
|---|---|---|---|
| `cocktail` | 44 | Alexander, Aviation, Daiquiri, Margarita, Espresso Martini | `stemmed coupe glass` (default). Use `V-shaped stemmed martini glass` only where the drink is iconic in one (Dry Martini, Vesper, Cosmopolitan); the Margarita used `stemmed cocktail glass with a wide, shallow bowl`. |
| `rocks` | 19 | Americano, Negroni, Black Russian, Bramble | `heavy faceted rocks glass` |
| `highball` | 17 | Cuba Libre, Dark 'N' Stormy, John Collins, Paloma | `tall straight highball glass` |
| `flute` | 4 | Bellini, French 75, Mimosa | `tall, slender champagne flute` |
| `doubleRocks` | 3 | Caipirinha, Fernandito, Mai Tai | `wide, heavy double rocks glass` |
| `copo` | 3 | Don's Special Daiquiri, Three Dots and a Dash | `footed copo glass with a tall tulip-shaped bowl` |
| `goblet` | 3 | Pisco Punch, Pisco Sour, Whiskey Sour | `short-stemmed goblet with a rounded bowl` |
| `wine` | 2 | Kir, Spritz | `stemmed wine glass with a round bowl` |
| `julepCup` | 2 | Mint Julep, Sherry Cobbler | `polished, slightly tarnished silver julep cup (not frosted): a smooth cylinder painted in three or four long vertical bands of reflected warm light and cool blue-gray shadow` (see the [julep miss](#misses)) |
| `hurricane` | 2 | Piña Colada, Singapore Sling | `curvy footed hurricane glass` |
| `tiki` | 1 | IBA Tiki | `carved dark-glazed ceramic tiki mug with a stylized carved face` |
| `copperMug` | 1 | Moscow Mule | `hammered copper mug` |
| `irishCoffee` | 1 | Irish Coffee | `stemmed, heat-proof Irish coffee glass with a handle` |
| `clayCup` | 0 | none yet | `unglazed terracotta clay cup` |

Untested so far: `doubleRocks`, `copo`, `goblet`, `wine`, `irishCoffee`, `clayCup`. The hurricane worked in a framing test (Piña Colada). Check the first drink of each untested type before batching the rest.

### Ice

| `ice` | Count | `{ICE}` phrase |
|---|---|---|
| `none` | 57 | `no ice (served up)` |
| `cubes` | 32 | `cubed ice`; stirred rocks drinks: `one large clear square ice cube`; highballs: `a column of cubed ice` |
| `crushed` | 6 | `a mound of crushed ice rising above the rim` |
| `cracked` | 5 | `cracked, irregular chunks of ice` |
| `pebble` | 2 | `pebble ice heaped above the rim` |

### Liquid and garnish tips

- Ice and liquid are painted as faceted planes, so describe **color and clarity**, not physics: "pale, slightly cloudy lime-straw", "near-black espresso topped with a thick tan crema", "creamy, opaque pale yellow".
- Keep garnishes to one or two items, described as shapes: "a thin lime wheel on the rim", "three coffee beans floating on the crema", "a big bouquet of mint sprigs".
- Opaque vessels (mugs, julep cups, tiki): say the liquid is "mostly hidden" and let the ice and garnish carry the drink.
- No bottles, tools, hands or second glass in cocktail art. The template already says so.

## Moodboard

Every image below was generated with the prompts in this guide (the exact subject prompts are in [`moodboard/prompts/`](illustration-style/moodboard/prompts/)). They were picked because they agree with **each other**: same light direction, same scale, same paint handling, same fall-off. A new asset should look like it belongs in this grid.

### Hits

| | | | |
|---|---|---|---|
| ![Negroni](illustration-style/moodboard/hits/negroni.jpg) | ![Daiquiri](illustration-style/moodboard/hits/daiquiri.jpg) | ![Collins](illustration-style/moodboard/hits/collins.jpg) | ![Tiki](illustration-style/moodboard/hits/tiki.jpg) |
| **Negroni**, rocks. The reference image: big calm planes in the liquid and ice, teal in the glass base, a crisp rim highlight. | **Daiquiri**, coupe. Hazy liquid as one glowing mass; the stem dissolves into shadow. | **Collins** (highball test). Bubbles and ice are painted shapes, not physics. | **IBA Tiki**, tiki mug. Glazed ceramic in warm/cool planes; garnish kept to three items. |
| ![Moscow Mule](illustration-style/moodboard/hits/mule.jpg) | ![Espresso Martini](illustration-style/moodboard/hits/espresso.jpg) | ![Margarita](illustration-style/moodboard/hits/margarita.jpg) | ![French 75](illustration-style/moodboard/hits/french75.jpg) |
| **Moscow Mule**, copper mug. Hammered copper as facets, which is the one place where many small planes are right. | **Espresso Martini**, coupe. An opaque drink still reads through the crema's warm top plane. | **Margarita**, wide cocktail glass. The salt rim is a broken line of ivory strokes. | **French 75**, flute. Tall and slender, so it uses less of the box; the card crop still fits. |
| ![Mint Julep](illustration-style/moodboard/hits/mint-julep.jpg) | ![Negroni, short prompt](illustration-style/moodboard/hits/negroni-short-prompt.jpg) | ![Aviation, short prompt](illustration-style/moodboard/hits/aviation-short-prompt.jpg) | |
| **Mint Julep**, julep cup. Polished silver in long vertical bands (the fix for the [frosted miss](#misses)). | **Negroni**, short master prompt. Close to the full prompt; fine for tools with a prompt limit. | **Aviation**, short master prompt. A cool drink still gets the warm key and the black fall-off. | |

| | |
|---|---|
| ![Bar interior](illustration-style/moodboard/hits/bar-interior.jpg) | ![Bartender](illustration-style/moodboard/hits/bartender.jpg) |
| **Bar interior** (3:2). Atmospheric perspective: dark detailed foreground, lamp pool, the back bar dissolving into teal haze. Art Deco only in the moldings. | **Bartender** (4:5). Sculpted planar face, expressive hands, the face most finished and the clothes broader. |

### Misses

| | | | |
|---|---|---|---|
| ![Negroni, filter look](illustration-style/moodboard/misses/negroni-filter.jpg) | ![Mint Julep, dabs](illustration-style/moodboard/misses/julep-dabs.jpg) | ![Bartender, mosaic](illustration-style/moodboard/misses/bartender-mosaic.jpg) | ![Bartender, wound](illustration-style/moodboard/misses/bartender-wound.jpg) |
| **Paint filter.** First prompt version: the same short palette-knife dabs on glass, liquid, wood and background, so it reads as a photo run through a filter. The lit floor runs almost to the bottom edge, and the shadows have no cool fill. *Fixed by* the BRUSHWORK paragraph (few large planes, marks only where planes turn), a visible teal fill, and fall-off at the bottom edge. | **Camouflage metal.** "Frosted silver julep cup" turns into blotchy patches that read as camo or stone, and adding "paint the frost as broad planes" didn't help. *Fixed by* describing polished, unfrosted silver in long vertical bands (now the `julepCup` phrase). | **Mosaic texture.** The whole figure is built from square brush stamps, like a pixel filter. The expression and anatomy are fine; the paint handling is not. *Fixed by* the figure-specific PAINT HANDLING paragraph (long, fluid strokes on designed planes) and "no square brush stamps". | **Unwanted story.** Same prompt with "a small scar on her chin": it rendered as a fresh, bleeding cut. Otherwise on-style. *Lesson:* skin marks need to be explicitly old and pale ("a faint, healed white scar"), or left out. |

## Prompts

### Master prompt (full)

Paste this first, then a subject prompt. Canonical file: [`prompts/master.txt`](illustration-style/prompts/master.txt).

```text
STYLE. Hand-painted dimensional illustration: a hybrid of hand-painted 2D illustration and stylized 3D form, rendered with the layered color of oil paint and the opaque, angular mark-making of gouache, like a frame from a mature, hand-painted animated feature film. It must read as a dimensional painting, never as a photo or a conventional 3D render with a painterly filter added afterward.

FORM. Believable volume, perspective and weight, with geometry deliberately simplified into sculptural, slightly angular, asymmetric forms. Nothing mathematically perfect: rims, stems and edges have tiny hand-made irregularities.

BRUSHWORK. Economy over texture. Forms are laid in as a few large, confident, nearly flat planes of color, the way a concept painter blocks in a sculpted 3D form; within each plane the paint is calm. Brush marks show mainly where planes meet, along the light-to-shadow turn, and on focal details, where smaller, deliberate, directional strokes follow the form. Adjacent planes differ subtly in hue, temperature and value, with some boundaries left visibly hard. Restrained dry-brush and broken color at a few edges; imperfect stroke endings. Large shadow areas are broad and quiet, nearly unbroken. NEVER cover the image with a uniform pattern of small dabs, square mosaic strokes or palette-knife marks: that reads as a paint filter, the opposite of this style.

SHADING. Volume is built from organized planes of color and value (light, halftone, core shadow, reflected light, occlusion), not smooth gradients. Some transitions stay angular and faceted, others soften where the form curves. Never low-poly, never cel-shaded. Shadows carry color: muted violet, cool blue, olive, reddish brown, desaturated teal. Highlights are warm ivory, pale ochre or muted peach, never neutral white.

EDGES. Lost-and-found edges: crisp, angular edges only on focal details (the lit rim of a glass, a garnish, eyes and hands, a lit silhouette), softer edges elsewhere, and some contours dissolving fully into shadow. No continuous outlines; boundaries come from value, color temperature and brush direction. Any dark line is thin, broken and hand-painted.

MATERIALS. Each material has its own painted vocabulary. Glass: transparent but painted, a few bold simplified reflections and refraction shapes laid in as brush strokes, the rim caught by one sharp warm highlight; no ray-traced caustics, no photographic condensation. Liquid: a rich, glowing mass of color with internal temperature shifts (deeper and cooler at the bottom, warm and luminous where the key light passes through). Ice: chunky, faceted planes of pale teal, ivory and gray-violet with one crisp edge highlight. Citrus and herbs: a few confident, juicy strokes with clear plane changes. Wood: broad directional grain marks, worn edges. Metal: tarnished brass and copper with sharp but simplified painted reflections, never mirror chrome. Leather: dark, layered, creased and handled. Fabric: broad structural folds, muted variation. Skin: matte, painted from warm and cool patches (peach, ochre, dusty rose, olive, blue-gray) laid with broad, fluid, semi-opaque strokes that wrap the planes of the face, smaller controlled strokes only around eyes, lips and knuckles; never plastic, never pores. Hair: a sculptural mass of ribbon-like locks with long directional strokes, not strands. Fabric: long strokes that follow the folds.

LIGHT. Cinematic, low-key chiaroscuro from one motivated source: a warm tungsten-amber key light from the upper left (glowing ember orange to honey), creating pools of light and large shadow masses. A cool, desaturated teal / blue-gray fill is clearly visible in the shadow side of every form and in reflected light, so warm and cool sit side by side on each object. A thin warm rim light separates the subject from the dark. Parts of the scene fall into obscurity. A touch of atmospheric haze only where it adds depth. No bloom, no HDR look, no flat ambient light, no neon.

COLOR. A restricted, desaturated palette: charcoal, warm near-black, burnt umber, ochre, aged brass, faded burgundy, slate and dusty teal, aged ivory. The subject's own color (the drink) is the one saturated accent; everything else stays low-to-medium saturation. Every surface holds several related hues. Pure black only in the outer background, never inside the subject.

BACKGROUND. The background is a dark painted void that falls off to near-black (#0A0806 to pure black) at every edge of the frame, including the bottom edge (any table surface fades to black before it reaches the frame edge), so the image melts into a true-black app screen. No visible wall, horizon or room behind cocktail subjects; at most a soft warm glow behind the glass and loose, impressionistic hints of a bar in deep shadow.

COMPOSITION. Composed like an art-directed film frame: strong silhouette, deliberate negative space, a clear hierarchy of value, edge sharpness, saturation and detail around the focal point, with secondary areas simplified into broad strokes and atmosphere.

NEVER. No photorealism, photographic textures, bokeh or lens effects, glossy CGI, video-game rendering, smooth airbrushed gradients, cel shading, low-poly, black outlines, vector art, anime, manga or rounded mascot/toy-like design, doll proportions, plastic or porcelain surfaces, excessive sharpening, bloom, neon, oversaturation, uniform texture, canvas overlays, procedural-looking materials, perfect symmetry, micro-detail everywhere, heavy impasto, or muddy undefined rendering. No text, letters, labels, logos or watermarks.
```

### Master prompt (short)

For tools with a prompt limit (~180 words). Canonical file: [`prompts/master-short.txt`](illustration-style/prompts/master-short.txt). It holds up for cocktails ([hits](#hits)); use the full version for characters and interiors.

```text
Hand-painted dimensional illustration: a stylized, sculptural 3D form built entirely through painterly decisions, oil and gouache over simplified angular planes, like a frame from a mature hand-painted animated feature film. Not a photo, not a 3D render with a paint filter. Volume is built from distinct planes of color and value, some faceted, some softened; visible directional brushstrokes follow the form; adjacent strokes shift in hue and temperature; occasional dry-brush and broken color. Lost-and-found edges: crisp only where it matters (rim highlight, garnish, focal edge), other contours dissolve into shadow; no outlines. Low-key chiaroscuro: one warm amber-ember key light from the upper left, a cool desaturated teal / blue-gray fill visible on the shadow side; the background is a dark void that falls off to pure black (#000000) at every edge of the frame, bottom edge included. Restrained, desaturated palette (charcoal, umber, ochre, aged brass, faded burgundy, dusty teal) with the subject's own color as the one saturated accent. Shadows never pure black inside the subject, highlights never pure white. No text, no logos, no photorealism, no glossy CGI, no bokeh, no neon, no cartoon or vector look, no cel shading, no low-poly, no canvas-texture overlay, no heavy impasto.
```

### Subject: cocktail (parameterized)

```text
SUBJECT. A single {DRINK} cocktail in a {GLASS}, filled with {LIQUID}, {ICE}, garnished with {GARNISH}. The glass stands on a dark, worn walnut bar top seen only as a small, soft pool of warm light around the base that fades to black well before the bottom edge of the frame. No bottles, no tools, no hands, no people, no second glass.

FRAMING. Portrait 2:3. Camera at a slightly elevated eye level, about 15 degrees above the rim, 50mm-like perspective, no wide-angle distortion. The glass is centered horizontally. Scale is fixed across the whole series: the glass with its garnish fits inside a box from 20% to 80% of the frame width and from 35% to 75% of the frame height, as large as it can be inside that box; the base of the glass sits at about 75% of the frame height. The top third of the frame is empty dark background (for app controls and the title). Keep the glass, garnish and rim fully in frame with generous dark margins on both sides.
```

### Subject: bar interior

```text
SUBJECT. The interior of a small, intimate late-night cocktail bar, seen from a seat at the end of the bar counter. A long, worn walnut counter with a brass foot rail recedes into the room; a back bar of shelves with unlabeled bottles catches warm light; a single low pendant lamp with a brass shade pools amber light on the counter; leather stools; plaster walls with Art Deco geometric moldings fading into shadow. Empty of people. A few lived-in details: a folded bar towel, a jigger, a half-burnt candle.

FRAMING. Landscape 3:2. Strong foreground (the near end of the counter, darkest and most detailed), middle ground (the lamp pool and back bar), background dissolving into atmospheric haze and darkness, painted impressionistically. All four edges fall off to near-black. The lamp pool is slightly left of center.
```

### Subject: bartender character

Change the person (age, build, hair, clothes, gesture) and keep the FRAMING and PAINT HANDLING paragraphs.

```text
SUBJECT. A bartender in their forties behind a dark bar, waist-up, mid-gesture: carefully holding a strainer over a coupe glass while pouring, eyes lowered on the work, a quiet, focused expression. Angular, sculpted face with defined cheekbones, a slightly crooked nose, a short salt-and-pepper beard, natural asymmetry, under-eye shadows. Rolled-up white shirt sleeves, a dark leather apron, a waistcoat with a small aged brass pin. Hands are anatomical and expressive, with visible knuckles and tendons.

FRAMING. Portrait 4:5. Three-quarter view from slightly below eye level. The warm key light from the upper left sculpts the face and hands; the far side of the face falls into teal-violet shadow; a thin warm rim on the shoulder. The background is a dark, out-of-focus back bar suggested in a few broad strokes. Leave a dark margin all around: the figure, arms, shaker and glass stay inside the frame, and the arms and shoulders fade into shadow before they reach the left and right edges, so every edge of the frame falls off to near-black.

PAINT HANDLING ON THE FIGURE. The figure reads as a stylized, sculpted 3D character whose surfaces were hand-painted: clean, designed planes on the face and hands, each plane painted with a few long, fluid strokes. The face is the most finished area, the clothing is broader, the background is barely suggested. No blocky or square brush marks, no mosaic, no stippled texture anywhere.
```

## Review checklist

Every new illustration is checked against this list, which is the spec's negative constraints turned into yes/no questions. Any **no** means re-roll or fix the prompt.

**Automated**

- [ ] `docs/illustration-style/check-edges.sh <image>` passes: every edge band averages ≤ 20/255, so the art melts into the black UI.
- [ ] Cocktails: the 1:1 card crop (full width, top at 22%) keeps the whole glass and garnish.

**By eye, next to the moodboard**

- [ ] It reads as a **painting of a sculpted form**: large calm planes, with brush marks where planes turn and on focal details. No uniform dabs, mosaic, palette-knife texture, canvas overlay, speckle or grain.
- [ ] It is **not photo-real**: no photographic condensation, ray-traced caustics, bokeh, lens flare, pores or glossy CGI.
- [ ] It is **not cartoon or flat**: no outlines, cel shading, vector look, low-poly facets, anime/mascot proportions or perfect symmetry.
- [ ] **One warm key from the upper left**, a **cool teal / blue-gray fill** visible on shadow sides, and a thin warm rim. No neon, bloom or HDR glow.
- [ ] **Palette**: muted everywhere except one accent (the drink). Shadows inside the subject are colored, not black; highlights are warm, not white.
- [ ] **Edges**: crisp only on focal edges (lit rim, garnish, eyes, hands); others are lost in shadow.
- [ ] **Cocktails**: one glass, centered, at the series scale; correct glass type, liquid color, ice and garnish for the recipe; no bottles, tools, hands, text or labels.
- [ ] **Characters**: believable anatomy, expressive hands, restrained expression; skin matte and painted, never plastic; nothing unintended (wounds, extra fingers).
- [ ] **No text, letters, labels, logos or watermarks** anywhere, including on bottles in the background.
- [ ] It sits in the [moodboard grid](#hits) without standing out.
