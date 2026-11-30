#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# ///
"""Parse an OpenStax book from its CNXML source into objectives, lesson text and exercises with answers.

Usage: openstax.py <repo dir> <collection slug> <out.json>
Example: openstax.py staging/.../raw/src prealgebra-2e staging/.../parsed.json

No model is involved. Math (MathML) becomes plain text with Unicode where it is short (x², √x, 3/4).
"""
import json, re, sys
import xml.etree.ElementTree as ET

NS = {"c": "http://cnx.rice.edu/cnxml", "m": "http://www.w3.org/1998/Math/MathML",
      "col": "http://cnx.rice.edu/collxml", "md": "http://cnx.rice.edu/mdml"}
C, M = "{%s}" % NS["c"], "{%s}" % NS["m"]
SUP = str.maketrans("0123456789-+n", "⁰¹²³⁴⁵⁶⁷⁸⁹⁻⁺ⁿ")
SUB = str.maketrans("0123456789", "₀₁₂₃₄₅₆₇₈₉")
SPACED = {"+", "−", "-", "=", "<", ">", "≤", "≥", "≠", "≈", "×", "÷", "·", "⋅", "→"}


def local(e):
    return e.tag.split("}")[-1]


def atom(s):
    """True when s needs no parentheses as a fraction part or base."""
    return bool(re.fullmatch(r"[\w.,²³⁰¹⁴-⁹√]+|\(.*\)", s)) and not re.search(r"\).*\(", s)


def mm(e):
    """MathML element to plain text."""
    t = local(e)
    kids = [mm(k) for k in e]
    if t in ("mn", "mi", "mtext", "ms"):
        return (e.text or "").replace(" ", " ")
    if t == "mo":
        s = (e.text or "").strip()
        return f" {s} " if s in SPACED else (s + " " if s in (",", ";") else s)
    if t == "mspace":
        return " "
    if t == "mfrac":
        a, b = (kids + ["", ""])[:2]
        a, b = a.strip(), b.strip()
        simple = re.fullmatch(r"[\d.,]+|[A-Za-zα-ω][⁰¹²³⁴-⁹]*|\(.*\)", b) and not re.search(r"\).*\(", b)
        return f"{a if atom(a) else '(' + a + ')'}/{b if simple else '(' + b + ')'}"
    if t == "msup":
        a, b = kids[0].strip(), kids[1].strip()
        base = a if atom(a) else f"({a})"
        return base + (b.translate(SUP) if re.fullmatch(r"-?\d+|n", b) else f"^({b})")
    if t == "msub":
        a, b = kids[0].strip(), kids[1].strip()
        return a + (b.translate(SUB) if b.isdigit() else f"_{b}")
    if t == "msubsup":
        return f"{kids[0]}_{kids[1]}^({kids[2]})"
    if t == "msqrt":
        s = "".join(kids).strip()
        return "√" + (s if atom(s) else f"({s})")
    if t == "mroot":
        idx = kids[1].strip()
        return (idx.translate(SUP) if idx.isdigit() else f"({idx})") + "√" + f"({kids[0].strip()})"
    if t == "mfenced":
        o, c = e.get("open", "("), e.get("close", ")")
        return o + e.get("separators", ",").join(kids) + c
    if t in ("mtable",):
        return "; ".join(k.strip() for k in kids)
    if t in ("mtr", "mlabeledtr"):
        return " ".join(k.strip() for k in kids)
    if t in ("munder", "mover", "munderover"):
        return kids[0]
    if t in ("mphantom", "annotation", "annotation-xml"):
        return ""
    return "".join(kids)


def text(e):
    """CNXML element to plain text, with math converted. Lists become lines."""
    if e is None:
        return ""
    out = []

    def walk(n):
        t = local(n)
        if n.tag.startswith(M):
            if t == "math":
                out.append(re.sub(r"\s+", " ", mm(n)).strip())
            if n.tail: out.append(n.tail)
            return
        if t in ("media", "figure", "title", "label") and n is not e:
            if n.tail: out.append(n.tail)
            return
        if t in ("sup", "sub") and n is not e:
            s = "".join(n.itertext()).strip()
            ok = re.fullmatch(r"-?\d+" if t == "sup" else r"\d+", s)
            out.append(s.translate(SUP if t == "sup" else SUB) if ok else (f"^({s})" if t == "sup" else f"_{s}"))
            if n.tail: out.append(n.tail)
            return
        if t == "newline":
            out.append("\n")
        if t in ("item", "para") and out and not out[-1].endswith("\n"):
            out.append("\n")
        if n.text: out.append(n.text)
        for k in n: walk(k)
        if n is not e and n.tail: out.append(n.tail)

    walk(e)
    s = "".join(out)
    s = re.sub(r"[ \t ]+", " ", s)
    s = re.sub(r" *\n *", "\n", s)
    s = re.sub(r"(^|[\n(\[=,]\s?)− (?=[\w(√.])", r"\1−", s)  # unary minus
    return re.sub(r"\n{2,}", "\n", s).strip()


