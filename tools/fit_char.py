"""Fit an AI character drawing (white background) into a 32x48 game sprite.

Removes the white background by flood fill from the corners, crops to the
figure, then shrinks it so it is --height pixels tall. Each target pixel takes
the most common color of its source block (keeps hard pixel edges, no blur).
Feet sit on the bottom row, figure centered horizontally.

  python3 tools/fit_char.py ray.png art/ray.png --height 45
"""
import argparse
from collections import Counter, deque
from PIL import Image


def cut_bg(im, tol, pure=0):
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    q = deque([(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)])
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y * w + x]:
            continue
        seen[y * w + x] = 1
        r, g, b, _ = px[x, y]
        if 765 - (r + g + b) > tol:
            continue
        px[x, y] = (0, 0, 0, 0)
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    if pure:
        # enclosed gaps (between legs, under arms): drop near-pure white anywhere
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a and min(r, g, b) >= pure:
                    px[x, y] = (0, 0, 0, 0)
    return im


def shrink(im, tw, th):
    w, h = im.size
    px = im.load()
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    op = out.load()
    for ty in range(th):
        y0, y1 = int(ty * h / th), max(int((ty + 1) * h / th), int(ty * h / th) + 1)
        for tx in range(tw):
            x0, x1 = int(tx * w / tw), max(int((tx + 1) * w / tw), int(tx * w / tw) + 1)
            # sample the inner part of the block to avoid edge bleeding
            mx, my = (x1 - x0) // 4, (y1 - y0) // 4
            c = Counter()
            for y in range(y0 + my, y1 - my):
                for x in range(x0 + mx, x1 - mx):
                    r, g, b, a = px[x, y]
                    c[(r >> 3 << 3, g >> 3 << 3, b >> 3 << 3, 255) if a > 128 else (0, 0, 0, 0)] += 1
            if c:
                op[tx, ty] = c.most_common(1)[0][0]
    return out


def main():
    p = argparse.ArgumentParser()
    p.add_argument("src")
    p.add_argument("dst")
    p.add_argument("--height", type=int, default=45)
    p.add_argument("--tol", type=int, default=60)
    p.add_argument("--canvas", default="32x48")
    p.add_argument("--pure", type=int, default=0, help="also clear enclosed pixels with every channel >= this (e.g. 245)")
    a = p.parse_args()
    cw, ch = map(int, a.canvas.split("x"))
    im = cut_bg(Image.open(a.src), a.tol, a.pure)
    im = im.crop(im.getbbox())
    th = a.height
    tw = max(1, round(im.width * th / im.height))
    small = shrink(im, tw, th)
    out = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    out.alpha_composite(small, ((cw - tw) // 2, ch - th))
    out.save(a.dst)
    print(a.dst, (tw, th))


if __name__ == "__main__":
    main()
