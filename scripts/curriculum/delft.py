# /// script
# requires-python = ">=3.11"
# ///
"""Parse a Delftse methode textbook into lessons.

Usage: delft.py <nva|twr> <book dir> <opentaal wordlist>
Reads book.pdf and words-en.pdf in the book dir; writes parsed.json there.

Each lesson: title, text paragraphs, gaps (from the book's gap-fill version), questions, grammar block
and word list. The NVA PDF drops its ligature glyphs (heef, guur, o for heeft, figuur, of); `Repair`
restores them from a Dutch word list. Dictation timings are added later by align.py.
"""
import collections
import difflib
import html
import json
import re
import subprocess
import sys
import unicodedata
from pathlib import Path

WORD = re.compile(r'<word xMin="([\d.]+)" yMin="([\d.]+)" xMax="([\d.]+)" yMax="([\d.]+)">(.*?)</word>')
LINE = re.compile(r'<line xMin="([\d.]+)" yMin="([\d.]+)" xMax="([\d.]+)" yMax="([\d.]+)">(.*?)</line>', re.S)
PAGE = re.compile(r'<page width="([\d.]+)" height="([\d.]+)">(.*?)</page>', re.S)
TOKEN = re.compile(r"[\wÀ-ÿ'’�-]+")


def norm(s: str) -> str:
    s = unicodedata.normalize("NFKC", html.unescape(s)).replace("\u2019", "'")
    return re.sub("[\ue000-\uf8ff]", "\ufffd", s)  # unmapped ligature glyphs


def layout(pdf: Path, first: int, last: int) -> str:
    return subprocess.run(["pdftotext", "-layout", "-f", str(first), "-l", str(last), str(pdf), "-"],
                          capture_output=True, text=True).stdout


def pages(pdf: Path, first: int, last: int):
    """Lines per page, top to bottom: (x0, y0, height, text)."""
    out = subprocess.run(["pdftotext", "-bbox-layout", "-f", str(first), "-l", str(last), str(pdf), "-"],
                         capture_output=True, text=True).stdout
    result = []
    for _, _, body in PAGE.findall(out):
        lines = []
        for x0, y0, _, y1, inner in LINE.findall(body):
            words = [norm(w[4]) for w in WORD.findall(inner)]
            if words:
                lines.append((float(x0), float(y0), round(float(y1) - float(y0), 1), " ".join(words)))
        lines.sort(key=lambda l: (round(l[1]), l[0]))
        result.append(lines)
    return result


class Repair:
    """Put back letters lost with ligature glyphs: try inserting f-ligature letters into unknown words."""
    INSERTS = ["f", "fi", "fl", "ff", "ffi", "ffl", "ft", "fj", "fb", "fh", "fk", "t", "i"]

    def __init__(self, words: set[str], preferred: set[str], freq: collections.Counter):
        self.words, self.preferred, self.freq = words, preferred, freq
        self.fixed: collections.Counter = collections.Counter()
        self.unknown: collections.Counter = collections.Counter()

    def known(self, w: str) -> bool:
        return w in self.words or w.lower() in self.words

    def word(self, w: str) -> str:
        core = w.strip("-'")
        if not core or core.isdigit():
            return w
        lost = "�" in core
        # A valid word can still be damaged ("heef" for heeft): replace it only when it is rare in
        # Tweede ronde and a repaired form is common there.
        if self.known(core) and not lost and self.freq[core.lower()] > 1:
            return w
        cands = []
        if lost:
            for ins in self.INSERTS[:-2]:
                c = core.replace("�", ins)
                if self.known(c):
                    cands.append(c)
        else:
            for i in range(len(core) + 1):
                for ins in self.INSERTS:
                    # Only f-ligatures go missing: the inserted letters start with f or follow one.
                    if not ins.startswith("f") and core[i - 1:i].lower() != "f":
                        continue
                    c = core[:i] + ins + core[i:]
                    if self.known(c):
                        cands.append(c)
        if self.known(core) and not lost:
            cands = [c for c in cands if self.freq[c.lower()] >= 5]
            if not cands:
                return w
        if not cands:
            self.unknown[core] += 1
            return w.replace("�", "")
        best = min(cands, key=lambda c: (-self.freq[c.lower()], c.lower() not in self.preferred, len(c)))
        self.fixed[(core, best)] += 1
        return w.replace(core, best)

    def text(self, s: str) -> str:
        return TOKEN.sub(lambda m: self.word(m.group(0)), s)


