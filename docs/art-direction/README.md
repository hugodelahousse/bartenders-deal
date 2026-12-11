# Art direction: 4 options (#4)

> **Chosen: C · Low Light** (#5). A, B and D stay below as *considered* options. The
> build-ready spec for C is in [C. Low Light: design system spec](#c-low-light-design-system-spec).

Four genuinely different directions for Bartenders Deal. Each one has its own light, type, texture and illustration style; they share only the content (the same drinks) so they can be compared side by side. Arcane is a reference for **mood and technique** only (painted textures, neon against shadow, warm practical light); no characters, settings, art or logos are used.

| | Direction | In one line |
|---|---|---|
| A | **Undercity** (Painterly neon) | The bar at the bottom of the city. |
| B | **Gilded Hour** (Art deco brass & glass) | A 1920s grand-hotel bar card. |
| C | **Low Light** (Moody photo-real) | Shot like a still from a late-night film: one tungsten lamp, and everything else falls to black. |
| D | **Ink & Bitters** (Ink & watercolor menu card) | A hand-made menu card from a tiny bar: iron-gall ink, watercolor that bleeds past the lines, typewritten measures. |

## A. Undercity (Painterly neon) · considered

![Undercity](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-a-undercity.png)

The bar at the bottom of the city. Every screen is a painted frame: oil-and-gouache texture over chunky forms, teal murk, one amber lamp and a neon-rose rim light. Gritty, warm and a little dangerous. This is the closest to the Arcane mood, with original subjects only.

**Palette**

- Dark only (it is always night): Shadow `#0D131A`, Murk teal `#173A43`, Lamp amber `#F2A541`, Neon rose `#FF3D7F`, Verdigris `#3FB8A6`, Bone `#EADBC8`

**Type:** Fraunces Black, Soft + Wonky (display, quantities) + Barlow Semi Condensed (UI, labels). All free (Google Fonts, SIL OFL) or iOS system fonts.

**Texture and light**

- Two lights on every hero: warm amber key from one side, neon-rose rim from the other. Teal fills the shadows.
- Painted grain overlay (~20%) and brush-displaced edges on sheets. Corner radii are deliberately uneven, never perfect circles.
- Glow is a signal: only active and primary elements glow (selected chip, CTA, step numbers).
- Illustrations: 2:3, drink in the lower half, lamp and smoke above, visible brushwork, no people.

**Watch out:** Heaviest look: needs care so 77 painted drinks stay consistent and text over art stays legible.

Screens: [Browse](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-screens-a-browse.png) · [Recipe detail](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-screens-a-detail.png) (1206×2622, iPhone @3x)

## B. Gilded Hour (Art deco brass & glass) · considered

![Gilded Hour](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-b-gilded-hour.png)

A 1920s grand-hotel bar card. Strict symmetry, arched frames, brass-foil hairlines and emerald smoked glass. Each drink stands on its own lit deco stage like a jewel in a vitrine. Calm, luxurious and very legible, with a true light "day card" mode.

**Palette**

- Dark (night card): Lacquer `#0B0B0C`, Brass `#C9A45C`, Brass light `#F3DFA2`, Champagne `#F3E6C4`, Emerald glass `#0F4D3F`
- Light (day card): Ivory `#F5EEDC`, Ink `#141210`, Brass `#A8842F`, Emerald `#0F4D3F`

**Type:** Bodoni Moda Italic (names, numerals) + Josefin Sans, tracked caps (labels, UI). All free (Google Fonts, SIL OFL) or iOS system fonts.

**Texture and light**

- Everything is centered and symmetrical. Imagery sits in arches or stepped ziggurat frames.
- Brass is a gradient on lines and type only, never a fill. Double hairlines, chamfered corners, dotted menu leaders.
- Liquid Glass is tinted emerald. No grain, no glow: crisp, polished, lit from the front.
- Illustrations: centered drink on a deco stage (sunburst, steps, arch), black lacquer and emerald.

**Watch out:** Can tip into costume if overused; keep ornament on frames and dividers, never inside content.

Screens: [Browse](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-screens-b-browse.png) · [Recipe detail](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-screens-b-detail.png) (1206×2622, iPhone @3x)

## C. Low Light (Moody photo-real) · chosen

![Low Light](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-c-low-light.png)

Shot like a still from a late-night film: one tungsten lamp, and everything else falls to black. The UI nearly disappears, with native SF Pro and New York type and iOS 26 Liquid Glass floating over photography. The most Apple-native and least ornamented option. The drinks do the talking.

**Palette**

- Dark only (true black, OLED): Black `#000000`, Ink `#0A0806`, Tungsten `#FFB46B`, Ember `#FF7A1A`, Text `#F5EFE6`

**Type:** New York (system serif: names, quantities) + SF Pro (system: UI, Dynamic Type for free). All free (Google Fonts, SIL OFL) or iOS system fonts.

**Texture and light**

- Photography is full-bleed and frameless. Black backgrounds dissolve into the photo's own shadows.
- One warm light source, upper left, in every shot. Same bar surfaces and lens (50mm, shallow depth of field).
- Ember appears only on the selected state. Every control is Liquid Glass, the primary action too.
- Lean on system type, materials and SF Symbols: cheapest to build, best accessibility.

**Watch out:** Photo-real AI images must match exactly across 77 drinks (glassware, lamp, surface); mismatches show more than in illustration.

Screens: [Browse](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-screens-c-browse.png) · [Recipe detail](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-screens-c-detail.png) (1206×2622, iPhone @3x)

### C. Low Light: design system spec

The build-ready version of C. Code: `Packages/AppFeatures/Sources/AppFeatures/DesignSystem/`
(`Tokens/`, `Artwork/`, `Components/`, `Gallery/`). See it running: `scripts/shot gallery`
(index) or one page: `gallery-tokens`, `gallery-type`, `gallery-controls`, `gallery-cards`,
`gallery-browse`, `gallery-detail`, `gallery-detail-paper`.

**Imagery is a slot.** The illustration style is still open (#13: photo-real vs. painterly).
Nothing in the system assumes the art is dark. Every component is checked against three
placeholder keys: `low` (black, one lamp: the photo-real look), `mid` (teal/amber mid-tones:
painterly) and `high` (light paper: ink and wash, the worst case for light text). Legibility
comes from the scrim, not from the art.

#### Color (dark only)

C is always night. `.lowLightTheme()` (applied in `AppRoot`) pins the color scheme to dark, so
there's no light variant. Use the roles, never raw hex.

| Role | Value | Use | On black | On ink |
|---|---|---|---|---|
| `background` | `#000000` | Page. True black so art shadows dissolve into it. | | |
| `surface` | `#0A0806` (Ink) | Opaque raised surfaces (sheets). Not glass. | | |
| `textPrimary` | `#F5EFE6` | Names, ingredients, body | 18.4 | 17.5 |
| `textSecondary` | `#F5EFE6` @ 62% | Meta lines, descriptions, placeholders | 7.0 | 6.9 |
| `textTertiary` | `#F5EFE6` @ 50% | Units, disabled. Short labels only. | 4.7 | 4.8 |
| `accent` | `#FFB46B` (Tungsten) | Eyebrows, quantities, the one italic word in a greeting | 12.0 | 11.4 |
| `action` | `#FF7A1A` (Ember) | "On" state (favorited, selected tab). Never decoration. | 8.1 | 7.7 |
| `onAction` | `#1A0B00` | Text on ember | 7.4 on ember | |
| `selection` / `onSelection` | `#F5EFE6` / `#000` | Selected chip and segment | 18.4 | |
| `separator` | `#F5EFE6` @ 12% | Hairlines between rows (0.5 pt) | | |
| `destructive` | `#FF5A4E` (Flare) | Delete, errors | 6.8 | 6.5 |

Ember budget: no ember fills. Selected chips use cream, and the primary action is glass like
every other control (it was an ember capsule with a glow until the art styles landed; it clashed
with the glass around it).

**Contrast checks** (WCAG 2.x, enforced by `DesignSystemTests`): every text role ≥ 4.5:1 on
`background` and `surface`. Text on artwork is checked against **pure white art** under the
scrim: `textPrimary` 8.1, `accent` 5.3 at the scrim's text floor (72% black), `textSecondary`
5.5 lower down (81%).

#### Type

Two system faces, nothing bundled. Every style scales with Dynamic Type relative to the system
style listed (`.textStyle(.display)` uses `@ScaledMetric`).

| Style | Face | Size / weight | Scales like | Use |
|---|---|---|---|---|
| `displayLarge` | New York | 50 regular, −1% tracking | largeTitle | Recipe name (detail) |
| `display` | New York | 40 regular, −1% | largeTitle | Screen title ("Good *evening*") |
| `title` | New York | 36 regular | title | Hero card name |
| `title2` | New York | 26 regular | title2 | Section and empty-state titles |
| `cardTitle` | New York | 21 regular | title3 | Compact card name |
| `lede` | New York italic | 16, 1.4 line height | callout | Description, tasting note |
| `quantity` | New York | 22, tabular figures | title3 | Ingredient amount (tungsten) |
| `ingredient` | SF Pro | 19 medium | body | Ingredient name |
| `body` | SF Pro | 17, 1.35 | body | Method steps, copy |
| `button` | SF Pro | 18 semibold | body | Primary action |
| `label` | SF Pro | 15 semibold | subheadline | Chips, segments, secondary buttons |
| `meta` | SF Pro | 14 medium | footnote | "Stirred · 3 ingredients · 3 min" |
| `unit` | SF Pro | 13 semibold | footnote | "ml" after a quantity |
| `eyebrow` | SF Pro | 12 semibold, caps, +10% | caption | "STIRRED · ROCKS" (tungsten) |
| `caption` | SF Pro | 11 semibold | caption2 | Tab labels, tiny captions |

New York is the bar's voice (names, numbers); SF Pro is how you operate the app.

#### Spacing, radii, sizes

- 4-pt grid: `xxs 2 · xs 4 · s 8 · m 12 · l 16 · xl 20 · xxl 24 · xxxl 32 · section 40`.
- Screen gutter 16 (cards, floating controls); text blocks directly on the page inset 20; card
  gap 10.
- Radii, always `.continuous`: compact card 24, hero card 30, opaque surface 20. Every control is
  a capsule or circle.
- Heights: icon button 44 (46 on cards), control 40 (chips, stepper, segmented), search 44,
  primary action 58. Cards: hero ≥ 372, compact ≥ 178 (they grow with Dynamic Type). Detail
  art 520, title block rides 90 pt up onto it.

#### Elevation and light

The light comes from the art, so the UI barely casts shadows.

- `float`: black 50%, radius 15, y 10, for controls floating over scrolling content.
- `textOnArt`: black 45%, radius 6, y 1, on text over artwork (on top of the scrim).

#### Artwork, scrims, fades

- `Artwork` is `.asset(name, focus:)` or `.placeholder(…)`. `focus` keeps the drink in frame when
  cropping (default x 0.5, y 0.7, like the mockups' `object-position`). A missing asset falls back
  to a seeded placeholder, never a blank.
- Art is frameless: no borders or strokes; cards only round the corners.
- **Legibility scrim** (`.legibilityScrim()`): sized to the text block, so it grows with Dynamic
  Type. Transparent → 72% black across a fade above the text (140 pt on hero cards, 72 on compact),
  then 72% → 90% behind the text. On low-key art it's invisible; on light art it reads as a
  dusk gradient.
- All text on cards sits at the bottom on the scrim. (The browse mockup put the compact card's
  eyebrow at the top over bare art; it moved down above the title because that fails on light
  art.)
- **Edge fade** on full-bleed heroes: black 35% → clear over the top 18% (status bar, nav
  buttons), clear → solid black from 55% down, so the art melts into the page.

#### Liquid Glass

- Glass is for **controls that float over content**: nav buttons, chips, stepper, segmented
  control, search field, tab bar, secondary buttons. Use `.glassControl(in:)`
  (`.regular.interactive()`).
- **Never glass on content**: cards, rows, text blocks and sheets are art or opaque `surface`.
- **Never tint glass ember.** The primary action is glass too, set apart by size, place and label.
- Neighboring glass controls go in a `GlassEffectContainer` so they blend and morph (detail nav
  buttons, chip rows).
- Tab bar: native `TabView` with a `Tab(role: .search)`; it is already Liquid Glass. Ember tint
  marks the selected tab.
- Reduce Transparency is handled by the system.

#### Motion

- `snappy` (snappy, 0.22 s): taps on chips, toggles, steppers.
- `standard` (smooth, 0.35 s): content changes (filtering, unit switch, scaling quantities;
  numbers use `.numericText` transitions).
- `hero` (spring 0.5 s, bounce 0.12): card → detail.
- Reduce Motion: everything becomes a 0.2 s ease-in-out fade (`Theme.Motion.resolve`); no press
  scale.

#### Components

| Component | Notes |
|---|---|
| `RecipeCard` (`.hero`, `.compact`) | Art + scrim + eyebrow/title/meta; optional trailing accessory (favorite). No tap handling: wrap it in a link. The Library grid shows the name only. |
| `RecipeHeader` | Detail hero: full-bleed art with edge fade; eyebrow, NY 50 name, italic lede. With a plate style, the plate card itself (it carries the name) and the eyebrow and lede below it. |
| `IngredientRow` | Name (+ note / "Not in your bar") left, tungsten NY quantity + unit right, hairline. |
| `TagChip`, `ChipBar` | Glass capsule; cream when selected. Chip bar bleeds to the screen edges. |
| `SectionHeader` | Optional eyebrow, NY title, optional "See all ›". |
| `PrimaryActionStyle` (`.primaryAction`) | Full-width glass capsule, `button` label, for sheets (import, scan). |
| `.cornerAction(…)` | A page's main action as a round glass icon button, bottom-trailing on the bottom toolbar's row; the page hides the tab bar. The detail's Make it (play). |
| `SecondaryActionStyle` (`.secondaryAction`), `GlassIconButton` | Glass capsule / circle; icon `isOn` turns ember and filled. |
| `ServingsStepper`, `SegmentedToggle` | Glass capsules; VoiceOver adjustable / selected traits. |
| `SearchField` | Glass capsule with clear button. |
| `EmptyState` | Tungsten symbol in a lamp glow, NY title, message, optional secondary action. |

#### Art styles and the riso skin

The app draws its cocktails in one of three **art styles**, picked app-wide: seven quick taps on the
Recipes title (a hidden sheet), or a long-press on a recipe's art (`ArtStylePicker`). The choice persists
(`Appearance.shared.artStyle`, `UserDefaults` key `artStyle`).

| Art style | Cocktail art | Interface skin |
|---|---|---|
| Painted | The painted illustrations (`Cocktails.xcassets`), procedural art where none | Low Light |
| Engraved | `CocktailPlates` engraved plates, white-line on black | Low Light |
| Riso (default) | `CocktailPlates` riso plates, screened spot inks on black | **Riso** |

**How skins work.** Tokens stay the API: `Theme.Colors`, `Theme.Radius`, `Theme.Elevation`
and `.textStyle(_:)` return the current skin's values (`Theme.ColorRoles.lowLight` / `.riso`,
`TextStyle.skinned(_:)`). They read `Appearance`, which is `@Observable`, so any view that uses
a token redraws when the style changes; nothing is passed down and call sites don't change.
Routes pin a style without saving it (`Route("browse/riso", style: .riso)`), and snapshots
reset to the default before each render.

**Riso skin.** Low Light printed on a risograph: the same black page, with the plates' inks and
type carried into the interface.

- **Color.** Riso's own spot inks (`RisoPalette`): text in the plates' paper `#EFE7D9`
  (secondary 62%, tertiary 52%), accent Yellow `#FFE800` (eyebrows, quantities), action in
  the same paper ink on stock `#0E0D12` ("on" states), destructive Bright Red
  `#F15060`, raised surfaces `#0E0D12`. Fluorescent Pink `#FF48B0` is only the offset ink under
  big titles; a pink fill is too loud next to the plates. All text roles pass AA on page and
  surface (`DesignSystemTests`).
- **Type.** Names and numbers in Big Shoulders Display 800 caps (the riso plates' title face),
  labels in IBM Plex Mono, reading text stays SF. Both faces ship with `CocktailPlates`
  (`PlateTypeface`, SIL OFL).

  | Style | Riso |
  |---|---|
  | `displayLarge` / `display` / `title` | Condensed caps 60 / 50 / 42, 0.9 line height, pink offset ink |
  | `title2` / `cardTitle` | Condensed caps 30 / 25 |
  | `quantity` / `stepNumber` | Condensed 27 / 42 (step numbers with offset ink) |
  | `eyebrow` / `meta` / `unit` / `caption` | Plex Mono 11.5 caps +12% / 12.5 / 12 / 11 |
  | `lede` | SF 16 (no italic) |
  | `button` | Condensed caps 26 |
  | `body`, `step`, `ingredient`, `label` | unchanged |

- **Misregistration.** Big titles print a second ink (`Colors.misregister`, pink at 85%) a hair
  down and right: a hard, unblurred copy, 3.5% / 2.5% of the size.
- **Grain.** Filled controls (selected chip and segment) use `.printGrain()`:
  the plates' own grain, with 75% of the ink left in its gaps so labels stay crisp.
- **Paper.** One sheet for the whole app: `printPaper()` (on `AppRoot`) lays the plates' paper
  tooth over every screen, sheet and menu from a window above the app's that never takes
  touches. Plates are drawn without their own (`PlateGround.untextured`), so the texture never
  stops at a plate's edge. Plain alpha, no blend mode: it costs one static layer.
- **Primary action.** The same glass capsule as everywhere, with a condensed-caps label. A
  printed block (paper ink on an offset second ink) was tried and clashed with the glass
  controls around it.
- **Shape.** Squarer corners: cards 6 / 8, surfaces 10. Controls stay capsules.

See it: `scripts/shot gallery-type/riso`, `gallery-controls/riso`, `browse/riso`,
`detail/iba.negroni/riso`, `makeit/iba.negroni/riso`.


## D. Ink & Bitters (Ink & watercolor menu card) · considered

![Ink & Bitters](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-d-ink-and-bitters.png)

A hand-made menu card from a tiny bar: iron-gall ink, watercolor that bleeds past the lines, typewritten measures. Paper-first and light by day, a lamplit card at night. The friendliest and most crafted option. The Arcane link is the hand-made texture and warm light rather than the neon.

**Palette**

- Light (menu card): Paper `#F3EBDD`, Ink `#2A211C`, Sepia `#6E5A4A`, Campari `#C8102E`
- Dark (lamplit): Stock `#1F1915`, Cream `#EFE3CC`, Sepia `#A8957D`, Campari `#E2324A`

**Type:** Cormorant Garamond Italic (names, headings) + Courier Prime (measures, labels: the bar ticket). All free (Google Fonts, SIL OFL) or iOS system fonts.

**Texture and light**

- Paper grain on every surface. Illustrations multiply onto the paper in light mode and become a taped card in dark mode.
- One accent, Campari red, used like a pen mark: circled filter, step numerals, primary button.
- Hard 3px ink offset shadows instead of blurs. Dotted leaders and hand-ruled lines like a printed menu.
- Illustrations: loose pen-and-ink with washes bleeding past the lines, lots of white paper, a sketched garnish or tool beside the glass.

**Watch out:** Typewriter type and serif italics need careful sizing for at-the-bar legibility; keep measures bold and large.

Screens: [Browse](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-screens-d-browse.png) · [Recipe detail](https://gist.githubusercontent.com/hugodelahousse/822bd5cf2b87513696a7f1cc778058a7/raw/6ac79b4b3fc6d7bcc89ae4c86b730aba3070832a/4-screens-d-detail.png) (1206×2622, iPhone @3x)

## Files

- `directions.json`: the content of each direction (pitch, palette, type, rules). Feeds the boards and this README.
- `mockups/*.html`: the 8 phone screens (402×874 pt), hand-built HTML/CSS.
- `assets/`: Codex-generated sample illustrations and icon concepts. Prompts in `assets/prompts.md`.
- `make-boards.py`: builds `boards/*.html`, one overview per direction.
- `render.sh`: renders mockups to `artifacts/art-direction/screens/` and boards to `artifacts/art-direction/` with headless Chrome (publish them with `scripts/publish-shots`).
- `generate-images.sh <a|b|c|d>`: regenerates one direction's images with `codex exec` (image generation).

Regenerate everything: `python3 docs/art-direction/make-boards.py && docs/art-direction/render.sh`.
