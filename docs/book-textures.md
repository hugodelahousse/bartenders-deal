# Book material catalog

`Packages/AppFeatures/Sources/AppFeatures/Resources/Book.xcassets` holds the approved
Oxblood & Gilt materials, sized for iPhone @3x: weathered leather, cracked spine bands,
dark smoky paper, aged page edges, faded endpaper and silk, and a painted gilt frame.
The material maps are edge-to-edge crops without baked black borders. The painted
frame has a black matte that drops out with screen blending. SwiftUI masks the silk
into a V-cut ribbon. The illustration edge checker does not apply to these materials.

| Asset | @3x pixels | Decoded RGBA8 | Slicing |
| --- | ---: | ---: | --- |
| `cover-front` | 1152 × 1536 | 7,077,888 B | None; preserve the cover artwork's proportions |
| `cover-spine` | 144 × 1536 | 884,736 B | None |
| `page-paper` | 1080 × 1440 | 6,220,800 B | 9-slice stretch, 48 px (16 pt) on all sides |
| `page-border` | 480 × 720 | 1,382,400 B | 9-slice stretch, 60 px (20 pt) on all sides |
| `fore-edge` | 1080 × 96 | 414,720 B | 9-slice stretch, 48 px (16 pt) left/right, 12 px (4 pt) top/bottom |
| `endpaper` | 768 × 1024 | 3,145,728 B | None |
| `ribbon` | 96 × 480 | 184,320 B | None |

Keep corners and edge wear within the caps and the stretchable center calm. Fore-edge
paper layers run horizontally. `BookMaterial.capInsets` defines the @3x logical bounds;
the decoder scales them to the thumbnail.

Decoded estimate: width × height × 4 bytes per texture (no mipmaps or GPU copies).
Front cover plus two paper surfaces is 19,519,488 B (18.62 MiB); with three it is
25,740,288 B (24.55 MiB). Including the spine, fore-edge, endpaper, ribbon and one
shared frame raises those totals to 25,531,392 B (24.35 MiB) and 31,752,192 B
(30.28 MiB), respectively. If all pages share one decoded paper texture, the seven
unique maps total 19,310,592 B (18.42 MiB).

The `book-art` route shows the six materials and the painted frame. The full-screen `book-art/page`
route frames the app's `BookPageView` with painted materials, using the Negroni
fixture and static tungsten ingredient glow. The existing cocktail illustration
and the painted frame are screen-blended into the dark stock. The rotated
fore-edge, cover board and tucked-in binding touch the pages. The facing leaf
shares the right leaf's decoded paper and frame.

The catalog uses data sets so ImageIO receives the compressed source. Each route
loads its display-sized textures on a cancellable background task only when shown;
the normal launch path does not load them. The gallery requests a 96 × 114 pt box
per swatch and the page requests bounds for each visible material.

At iPhone 17 Pro @3x, decoded RGBA8 estimates (not peak process memory):

| Route | Before: native buffers | After: display-sized buffers |
| --- | ---: | ---: |
| Swatch gallery | 17,928,192 B (17.10 MiB) | 1,529,280 B (1.46 MiB) |
| Open-book preview | 13,897,728 B (13.25 MiB) | 7,624,344 B (7.27 MiB) |

The before estimates describe the previous six-material release. The after
estimates include the painted frame, and the preview also adds the cover spine.
The preview counts unique buffers, not texture references or cocktail art.
The full-resolution estimates above still apply if the 3D book uses all source pixels.