# ---------------------------------------------------------------- word lists

def nva_words(pdf: Path) -> dict[int, list[dict]]:
    out = collections.defaultdict(list)
    for line in layout(pdf, 1, 999).splitlines():
        m = re.match(r"^\s*(\d+)\s+(\d+)\s{2,}(.+?)\s{2,}(.+?)\s*$", line)
        if m:
            out[int(m[1])].append({"n": int(m[2]), "nl": norm(m[3]).strip(), "en": norm(m[4]).strip()})
    return out


def twr_words(pdf: Path) -> dict[int, list[dict]]:
    out = collections.defaultdict(list)
    cols: dict[int, list] = {0: [], 1: []}
    lesson = {0: None, 1: None}
    text = layout(pdf, 2, 999)
    for page in text.split("\f"):
        for line in page.splitlines():
            segs = [(m.start(), m.group(0).strip()) for m in re.finditer(r"\S(?:.*?\S)?(?=\s{2,}|\s*$)", line)]
            if not segs or "Boom uitgevers" in line:
                continue
            for side in (0, 1):
                mine = [s for s in segs if (s[0] >= 45) == bool(side)]
                if mine:
                    cols[side].append([t for _, t in mine])
        # Left column of a page comes before its right column.
        for side in (0, 1):
            for parts in cols[side]:
                head = re.fullmatch(r"Les (\d+)", parts[0])
                if head:
                    lesson[0] = int(head[1])
                    parts = parts[1:]
                    if not parts:
                        continue
                if lesson[0] is None:
                    continue
                items = out[lesson[0]]
                if len(parts) == 1 and items and items[-1]["nl"].endswith("="):
                    items[-1]["nl"] = items[-1]["nl"][:-1].strip()
                    items[-1]["en"] = "= " + norm(parts[0])
                elif len(parts) == 1 and items and not items[-1]["en"]:
                    items[-1]["en"] = norm(parts[0])
                else:
                    items.append({"nl": norm(parts[0]), "en": norm(" ".join(parts[1:]))})
            cols[side] = []
    return out


# ---------------------------------------------------------------- lessons

def toc(book: str, pdf: Path) -> list[tuple[int, str, int]]:
    text = layout(pdf, 1, 12)
    pat = r"^\s*Les (\d+) (.+?)\s{2,}(\d+)\s*$" if book == "nva" else r"^\s*(\d+)\s{2,}(.+?)\s{2,}(\d+)\s*$"
    seen, out = set(), []
    for line in text.splitlines():
        m = re.match(pat, line)
        if m and int(m[1]) not in seen and int(m[1]) == len(out) + 1:
            seen.add(int(m[1]))
            out.append((int(m[1]), norm(m[2]).strip(), int(m[3])))
    return out


MARKERS = {
    "nva": {"TEST JEZELF": "gaps", "GEEF ANTWOORD": "questions", "SPREKEN": "speaking", "KIJK GOED": "grammar"},
    "twr": {"Geef antwoord": "questions", "Vul in": "fill", "Groepsdiscussie": "speaking", "Discussie": "speaking",
            "Twee aan twee": "speaking"},
}


def numbered(text: str, strict: bool = True) -> list[str]:
    """'1 Hoe laat? 2 Wat doe je om 8 uur? 3 ...' -> one item per number, counting up from the first
    number found (a later list may restart at 1). Strict: an item number follows a finished question,
    so "om 8 uur" and "groep 1 en 2" do not start items; where that finds no list (questions mixed with
    a table), plain counting is used. Text before the first number is an item of its own."""
    cands = [m for m in re.finditer(r"(?:^|\s)(\d+) (?=\S)", text)
             if not strict or not text[:m.start()].strip() or re.search(r"[?.!)’'”]$", text[:m.start()].strip())]
    if not cands:
        return numbered(text, False) if strict else ([text.strip()] if text.strip() else [])
    k, cuts = int(cands[0][1]), []
    for m in cands:
        if int(m[1]) == k or (strict and int(m[1]) == 1 and k > 3):  # a second list starts again at 1
            cuts.append(m.start())
            k = int(m[1]) + 1
    if strict and len(cuts) < 2:
        return numbered(text, False)
    bounds = ([0] if text[:cuts[0]].strip() else []) + cuts + [len(text)]
    return [text[x:y].strip() for x, y in zip(bounds, bounds[1:]) if text[x:y].strip()]


