# Book material catalog

`Packages/AppFeatures/Sources/AppFeatures/Resources/Book.xcassets` holds the approved
Oxblood & Gilt materials, sized for iPhone @3x. The five opaque maps are JPEGs; the ribbon
is a PNG so its frayed silhouette can sit over the page and the book edge.

| Asset | @3x pixels | Decoded RGBA8 | Slicing |
| --- | ---: | ---: | --- |
| `cover-front` | 1152 × 1536 | 7,077,888 B | None; preserve the cover artwork's proportions |
| `cover-spine` | 144 × 1536 | 884,736 B | None |
| `page-paper` | 1080 × 1440 | 6,220,800 B | 9-slice stretch, 48 px (16 pt) on all sides |
| `fore-edge` | 1080 × 96 | 414,720 B | 9-slice stretch, 48 px (16 pt) left/right, 12 px (4 pt) top/bottom |
| `endpaper` | 768 × 1024 | 3,145,728 B | None |
| `ribbon` | 96 × 480 | 184,320 B | None |

Keep corners and edge wear within the caps and the stretchable center calm. Fore-edge
paper layers run horizontally. The cap insets are in source pixels in the asset catalog
and in logical points when loaded by UIKit.

Decoded estimate: width × height × 4 bytes per texture (no mipmaps or GPU copies).
Front cover plus two paper surfaces is 19,519,488 B (18.62 MiB); with three it is
25,740,288 B (24.55 MiB). Including the spine, fore-edge, endpaper and ribbon raises
those totals to 24,148,992 B (23.03 MiB) and 30,369,792 B (28.96 MiB), respectively.
If all pages share one decoded paper texture, the six unique maps total 17,928,192 B
(17.10 MiB). Repeated page counts above deliberately assume separate buffers.

The `book-art` route shows the six source swatches. The full-screen `book-art/page`
route frames the app's `BookPageView` with painted materials, using the Negroni
fixture and static ingredient glow. It overscans the sliced paper to use its quieter
interior, tones it to aged ivory, and applies the lighting to the composed scene.
It rotates the fore-edge to run down the right side of the book. No separate paper
texture is needed for that view.

The route registry only stores view builders. Images are resolved from the module
bundle when the routes render; the normal launch path does not load them.
