"""Multiple choice options for bundle exercises: rules where they are safe, Claude Haiku for the rest.

Each exercise without `choices` can get `"mc": {"prompt"?, "options": [correct, wrong, wrong, wrong]}`.
`rule(e, subject)` makes options for free (dictation spelling slips, single-number math answers).
`run(...)` sends the others to Haiku in batches and caches each batch's results per exercise id under
build/<course>/mc/, so reruns only do what is missing. `merged(...)` gives the mc data assemble writes.
"""
import concurrent.futures as cf
import glob
import hashlib
import json
import os
import random
import re
import time
from fractions import Fraction

MODEL = "claude-haiku-5-5"
BATCH = 20
MAX_LEN = 150

DICTATION = "Listen and write exactly what you hear."
GAPS = "Fill in the gaps."
WORD = re.compile(r"Write your own Dutch sentence with (the word for|the expression that means): (.+?)(?: \(a noun: with de or het\))?$")


def norm(s):
    s = s.replace("−", "-").replace("–", "-").replace("’", "'").lower()
    return re.sub(r"\s+", " ", re.sub(r"[.,;:!?\"'‘“”]", "", s)).strip()


def fixed_prompt(e):
    """The picking prompt for kinds whose wording the build knows, or None."""
    p = e["prompt"]
    if p == DICTATION:
        return "Which sentence did you hear?"
    if p.startswith(GAPS):
        return "Which words fill the gaps, in order?" + p[p.index("\n"):] if "\n" in p else None
    m = WORD.match(p)
    if m:
        what = "the word for" if m[1] == "the word for" else "the expression that means"
        return f"Which sentence uses {what} “{m[2]}” correctly?"
    return None


def valid(e, options, check_first=True):
    """4 distinct, non-empty, short options; the first one must not contradict the official answer."""
    if not isinstance(options, list) or len(options) != 4 or not all(isinstance(o, str) and o.strip() for o in options):
        return False
    options = [o.strip() for o in options]
    if any(len(o) > (260 if e["prompt"] == DICTATION else MAX_LEN) for o in options) or len({norm(o) for o in options}) != 4:
        return False
    ans = norm(re.sub(r"^For example: ", "", e["answer"]))
    if any(norm(o) == ans for o in options[1:]):
        return False  # a wrong option equal to the official answer
    if check_first and not WORD.match(e["prompt"]):
        first = norm(options[0])
        if not (first == ans or first in ans or ans in first):
            return False
    return True


# ---------------------------------------------------------------- rules

def _slips(word):
    """Spelling slips a listener could make in one Dutch word."""
    w, out = word, set()
    low = w.lower()
    if len(low) < 3 or not low.isalpha():
        return []
    if low.endswith("dt"):
        out |= {w[:-2] + "t", w[:-2] + "d"}
    elif low.endswith("d"):
        out.add(w[:-1] + "t")
    elif low.endswith("t") and len(low) > 3:
        out.add(w[:-1] + "d")
    for a, b in (("ij", "ei"), ("ei", "ij"), ("au", "ou"), ("ou", "au")):
        if a in low:
            i = low.index(a)
            out.add(w[:i] + b + w[i + 2:])
    for v in "aeou":
        if v * 2 in low:
            i = low.index(v * 2)
            out.add(w[:i] + w[i + 1:])
    m = re.search(r"([bcdfghjklmnpqrstvwxz])\1", low)
    if m:
        out.add(w[:m.start()] + w[m.start() + 1:])
    m = re.search(r"(?<=[aeiou])([klmnprst])(?=[aeiou])", low)
    if m and not re.search(r"[aeiou]{2}" + m[1], low[:m.end()]):
        out.add(w[:m.start()] + m[1] + w[m.start():])
    m = re.search(r"(?<![aeiou])([aou])([bdfgklmnprstvz])(e[nr]?)$", low)
    if m:
        i = m.start(1)
        out.add(w[:i] + m[1] + w[i:])
    if low.endswith("g") and not low.endswith("ng"):
        out.add(w[:-1] + "ch")
    if low.endswith("ch"):
        out.add(w[:-2] + "g")
    if low.startswith("v"):
        out.add(("F" if w[0].isupper() else "f") + w[1:])
    if low.startswith("z"):
        out.add(("S" if w[0].isupper() else "s") + w[1:])
    if "ie" in low:
        i = low.index("ie")
        out.add(w[:i] + w[i] + w[i + 2:])
    out = {x[0].upper() + x[1:] if w[0].isupper() else x for x in out if x}
    return sorted(x for x in out if x.lower() != low)