def paragraphs(lines, hanging=False) -> list[str]:
    """Join wrapped body lines. A new paragraph starts at an indent (with hanging=True: at a line back at
    the margin, as in NVA's dialogues) or a blank gap; an isolated line without closing punctuation is a
    figure title and is dropped."""
    margins = collections.defaultdict(lambda: 1e9)
    for page, x0, _, _ in lines:
        margins[page] = min(margins[page], x0)
    # Blocks are runs of lines without a blank gap. A block with no indented line is prose: only the
    # gaps split it, even in a book with hanging dialogue indents.
    block, blocks = 0, []
    for i, (page, x0, y0, t) in enumerate(lines):
        if i and (lines[i - 1][0] != page or y0 - lines[i - 1][2] > 26):
            block += 1
        blocks.append(block)
    indented_blocks = {b for b, (page, x0, _, _) in zip(blocks, lines) if x0 > margins[page] + 8}
    paras, cur = [], []
    for i, (page, x0, y0, t) in enumerate(lines):
        prev = lines[i - 1] if i else None
        nxt = lines[i + 1] if i + 1 < len(lines) else None
        near_prev = prev and prev[0] == page and y0 - prev[2] < 26
        near_next = nxt and nxt[0] == page and nxt[2] - y0 < 26
        if not near_prev and not near_next and not re.search(r"[.?!:;,'\"…»>]$", t):
            continue
        indented = x0 > margins[page] + 8
        # A line back at the margin opens a new turn only after a finished sentence (narration between
        # turns sits at the margin too, wrapped mid-sentence).
        turn = blocks[i] in indented_blocks and re.search(r"[.?!:\"”»…]$", cur[-1]) if cur else False
        if cur and ((indented != hanging and (not hanging or turn)) or (prev and prev[0] == page and y0 - prev[2] > 26)):
            paras.append(" ".join(cur))
            cur = []
        cur.append(t)
    if cur:
        paras.append(" ".join(cur))
    return paras


def lesson_lines(book: str, pdf: Path, first: int, last: int, body: float):
    """Body-size lines of a lesson as (page, x0, y0, text), with the section each belongs to."""
    out = []
    section = "text"
    for pi, page in enumerate(pages(pdf, first, last)):
        body_lines = [l for l in page if abs(l[2] - body) < 0.6]
        if not body_lines:
            continue
        margin = min(l[0] for l in body_lines)
        for x0, y0, h, t in page:
            if abs(h - body) < 0.6 and t in MARKERS[book]:
                section = MARKERS[book][t]
                continue
            if section == "grammar" and h < body + 2:
                out.append((section, pi, x0, y0, t))  # the grammar box mixes sizes
                continue
            if abs(h - body) >= 0.6:
                continue
            if book == "twr" and re.fullmatch(r"Grammatica \([\d, ]+\)|Grammatica", t):
                section = "grammar"
                out.append((section, pi, x0, y0, t))
                continue
            if re.fullmatch(r"[\d\s]+", t) or re.match(r"^Figuur \d", t):
                continue
            if section == "text" and x0 > margin + 40 and "___" not in t:
                continue  # figure labels
            out.append((section, pi, x0, y0, t))
    return out


def toks(s: str) -> list[str]:
    return re.findall(r"_+|[\wÀ-ÿ'�-]+", s)


def key(t: str) -> str:
    return t.lower().strip("-'")


def find_gaps(text: str, gap_text: str) -> list[list]:
    """Align the gap-fill version with the text. Returns per text token: [token, missing part or None]."""
    a, b = toks(text), toks(gap_text)
    ka = [key(t) for t in a]
    kb = ["<gap>" if "_" in t else key(t) for t in b]
    result = [[t, None] for t in a]
    sm = difflib.SequenceMatcher(None, ka, kb, autojunk=False)
    for op, i1, i2, j1, j2 in sm.get_opcodes():
        if op == "delete" and i2 - i1 <= 2:
            for i in range(i1, i2):
                result[i][1] = a[i]
        elif op == "replace":
            gb = b[j1:j2]
            if all("_" in g for g in gb) and len(gb) == i2 - i1:
                for i, g in zip(range(i1, i2), gb):
                    prefix = g.split("_")[0]
                    if a[i].lower().startswith(prefix.lower()):
                        result[i][1] = a[i][len(prefix):] if prefix else a[i]
    return result


