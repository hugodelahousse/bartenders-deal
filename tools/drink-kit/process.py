"""Split Codex paintings into the layered drink kit.

Bases (<glass>-<ice>.png): the drink is painted in a green key color. Writes
  <name>.jpg   the painting with the keyed drink turned to its luminance (gray), and
  <name>-liquid.png  an 8-bit mask: how much of each pixel is drink.
At runtime the gray drink is gradient-mapped to the recipe's color through that mask.

Sprites (g-*.png) on magenta: writes g-*.png RGBA, keyed and cropped.
"""
import sys, os, numpy as np
from PIL import Image

def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)

def base(src, out, name, width=768):
    im = Image.open(src).convert("RGB")
    im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32) / 255
    hsv = np.asarray(im.convert("HSV")).astype(np.float32) / 255
    h, s, v = hsv[..., 0] * 360, hsv[..., 1], hsv[..., 2]
    # Green drink: hue 75..175, saturated enough to not be glass glare or ice.
    hue = smooth(60, 85, h) * (1 - smooth(165, 190, h))
    k = hue * smooth(0.12, 0.35, s) * smooth(0.03, 0.1, v)
    # The drink's dark passages key weakly: close the holes (dilate, then erode) so the mask is
    # one body of drink, but keep the keyed strength where it was stronger.
    from PIL import ImageFilter
    m = Image.fromarray((k * 255).astype(np.uint8))
    closed = m.filter(ImageFilter.MaxFilter(17)).filter(ImageFilter.MinFilter(17))
    k = np.maximum(k, np.asarray(closed).astype(np.float32) / 255 * 0.9)
    k = np.asarray(Image.fromarray((k * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255
    # Luminance of the drink, stretched so the gradient map gets the full range.
    lum = a[..., 0] * 0.3 + a[..., 1] * 0.59 + a[..., 2] * 0.11
    inside = lum[k > 0.5]
    lo, hi = (np.percentile(inside, 2), np.percentile(inside, 99.5)) if inside.size else (0, 1)
    g = np.clip((lum - lo) / max(1e-3, hi - lo), 0, 1)
    # The paintings are low-key; lift the drink's mids so the gradient map lands on the color.
    g = g ** 0.5
    gray = np.repeat(g[..., None], 3, 2)
    outa = a * (1 - k[..., None]) + gray * k[..., None]
    Image.fromarray((outa * 255).astype(np.uint8)).save(f"{out}/kit-{name}.jpg", quality=88)
    Image.fromarray((k * 255).astype(np.uint8)).save(f"{out}/kit-{name}-liquid.png", optimize=True)

def sprite(src, out, name, size=384):
    im = Image.open(src).convert("RGB")
    a = np.asarray(im).astype(np.float32) / 255
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # Magenta = high red and blue, low green.
    mag = np.minimum(r, b) - g
    alpha = 1 - smooth(0.25, 0.55, mag)
    # Despill: pull magenta fringe toward neutral.
    spill = np.clip(np.minimum(r, b) - g, 0, 1) * (1 - alpha) * 0 + np.clip(np.minimum(r, b) - g - 0.05, 0, 1) * alpha
    rgb = a.copy(); rgb[..., 0] -= spill * 0.8; rgb[..., 2] -= spill * 0.8
    rgba = np.dstack([np.clip(rgb, 0, 1), alpha])
    ys, xs = np.where(alpha > 0.05)
    pad = 8
    box = (max(0, xs.min() - pad), max(0, ys.min() - pad), min(a.shape[1], xs.max() + pad), min(a.shape[0], ys.max() + pad))
    img = Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").crop(box)
    img.thumbnail((size, size), Image.LANCZOS)
    img.save(f"{out}/kit-{name}.png", optimize=True)

src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
for f in sorted(os.listdir(src)):
    if not f.endswith(".png"): continue
    n = f[:-4]
    (sprite if n.startswith("g-") else base)(f"{src}/{f}", out, n)
    print(n)
