# Skeuomorphic painterly UI: three surface directions

Exploration for [#22](https://github.com/hugodelahousse/bartenders-deal/issues/22). The painterly-dimensional style ([#13](../illustration-style.md)) applied to the **UI itself**: the surfaces you touch are painted objects lit by the same upper-left tungsten key as the cocktail art. Each take keeps what Low Light ([#5](../art-direction/README.md)) got right: a dark, warm page that falls to black, one ember accent for the primary action, and real system type (New York for names and numbers, SF for everything you operate).

![The three takes side by side](compare.jpg)

| | A · Bar Top | B · Menu Book | C · Back Bar |
|---|---|---|---|
| The fiction | The counter, seen from above | The house menu, in your hands | The cabinet behind the bar |
| Page | Oiled walnut | Oxblood leather around ivory pages | Smoked antique mirror and glass shelves |
| Content sits on | Slate tiles; the recipe is an order chit clipped to the brass rail | Paper, set in ink; drinks are tipped-in plates | Behind bevelled glass doors; ingredients are bottles on a shelf |
| Text on | Dark stone + cream paper | Lit paper (dark ink) | Dark glass |
| Feels | Tactile, working, a little loud | Literary, calm, the most "printed" | Deep, collectible, the most distinctive |

All type in these mockups is real (HTML over the painted bitmaps → PNG at iPhone 17 Pro size). The image model only painted surfaces, never letters.

## A · Bar Top

| Browse | Recipe | Material kit |
|---|---|---|
| ![](a-browse.jpg) | ![](a-detail.jpg) | ![](kit-a.jpg) |

**Material kit**

| Low Light component | Bar Top material | Light |
|---|---|---|
| Page | Walnut counter plate (one full-screen bitmap) | Lamp pool upper left, falls to black at every edge |
| `RecipeCard` | Slate tile, 9-slice; art composited with *lighten* so its black becomes stone | Chipped edge: warm line top-left, cool line bottom-right, cast shadow down-right |
| `PrimaryActionStyle` | Ember enamel key (the cream key recoloured) | The one glow; pressed = key travels 2 pt down-right |
| `GlassIconButton` | Round cream enamel key in a brass bezel | Bezel highlight top-left |
| `TagChip` / `ChipBar` | Enamel keys: lit when selected, in shadow when not | Same bitmap, brightness only |
| `SegmentedToggle` | Two keys | Selected raised and lit, other pressed into shadow |
| `ServingsStepper` | Round keys around an SF count | |
| `SearchField` | Thin slate strip | |
| Tab bar | The brass foot rail across the bottom; the selected tab is the lit ember key under it | Rail: long horizontal highlight bands |
| Recipe body | Paper order chit with a bulldog clip | Paper warm top-left, cooler in the curl |

## B · Menu Book

| Browse | Recipe | Material kit |
|---|---|---|
| ![](b-browse.jpg) | ![](b-detail.jpg) | ![](kit-b.jpg) |

**Material kit**

| Low Light component | Menu Book material | Light |
|---|---|---|
| Page | Leather cover (chrome) around 9-sliced ivory pages (content) | Leather darkened to fall to black; page has a lamp-lit vignette |
| `RecipeCard` | Tipped-in plate: black window with brass photo corners on the page | The art's black *is* the plate, so no scrim is needed |
| `PrimaryActionStyle` | Ember-dyed stitched leather | Stitching catches the light along the top edge |
| `GlassIconButton` | Leather stud with a gilt ring (procedural, no bitmap) | |
| `TagChip` | Leather index tab; selected is ember-dyed | |
| `SegmentedToggle` | Two tabs (same asset) | |
| `ServingsStepper` | Studs on the page, count set in ink | |
| `SearchField` | Blind-debossed well in the leather | Inner shadow bottom-right, gilt catch-light on the lower lip |
| Tab bar | Stitched leather band, gilt-stamped icons, selected in ember | |
| Favorite | Silk ribbon bookmark | |
| `IngredientRow` | Menu line with dotted leaders: `Gin ........ 60 ml` | |

B is the one take where content is **dark ink on lit paper**. That's very legible (ink on the page's lit centre is ≈8:1), but it's also a real step away from "everything falls to black". The page has to carry its own vignette so it doesn't glare at night.

## C · Back Bar

| Browse | Recipe | Material kit |
|---|---|---|
| ![](c-browse.jpg) | ![](c-detail.jpg) | ![](kit-c.jpg) |

**Material kit**

