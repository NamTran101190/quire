# /// script
# requires-python = ">=3.11"
# dependencies = ["pymupdf", "numpy", "scipy"]
# ///
"""Cut the figures out of a Delftse methode book and render its lesson pages.

Usage: delft_visuals.py <book dir>   (reads book.pdf and parsed.json; writes fig/, pages/, visuals.json)

Each page's artwork (illustrations, photos, charts) is one image under the text. Large non-white areas
of that image are the figures; each is cropped from the fully rendered page so chart labels, which
are text, come along. Small areas (section icons, rule lines) are skipped.
"""
import json
import sys
from pathlib import Path

import numpy as np
import pymupdf
from scipy import ndimage

FIG_DPI, PAGE_DPI = 200, 110


def figures(doc, page):
    """Figure rectangles in page coordinates."""
    info = [i for i in page.get_image_info(xrefs=True) if i["xref"]]
    if not info:
        return []
    if len(page.get_text().strip()) < 20:
        return [page.rect]  # text baked into the artwork (map pages): the whole page is the figure
    big = max(info, key=lambda i: (i["bbox"][2] - i["bbox"][0]) * (i["bbox"][3] - i["bbox"][1]))
    pix = pymupdf.Pixmap(doc, big["xref"])
    if pix.n - pix.alpha != 3:
        pix = pymupdf.Pixmap(pymupdf.csRGB, pix)
    a = np.frombuffer(pix.samples, dtype=np.uint8).reshape(pix.height, pix.width, pix.n)[:, :, :3]
    step = 4
    small = a[::step, ::step].astype(int)
    ink = (255 - small.min(axis=2)) > 18
    ink = ndimage.binary_dilation(ink, iterations=6)
    labels, n = ndimage.label(ink)
    x0, y0, x1, y1 = big["bbox"]
    sx, sy = (x1 - x0) / pix.width, (y1 - y0) / pix.height
    out = []
    for sl in ndimage.find_objects(labels):
        h, w = (sl[0].stop - sl[0].start) * step, (sl[1].stop - sl[1].start) * step
        if w < pix.width * 0.18 or h < pix.height * 0.08:
            continue  # icons, rules, page furniture
        r = pymupdf.Rect(x0 + sl[1].start * step * sx, y0 + sl[0].start * step * sy,
                         x0 + sl[1].stop * step * sx, y0 + sl[0].stop * step * sy)
        r = r & page.rect
        words = [w for w in page.get_text("words", clip=r) if any(ch.isalpha() for ch in w[4])]
        if len(words) > 25:
            continue  # a word list or grammar box: text we already have
        out.append(r)
    return sorted(out, key=lambda r: (r.y0, r.x0))


def main(root: Path):
    data = json.load(open(root / "parsed.json"))
    doc = pymupdf.open(root / "book.pdf")
    (root / "fig").mkdir(exist_ok=True)
    (root / "pages").mkdir(exist_ok=True)
    result = {}
    for lesson in data["lessons"]:
        n, (first, last) = lesson["n"], lesson["pages"]
        figs, pages = [], []
        for pno in range(first, last + 1):
            page = doc[pno - 1]
            name = f"p{pno:03d}.jpg"
            if not (root / "pages" / name).exists():
                page.get_pixmap(dpi=PAGE_DPI).save(root / "pages" / name, jpg_quality=70)
            pages.append(name)
            for k, r in enumerate(figures(doc, page)):
                fname = f"les{n:02d}-p{pno:03d}-{k}.jpg"
                if not (root / "fig" / fname).exists():
                    page.get_pixmap(dpi=FIG_DPI, clip=r).save(root / "fig" / fname, jpg_quality=80)
                figs.append(fname)
        result[n] = {"figures": figs, "pages": pages}
    json.dump(result, open(root / "visuals.json", "w"), indent=1)
    nf = sum(len(v["figures"]) for v in result.values())
    print(f"{root.name}: {nf} figures, {sum(len(v['pages']) for v in result.values())} pages")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