def dictation(e):
    s = e["answer"]
    rng = random.Random(e["id"])
    words = list(re.finditer(r"[A-Za-zÀ-ÿ]+", s))
    cands = [(m, alt) for m in words for alt in _slips(m.group(0))]
    rng.shuffle(cands)
    out, used = [], set()
    for m, alt in cands:  # one slip per option, each in a different word where possible
        if m.start() in used and len(used) < len(words):
            continue
        o = s[:m.start()] + alt + s[m.end():]
        if o not in out and o != s:
            out.append(o)
            used.add(m.start())
        if len(out) == 3:
            break
    return [s] + out if len(out) == 3 else None


NUM = re.compile(r"^(?P<pre>(?:[a-zA-Z] = )?\$?)(?P<num>[−-]?\d[\d,]*(?:\.\d+)?(?:/\d+)?)(?P<post>%?(?: [a-zA-Z²³ .]{1,24})?)$")


def _val(s):
    s = s.replace("−", "-").replace(",", "")
    return Fraction(s) if "/" in s else Fraction(s)


def _fmt(v, like):
    """v in the style of the original number string (decimals, fraction, thousands commas)."""
    neg = v < 0
    v = abs(v)
    if "/" in like and v.denominator != 1:
        s = f"{v.numerator}/{v.denominator}"
    elif v.denominator == 1:
        s = f"{v.numerator:,}" if "," in like else str(v.numerator)
    else:
        s = f"{float(v):.6f}".rstrip("0").rstrip(".")
        if float(s) != float(v):
            return None
    return ("−" if neg else "") + s


def number(e):
    m = NUM.match(e["answer"].strip())
    if not m or "ⓐ" in e["prompt"]:
        return None
    raw = m["num"]
    try:
        v = _val(raw)
    except (ValueError, ZeroDivisionError):
        return None
    rng = random.Random(e["id"])
    cands = []
    signed = v < 0 or re.search(r"[−-]\s?\d|negative|minus|opposite", e["prompt"])
    if signed and v != 0:
        cands.append(-v)
    if "/" in raw:
        n, d = (int(x) for x in raw.replace("−", "-").replace(",", "").split("/"))
        if d == 0:
            return None
        if n != 0:
            cands.append(Fraction(d, n))  # inverted
        cands += [Fraction(n + 1, d), Fraction(n, d + 1), Fraction(n - 1, d) if n - 1 else Fraction(n, d * 2)]
    elif "." in raw:
        cands += [v * 10, v / 10, v + Fraction(1, 10 ** len(raw.split(".")[1])) if "." in raw else v + 1]
    elif abs(v) >= 100:  # a slip in one of the leading digits, or a lost or added zero
        digits = [k for k, ch in enumerate(reversed(str(abs(v.numerator)))) if ch != "0"][-2:]
        cands += [v + 10 ** k for k in digits] + [v - 10 ** digits[-1], v * 10]
        if v % 10 == 0:
            cands.append(v / 10)
    else:
        cands += [v + 1, v - 1, v * 10, v + 10]
    seen, out = {v}, []
    for c in cands:
        if c in seen:
            continue
        f = _fmt(c, raw)
        if f is None:
            continue
        seen.add(c)
        out.append(m["pre"] + f + m["post"])
    if len(out) < 3:
        return None
    first = out[:1] if signed and v != 0 else []
    rest = out[len(first):]
    rng.shuffle(rest)
    return [e["answer"].strip()] + (first + rest)[:3]


def rule(e, subject):
    """Options from rules, or None when the exercise needs the model."""
    if e.get("choices"):
        return None
    if e["prompt"] == DICTATION:
        o = dictation(e)
    elif subject == "math":
        o = number(e)
    else:
        o = None
    if o and valid(e, o):
        mc = {"options": o}
        if fixed_prompt(e):
            mc["prompt"] = fixed_prompt(e)
        return mc
    return None


# ---------------------------------------------------------------- model

PROMPT = """You turn exercises from a self-study {what} course into multiple choice, so a learner can answer by tapping.
For each exercise write 4 short options: the correct answer FIRST, then 3 wrong ones.

Rules:
- The correct option means the same as the official answer (you may shorten it to just the answer, never change it).
- Wrong options are plausible common slips a learner makes: {slips}. Each must be clearly wrong; none may also be correct. All 4 distinct.
- Options are short: an answer, not working. At most 150 characters each. Keep the official answer's notation.
- Give only the answer, not the problem restated ("6", not "2 + 4 = 6"), unless the answer is itself an equation such as "x = 3" or "y = 2x + 1". Every wrong option must be false as an answer to this exercise, never a true statement about something else.{extra}
- prompt: usually null. Only when the exercise cannot be answered by picking (it asks to show working, explain, draw, model, or similar), give a picking version of it that keeps everything the learner needs: the numbers, the sentence, the question.
- If you cannot make a good set for an exercise, use "options": [] for it.

Exercises (n | exercise | official answer):
{items}

Reply with only this JSON, one entry per exercise, in order:
{{"items": [{{"n": 0, "prompt": null, "options": ["correct", "wrong", "wrong", "wrong"]}}]}}"""

