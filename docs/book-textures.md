# Book material catalog

`Packages/AppFeatures/Sources/AppFeatures/Resources/Book.xcassets` holds the approved
Oxblood & Gilt materials, sized for iPhone @3x. The five opaque maps are JPEGs; the ribbon
is a PNG so its frayed silhouette can sit over the page and the book edge. The maps are
edge-to-edge material crops with no baked black frame. Scene lighting belongs in the view.
The illustration edge checker is for art that fades into the UI, not these material maps.

| Asset | @3x pixels | Decoded RGBA8 | Slicing |
| --- | ---: | ---: | --- |
| `cover-front` | 1152 × 1536 | 7,077,888 B | None; preserve the cover artwork's proportions |
| `cover-spine` | 144 × 1536 | 884,736 B | None |
| `page-paper` | 1080 × 1440 | 6,220,800 B | 9-slice stretch, 48 px (16 pt) on all sides |
| `fore-edge` | 1080 × 96 | 414,720 B | 9-slice stretch, 48 px (16 pt) left/right, 12 px (4 pt) top/bottom |
| `endpaper` | 768 × 1024 | 3,145,728 B | None |
| `ribbon` | 96 × 480 | 184,320 B | None |

Keep corners and edge wear within the caps and the stretchable center calm. Fore-edge
paper layers run horizontally. `BookMaterial.capInsets` defines the @3x logical bounds;
the decoder scales them to the thumbnail.

Decoded estimate: width × height × 4 bytes per texture (no mipmaps or GPU copies).
Front cover plus two paper surfaces is 19,519,488 B (18.62 MiB); with three it is
25,740,288 B (24.55 MiB). Including the spine, fore-edge, endpaper and ribbon raises
those totals to 24,148,992 B (23.03 MiB) and 30,369,792 B (28.96 MiB), respectively.
If all pages share one decoded paper texture, the six unique maps total 17,928,192 B
(17.10 MiB). Repeated page counts above deliberately assume separate buffers.

The `book-art` route shows the six source swatches. The full-screen `book-art/page`
route frames the app's `BookPageView` with painted materials, using the Negroni
fixture and static tungsten ingredient glow. The dark umber-charcoal paper keeps
the Low Light text palette, while the rotated fore-edge, cover board and tucked-in
binding touch the pages. The facing leaf shares the right leaf's decoded paper.

The catalog uses data sets so ImageIO receives the compressed source. Each route
loads its display-sized textures on a cancellable background task only when shown;
the normal launch path does not load them. The gallery requests a 96 × 114 pt box
per swatch and the page requests bounds for each visible material.

At iPhone 17 Pro @3x, decoded RGBA8 estimates (not peak process memory):

| Route | Before: native buffers | After: display-sized buffers |
| --- | ---: | ---: |
| Swatch gallery | 17,928,192 B (17.10 MiB) | 1,217,376 B (1.16 MiB) |
| Open-book preview | 13,897,728 B (13.25 MiB) | 6,241,944 B (5.95 MiB) |

The preview counts unique buffers, not texture references. Its before estimate
counted paper, fore-edge, cover and ribbon; its after estimate also includes the
sliver of cover spine. The full-resolution estimates above still apply if the
3D book chooses to use all source pixels.
