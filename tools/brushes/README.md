# Brush stamps

The six painted strokes the 2.5D drinks (`Drink25D/`, #46) paint with:
`Packages/AppFeatures/Sources/AppFeatures/Resources/Brushes/brush{1..6}.png`, white with alpha.

- `prompt.txt`: the Codex image prompt. `sheet.jpg` is its output (one stroke per row).
- `slice.py`: cuts the sheet into stamps (alpha = luminance, 512 px wide).

Regenerate:

```sh
codex exec -m gpt-5.6-sol --skip-git-repo-check -s workspace-write -C /tmp/brushes \
  "Use your image generation tool to create exactly one image from this prompt, saved as brushes.png: $(cat tools/brushes/prompt.txt)"
uv run --with pillow --with numpy python tools/brushes/slice.py /tmp/brushes/brushes.png \
  Packages/AppFeatures/Sources/AppFeatures/Resources/Brushes
```

The stroke order matters (`BrushStamps` in `Brush.swift`): 1, 4 thick and opaque; 2, 5 dry-brush;
3, 6 tapered.