MATH_SLIPS = "sign error, misplaced decimal point, wrong operation, an arithmetic slip, a dropped term or exponent, an inverted fraction"
DUTCH_SLIPS = ("the wrong article (de/het), a wrong verb ending (-t, -en, -d), the wrong verb or word order, a wrong preposition, "
               "an English-style construction, a near spelling")
DUTCH_EXTRA = """
- Instructions are English, content is Dutch. For "write your own Dutch sentence with the word for X": the correct option is a short, natural Dutch sentence that uses that word correctly (the official example sentence is fine); wrong options misuse it (wrong article, wrong form or ending, wrong word order) or use a different word.
- For gap texts: each option lists the missing words in order with their numbers, like "(1) tussen (2) de (3) voor"; wrong options change one or two of the words."""


def _fmt_item(n, e):
    p = re.sub(r"\s+", " ", e["prompt"])[:700]
    a = re.sub(r"\s+", " ", e["answer"])[:300]
    return f"{n} | {p} | {a}"


def ckey(e):
    """Cache key. Some bundles reuse an exercise id for two different exercises, so the text is part of it."""
    return e["id"] + ":" + hashlib.sha1((e["prompt"] + "|" + e["answer"]).encode()).hexdigest()[:10]


def _batch_id(batch):
    return hashlib.sha1("|".join(ckey(e) for e in batch).encode()).hexdigest()[:12]


def cache_dir(data, course):
    d = os.path.join(data, "build", course, "mc")
    os.makedirs(d, exist_ok=True)
    return d


def cached(data, course):
    """{ckey: mc dict, or None where the model's reply was dropped}."""
    out = {}
    for f in sorted(glob.glob(os.path.join(data, "build", course, "mc", "*.json"))):
        out.update(json.load(open(f))["results"])
    return out


def run(data, course, subject, exercises, claude, log, jobs=4, limit=None):
    """Haiku for exercises the rules cannot do. limit = number of batches this run."""
    done = cached(data, course)
    todo = [e for e in exercises if not e.get("choices") and rule(e, subject) is None and ckey(e) not in done]
    batches = [todo[i:i + BATCH] for i in range(0, len(todo), BATCH)]
    print(f"{course} mc: {len(exercises)} exercises, {len(done)} cached, {len(todo)} for the model "
          f"in {len(batches)} batches" + (f", running {limit}" if limit else ""), flush=True)
    if limit:
        batches = batches[:limit]
    what = "math" if subject == "math" else "Dutch (for an English speaker)"

    def one(batch):
        bid = _batch_id(batch)
        t0 = time.time()
        prompt = PROMPT.format(what=what, slips=MATH_SLIPS if subject == "math" else DUTCH_SLIPS,
                               extra="" if subject == "math" else DUTCH_EXTRA,
                               items="\n".join(_fmt_item(n, e) for n, e in enumerate(batch)))
        try:
            out, cost = claude(prompt, effort="low", model=MODEL)
        except Exception as err:  # noqa: BLE001 - not cached, so a rerun retries it
            log(course, "mc", bid, 0, t0, str(err)[:200])
            return 0, 0, 0.0
        got = {int(x["n"]): x for x in out.get("items", []) if isinstance(x, dict) and "n" in x}
        results, ok = {}, 0
        for n, e in enumerate(batch):
            x = got.get(n) or {}
            opts = [o.strip() for o in x.get("options") or [] if isinstance(o, str)]
            if valid(e, opts):
                mc = {"options": opts}
                p = fixed_prompt(e) or (x.get("prompt") or "").strip()
                if p:
                    mc["prompt"] = p
                results[ckey(e)] = mc
                ok += 1
            else:
                results[ckey(e)] = None
        json.dump({"batch": bid, "results": results}, open(os.path.join(cache_dir(data, course), bid + ".json"), "w"),
                  ensure_ascii=False, indent=1)
        log(course, "mc", bid, cost, t0, "" if ok == len(batch) else f"{len(batch) - ok} dropped")
        return ok, len(batch), cost

    total = [0, 0, 0.0]
    with cf.ThreadPoolExecutor(jobs) as ex:
        for ok, n, cost in ex.map(one, batches):
            total = [total[0] + ok, total[1] + n, total[2] + cost]
    print(f"{course} mc: {total[0]}/{total[1]} kept, ${total[2]:.4f} this run", flush=True)


def merged(data, course, subject, exercises):
    """Adds "mc" to each exercise without choices where a rule or the cache has options. Returns counts."""
    done, n_rule, n_model = cached(data, course), 0, 0
    for e in exercises:
        if e.get("choices"):
            continue
        mc = rule(e, subject)
        if mc:
            n_rule += 1
        else:
            mc = done.get(ckey(e))
            n_model += bool(mc)
        if mc:
            e["mc"] = mc
    return {"mc_rule": n_rule, "mc_model": n_model}