def parse(book: str, root: Path, wordlist: Path) -> dict:
    pdf = root / "book.pdf"
    body = 16.7 if book == "nva" else 15.5
    lessons = toc(book, pdf)
    end_page = {"nva": 201, "twr": 223}[book]
    vocab = (nva_words if book == "nva" else twr_words)(root / "words-en.pdf")

    dictionary = {w.strip() for w in wordlist.read_text().splitlines()}
    preferred = set()
    for items in vocab.values():
        for it in items:
            preferred |= {key(t) for t in toks(it["nl"])}
    freq = collections.Counter(key(t) for t in toks(norm(layout(root.parent / "twr" / "book.pdf", 1, 999))))
    preferred |= set(freq)
    rep = Repair(dictionary | preferred, preferred, freq) if book == "nva" else None
    fix = (lambda s: rep.text(s)) if rep else (lambda s: s)

    out = []
    for idx, (n, title, start) in enumerate(lessons):
        stop = lessons[idx + 1][2] - 1 if idx + 1 < len(lessons) else end_page
        lines = lesson_lines(book, pdf, start, stop, body)
        sec = collections.defaultdict(list)
        for s, pi, x0, y0, t in lines:
            sec[s].append((pi, x0, y0, t))
        text_lines = sec["text"]
        title_fixed = fix(title)
        if book == "twr":
            # The gap version starts at the first blank, under a repeat of the title.
            cut = next((i for i, l in enumerate(text_lines) if "___" in l[3]), None)
            # The gap version opens with the title again, sometimes followed by a line without blanks.
            if cut:
                back = next((i for i in range(cut - 1, max(-1, cut - 4), -1) if text_lines[i][3] == title), None)
                if back is not None:
                    cut = back
            gaps_lines = [l for l in text_lines[cut:] if l[3] != title] if cut else []
            text_lines = text_lines[:cut] if cut else text_lines
        else:
            gaps_lines = sec["gaps"]
        paras = [fix(p) for p in paragraphs(text_lines, hanging=book == "nva")]
        if paras and paras[0].startswith("Les "):
            paras = paras[1:]
        # NVA marks dialogue turns with > and »: one turn per line.
        text = "\n".join(paras)
        text = re.sub(r"\s*[>»]\s*", "\n", text).strip()
        text = re.sub(r"\n+", "\n", text)
        gap_text = fix(" ".join(l[3] for l in gaps_lines))
        aligned = find_gaps(text, gap_text) if gap_text else []
        questions = numbered(fix(" ".join(l[3] for l in sec["questions"])))
        out.append({
            "n": n, "title": title_fixed, "pages": [start, stop], "text": text,
            "gap_count": sum(1 for g in aligned if g[1]),
            "blanks": gap_text.count("___") if book == "twr" else None,
            "gap_text": gap_text,
            "aligned": aligned,
            "questions": questions,
            "grammar": "\n".join(fix(l[3]) for l in sec["grammar"]),
            "fill": " ".join(l[3] for l in sec["fill"]),
            "words": vocab.get(n, []),
        })
    extra = {}
    if rep:
        extra = {"repairs": len(rep.fixed), "unknown": rep.unknown.most_common(80),
                 "fixed_sample": [f"{a}->{b} x{c}" for (a, b), c in rep.fixed.most_common(60)]}
    return {"book": book, "lessons": out, **extra}


if __name__ == "__main__":
    book, root, wl = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])
    data = parse(book, root, wl)
    (root / "parsed.json").write_text(json.dumps(data, ensure_ascii=False, indent=1))
    ls = data["lessons"]
    print(f"{book}: {len(ls)} lessons, {sum(len(l['words']) for l in ls)} words, "
          f"{sum(l['gap_count'] for l in ls)} gaps, {sum(len(l['questions']) for l in ls)} questions")
    for l in ls:
        if not l["words"] or l["gap_count"] < 8 or len(l["text"]) < 400:
            print("  check", l["n"], l["title"], len(l["text"]), l["gap_count"], len(l["words"]))
    if "unknown" in data:
        print("repairs", data["repairs"], "unknown", data["unknown"][:40])
        print(data["fixed_sample"][:40])