def has_media(e):
    return e is not None and (e.find(f".//{C}media") is not None or e.find(f".//{C}table") is not None)


def exercise(ex, instruction=""):
    prob, sol = ex.find(f"{C}problem"), ex.find(f"{C}solution")
    p = text(prob)
    if instruction:
        p = instruction + "\n" + p
    return {"id": ex.get("id"), "problem": p, "answer": text(sol),
            "has_media": has_media(prob)}


def parse_module(path):
    root = ET.parse(path).getroot()
    title = root.find(".//md:title", NS).text.strip()
    content = root.find(f"{C}content")
    objectives, extra = [], {"key_concepts": "", "howto": [], "pool": []}
    by_title = {}
    for sec in content.findall(f"{C}section"):
        cls = sec.get("class", "")
        st = sec.find(f"{C}title")
        st = st.text.strip() if st is not None and st.text else ""
        if cls == "key-concepts":
            extra["key_concepts"] = text(sec)
            continue
        if cls == "section-exercises":
            # Books in the college algebra bundle group exercises by type (Verbal, Algebraic...), not by
            # objective. Those go to a pool that build.py's assign step files under objectives.
            for sub in sec.findall(f"{C}section"):
                if sub.get("class") == "practice-perfect":
                    continue
                group = text(sub.find(f"{C}title")) if sub.find(f"{C}title") is not None else ""
                if group.strip().lower() == "technology":
                    continue  # needs a graphing calculator
                for n in sub.iter(f"{C}exercise"):
                    extra["pool"].append({**exercise(n), "group": group.strip()})
            for sub in sec.iter(f"{C}section"):
                if sub.get("class") != "practice-perfect":
                    continue
                current, instruction = None, ""
                for n in sub:
                    t = local(n)
                    if t == "para":
                        b = n.find(f"{C}emphasis[@effect='bold']")
                        if b is not None and (text(n) == text(b)):
                            current, instruction = by_title.get(text(b)), ""
                            continue
                        s = text(n)
                        if s.lower().startswith("in the following"):
                            instruction = s
                    elif t == "exercise" and current is not None:
                        current["practice"].append(exercise(n, instruction))
            continue
        if not st or cls:
            continue
        obj = {"title": st, "text": "", "examples": [], "tries": [], "practice": []}
        paras = []
        for n in sec.iter():
            t = local(n)
            if t == "para" and n.find(f".//{C}exercise") is None:
                paras.append(text(n))
            if t == "note" and {"howto", "how-to", "how-to-notitle"} & set(n.get("class", "").split()):
                extra["howto"].append(text(n))
        obj["text"] = "\n".join(p for p in paras if p)
        for ex in sec.iter(f"{C}example"):
            for e in ex.findall(f"{C}exercise"):
                obj["examples"].append(exercise(e))
        for note in sec.iter(f"{C}note"):
            if "try" in note.get("class", "").split():
                for e in note.findall(f"{C}exercise"):
                    obj["tries"].append(exercise(e))
        objectives.append(obj)
        by_title[st] = obj
    return {"title": title, "objectives": objectives, **extra}


def main(repo, slug, out):
    col = ET.parse(f"{repo}/collections/{slug}.collection.xml").getroot()
    chapters = []
    for sub in col.find("col:content", NS).findall("col:subcollection", NS):
        ch = {"title": sub.find("md:title", NS).text.strip(), "sections": []}
        for i, mod in enumerate(sub.find("col:content", NS).findall("col:module", NS)):
            if i == 0:
                continue  # chapter introduction, no objectives
            ch["sections"].append({"module": mod.get("document"),
                                   **parse_module(f"{repo}/modules/{mod.get('document')}/index.cnxml")})
        chapters.append(ch)
    book = {"slug": slug, "license": "CC BY-NC-SA 4.0, OpenStax", "chapters": chapters}
    json.dump(book, open(out, "w"), ensure_ascii=False, indent=1)
    objs = [o for c in chapters for s in c["sections"] for o in s["objectives"]]
    n = lambda k, f=lambda e: True: sum(1 for o in objs for e in o[k] if f(e))
    usable = lambda e: e["answer"] and not e["has_media"]
    print(f"{slug}: {len(chapters)} chapters, {sum(len(c['sections']) for c in chapters)} sections, {len(objs)} objectives")
    pool = [e for c in chapters for s in c["sections"] for e in s["pool"]]
    print(f"pool {len(pool)} ({sum(1 for e in pool if usable(e))} with answer and no figure)")
    print(f"examples {n('examples')}, try-its {n('tries')} ({n('tries', usable)} usable), "
          f"practice {n('practice')} ({n('practice', usable)} with answer and no figure)")


if __name__ == "__main__":
    main(*sys.argv[1:4])