| Low Light component | Back Bar material | Light |
|---|---|---|
| Page | Smoked antique mirror with glass shelves | Mirror reflects only warm haze; shelves give a vertical rhythm |
| `RecipeCard` | Glass-fronted cabinet door: 9-slice ebony/brass frame, art seen through the glass (*lighten*), painted bevel streak on top, brass pull as its own layer | Streak and bevel highlight top-left, teal bevel bottom-right |
| `PrimaryActionStyle` | Ember glass (procedural gradient + painted highlight) | |
| `GlassIconButton` | Cut-glass cabinet knob | Facets warm upper left, teal lower right |
| `TagChip` | Paper hang tag with eyelet and string | Selected tag in the light, others in shadow |
| `SegmentedToggle` | Brass apothecary label frames | Selected frame lit |
| `ServingsStepper` | Glass knobs around a brass label frame | |
| `SearchField` | Long brass label frame | |
| Tab bar | The bottom shelf's lit glass edge; selected tab in a brass frame | |
| Browse by spirit / ingredients | **Bottles on a shelf with real-type labels.** On the recipe, the bottles you need are lit and the rest fall into shadow ("Take down · 3 bottles") | |

## Feasibility in SwiftUI

The same techniques apply to all three, so most of this is shared.

**Painted textures as resizable assets.** Two slicing strategies, and the prototype shows when you need which:

- **9-slice** (`Image.resizable(capInsets:)`) for frames whose border has a fixed width: the cabinet door, the slate tile, the page. Works as is.
- **3-slice with uniformly scaled caps** for capsule controls whose ends hold painted detail (the tag's eyelet, the frame's rivets, the enamel key's rounded ends). The caps scale with the control's height and only the middle stretches. A plain 9-slice keeps the caps at a fixed size and stretches them vertically as Dynamic Type grows. See the last row of `gallery-skeuo-controls`.
- Anything that must not stretch at all (the door's pull, a knob) is its own layer.
- Bitmaps are exported at @3x for the slice sizes they're used at (`prototype-assets.sh`); the whole Back Bar kit is ~600 KB on disk.

**Layered painted images vs. Metal shaders.** Layered bitmaps for everything. The light is painted in, which is the point (a shader would make it look rendered). Recolouring one painted asset covers states (selected/unselected, the ember variant) with `.brightness`/`.saturation`, so there's one bitmap per material. Shaders are worth it in only two places, both optional: a subtle specular sweep on glass/brass tied to device tilt (`.layerEffect`, off with Reduce Motion) and the "pressed" depth on keys. Neither is needed to ship.

**Light consistency.** The key light is baked into every bitmap, so nothing may be flipped, rotated or mirrored (including for RTL: mirror the layout, not the assets). Cast shadows are drawn in code: one `Theme` token (down-right, 2–9 pt by elevation) instead of Low Light's "UI barely casts shadows".

**Dynamic Type and screen sizes.** Cards already grow with their text (`RecipeCard` logic carries over unchanged; only the background changes). Controls grow with `@ScaledMetric` height, and 3-slice caps keep their shape. At accessibility sizes, neighbouring controls must stack rather than truncate (the prototype uses `ViewThatFits`). Full-screen plates (`scaledToFill`) cover every iPhone. C's bottle shelf and A's rail are the only width-sensitive pieces: the shelf scrolls horizontally on small phones.

**Accessibility.** Text is never on raw texture: on dark materials it gets the existing `legibilityScrim`; on paper it's ink (≈8:1 on the lit tag or page). Unselected states are darkened, not faded, and only a little: the prototype's first pass darkened the unselected tag to 3.4:1, so it's now capped at ≈5.3:1 and selection also gets weight and light, not only brightness. Primary actions keep ember + char text (as Low Light). B's ember leather is the weakest pairing and needs a lighter dye. Reduce Motion: pressed states darken instead of moving; no parallax. Reduce Transparency is moot: nothing is translucent. Increase Contrast: drop the shading on unselected controls and outline the selected one.

**Performance.** Decoded texture memory is small: a full-screen plate at @3x is 1206×1808×4 ≈ 8.7 MB, one per screen; the door frame is 1.2 MB, shared by every card; control slices are kilobytes. The one cost to watch is **compositing**: C's art-behind-glass uses `.blendMode(.lighten)` inside a `compositingGroup`, which renders each card offscreen. Fine for a handful of cards; for a 100-card grid, bake the door + art into one image per drink at build time (or once at first launch) so scrolling is plain image draws. Not measured yet with `scripts/perf`, because the prototype isn't on the Home scroll path; that measurement belongs to the re-skin issue.

**Testing.** Painted surfaces snapshot exactly like any image. Liquid Glass doesn't render under XCTest at all (that's why `GlassRendering.isFlat` exists), so going painted *improves* snapshot coverage.

### Carrying each take into 3D (#24)

The light rig is the bridge: one warm key from the upper left, cool teal fill, warm rim. Rebuilding that in RealityKit (a directional light + an image-based fill tinted teal, with shaders that posterize to planes) gives a 3D scene that sits in the same world as the 2D UI.

- **A · Bar Top** is the most direct: the counter *is* the stage for mixing. The walnut, slate and brass bitmaps become unlit/painted RealityKit textures on simple meshes; the camera looks down at the same counter the UI shows, so the UI → 3D transition can be a camera tilt.
- **B · Menu Book** carries least: a book is a 2D object. 3D would be a separate scene (a page "opens" into the bar), so the UI and the 3D world share palette and light but not geometry.
- **C · Back Bar** carries well: the cabinet is a shallow 3D set (shelves, doors, bottles) that maps 1:1 to a RealityKit scene. Opening a door to start mixing, taking bottles down from the shelf, is the same object in both. Painted materials (mirror, ebony, brass, glass) can be reused as textures.

### C and the bottle catalog (#23)

C's navigation *is* bottles, so it should be built on #23's catalog rather than on the painted shelf used in these mockups:

- Each catalog bottle is drawn standing on a shared shelf component (glass shelf + brass brackets, 9-sliced horizontally). Labels stay **real type set by the app** over a blank label area the catalog defines per bottle (label rect + label paper colour). The catalog art must therefore ship with **blank labels** plus that metadata.
- Same light as here: key upper left, so bottles placed side by side agree.
- "By the bottle" on Browse = spirit categories, each shown by a representative catalog bottle; the recipe shows the recipe's own ingredients as bottles, dimming the ones not used (or, with My Bar, the ones you don't own).

## Liquid Glass: keep or replace?

**Replace it in content and in-app controls; keep it where the system owns the surface.**

- **Replace:** chips, segmented controls, steppers, search field, icon buttons, cards, the bottom CTA bar. Refractive system glass over painted walnut or leather reads as two worlds glued together, and it can't carry the key light.
- **Keep:** sheets, menus, context menus, alerts, the keyboard, share sheets. They're system chrome; repainting them fights the OS and loses behaviour for little gain. Tint them ember sparingly and they sit fine over a dark painted page.
- **Tab bar:** keep the **system** `TabView` (Liquid Glass) for the first re-skin: it brings minimize-on-scroll, the search tab, large-content viewer and size-class behaviour for free. The painted tab bars in the mockups (rail, leather band, shelf edge) are a later polish we can build if the team wants them. In **C** this is the easiest call, because glass is already part of its world: a glass tab bar is just another pane in the cabinet.

## Recommendation

**C · Back Bar.** It's the most distinctive of the three (nobody else's cocktail app looks like a cabinet of bottles), it stays dark and lets the drink art glow the way Low Light intended, its navigation idea (bottles you take down) is native to the domain and lines up with #23's catalog, and it's the take that carries most naturally into 3D (#24). **A** is the runner-up: very tactile and the best 3D stage, but louder, and enamel keys everywhere risk reading as a theme. **B** is the most beautiful to read, but its lit paper pages break "everything falls to black".

## Prototype: `gallery-skeuo` (C's riskiest components)

The riskiest part of C is that every control is a painted bitmap that must stretch to arbitrary text and survive Dynamic Type, and that the main card composites art *behind* painted glass. Prototyped in [`DesignSystem/Experimental/`](../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Experimental/) (nothing outside it changed except two route lines and the package's resource declaration):

- `NineSlice`, `ThreeSlice`, `PaintedPressStyle`: the primitives.
- `CabinetDoorCard`, `HangTagChip`, `BrassFrameLabel`, `GlassKnobButton`: the Back Bar counterparts of `RecipeCard`, `TagChip`, the stepper/segment value and `GlassIconButton`.

| `scripts/shot gallery-skeuo` | `scripts/shot gallery-skeuo-controls` |
|---|---|
| ![](../screenshots/issue-22/gallery-skeuo.png) | ![](../screenshots/issue-22/gallery-skeuo-controls.png) |

What it showed:

1. 9-slicing the door frame works at hero and compact sizes with no visible stretch, and `lighten` composites the painted drink behind the glass streak convincingly.
2. 3-slice caps scale cleanly from default to AX3. The plain 9-slice tag at AX3 (last row) looks wrong: tiny eyelet, string stretched.
3. Labels need inner padding derived from the painted cap (the brass lip), not a fixed inset.
4. At AX sizes, paired controls must stack.
5. Painted surfaces snapshot-test perfectly (unlike glass).

## Files

- `prompts/`: `surface-master.txt` (the #13 master prompt adapted for UI surface plates: frontal, isolated on black, calm centres that stretch) + one subject prompt per texture.
- `textures/`: the generated bitmaps (Codex image gen, `gpt-5.6-sol`). `textures.sh [name…]` regenerates; `generate.sh <name> <shape>` makes one.
- `cutout.sh`: keys the black out and trims → `mockups/assets/` (gitignored; run it before rendering).
- `mockups/`: HTML mockups and kit sheets (`kit.py` generates the kits); `mockups/render.sh page.html…` renders them with the installed Chrome via Playwright.
- `prototype-assets.sh`: exports the @3x slices into the package.
