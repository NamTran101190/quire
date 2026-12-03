#!/usr/bin/env python3
"""Build Quire's Dutch courses from the parsed Delftse methode books.

Usage: delft_build.py audio|grammar|mc|assemble|all [--book nva|twr] [--jobs N] [--limit N]

  audio     re-encode each lesson MP3 to mono AAC (staging/curriculum/dutch/<book>/m4a/)
  grammar   Opus writes each lesson's grammar lesson and exercises and solves the book's gap texts
            that the parser could not answer; a second, blind Opus solve keeps only answers both agree on
  extra     Opus answers the textbook's closed questions, adds closed questions on the text and 8 more grammar
            exercises per lesson; a blind second solve keeps only answers both agree on
  deep      Opus makes each lesson complete and mostly multiple choice: facts for every word (de/het, plural, verb
            forms, with wrong options), comprehension covering every paragraph, every grammar point (10+ exercises);
            a blind Sonnet solve keeps only what it agrees with. Meaning questions come from the word list, no model
  mc        multiple choice options, Haiku for what the rules cannot do (~20 exercises per call, --limit = batches)
  assemble  write <book>.quire.json: per lesson a words, a gap-fill, a grammar and a dictation skill; stage the
            PDFs in build/<book>/files/ for copying to the iPad

Inputs: <book>/parsed.json (delft.py), <book>/whisper/lesNN.json (mlx_whisper with word timestamps).
Costs go to staging/curriculum/build/<book>/runs.tsv.
"""
import argparse
import concurrent.futures as cf
import difflib
import json
from collections import Counter
import os
import re
import subprocess
import sys
import time
import uuid

sys.path.insert(0, os.path.dirname(__file__))
from build import REPO, claude  # noqa: E402
import mc  # noqa: E402

DATA = os.path.join(REPO, "staging", "curriculum")
DUTCH = os.path.join(DATA, "dutch")
NS = uuid.UUID("3b7c1f52-8a41-4e8e-9b0e-5d2a6c0f9e17")

BOOKS = {
    "nva": {"title": "Nederlands voor anderstaligen", "short": "", "grammar_pages": (202, 244),
            "credit": "Delftse methode: Nederlands voor anderstaligen (Boom, 2018). Personal copy.", "version": 7},
    "twr": {"title": "Tweede ronde", "short": "TR ", "grammar_pages": (14, 35),
            "credit": "Delftse methode: Tweede ronde (Boom, 2016). Personal copy.", "version": 7},
}


def load(book):
    data = json.load(open(os.path.join(DUTCH, book, "parsed.json")))
    if book == "nva":
        for lesson in data["lessons"]:
            audio_fixes(book, lesson)
    return data


def audio_fixes(book, lesson):
    """Where the ligature repair guessed wrong (hoeft for hoef), the audio says which word it is: take the
    transcript's word when the two differ only in letters a lost ligature could hold."""
    path = os.path.join(DUTCH, book, "whisper", f"les{lesson['n']:02d}.json")
    if not os.path.exists(path):
        return
    heard = [w["word"].strip().strip(".,?!:;\"'") for s in json.load(open(path))["segments"] for w in s.get("words", [])]
    spans = list(TOK.finditer(lesson["text"]))
    words = [m.group(0) for m in spans]
    bare = lambda w: re.sub(r"[ftijl]", "", w.lower())
    fixes = {}
    sm = difflib.SequenceMatcher(None, [key(w) for w in words], [key(w) for w in heard], autojunk=False)
    for op, i1, i2, j1, j2 in sm.get_opcodes():
        a, b = words[i1:i2], heard[j1:j2]
        if op == "replace" and len(a) == len(b) == 1 and "f" in (a[0] + b[0]).lower() and \
                bare(a[0]) == bare(b[0]) and not b[0].isdigit():
            fixes[i1] = b[0].capitalize() if a[0][0].isupper() else b[0].lower()
    text = lesson["text"]
    for i in sorted(fixes, reverse=True):  # only at the positions that disagree with the audio
        m = spans[i]
        text = text[:m.start()] + fixes[i] + text[m.end():]
        pair = lesson["aligned"][i] if i < len(lesson["aligned"]) else None
        if pair and pair[0] == m.group(0):
            pair[1] = fixes[i] if pair[1] == pair[0] else pair[1]
            pair[0] = fixes[i]
    lesson["text"] = text


def outdir(book, *parts):
    d = os.path.join(DATA, "build", book, *parts)
    os.makedirs(d, exist_ok=True)
    return d


def log(book, step, name, cost, t0, err=""):
    with open(os.path.join(outdir(book), "runs.tsv"), "a") as f:
        f.write("\t".join([time.strftime("%Y-%m-%d %H:%M:%S"), step, name, f"{cost:.4f}",
                           f"{time.time() - t0:.0f}s", err or "ok"]) + "\n")


# ---------------------------------------------------------------- audio

def cmd_audio(book):
    src, dst = os.path.join(DUTCH, book, "audio"), os.path.join(DUTCH, book, "m4a")
    os.makedirs(dst, exist_ok=True)
    for f in sorted(os.listdir(src)):
        out = os.path.join(dst, f.replace(".mp3", ".m4a"))
        if not os.path.exists(out):
            subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(src, f), "-ac", "1", "-c:a", "aac",
                            "-b:a", "48k", out], check=True)
    print(book, "audio", len(os.listdir(dst)), "files")


# ---------------------------------------------------------------- grammar

def grammar_sections(book):
    """Grammar chapter split into numbered sections (layout text)."""
    first, last = BOOKS[book]["grammar_pages"]
    text = subprocess.run(["pdftotext", "-layout", "-f", str(first), "-l", str(last),
                           os.path.join(DUTCH, book, "book.pdf"), "-"], capture_output=True, text=True).stdout
    text = text.replace("\f", "\n")
    secs, cur = {}, None
    for line in text.splitlines():
        m = re.match(r"^(\d{1,2}) (\S.{0,70})$", line)
        if m and (cur is None or int(m[1]) == cur + 1):
            cur = int(m[1])
            secs[cur] = [line]
        elif cur is not None:
            secs[cur].append(line)
    return {k: "\n".join(v).strip() for k, v in secs.items()}


def refs(lesson, book):
    """Grammar section numbers a lesson's box points to."""
    nums = re.findall(r"[Gg]rammatica\s*\(?([\d, en]+)\)?", lesson["grammar"])
    return sorted({int(n) for group in nums for n in re.findall(r"\d+", group)})


def blanks(text):
    return len(re.findall(r"_{3,}", text))


GRAMMAR_PROMPT = """You are writing part of a self-study Dutch course for an adult English speaker, built on the Delft method textbook "{book}", lesson {n}: "{title}".

The lesson text (Dutch):
{text}

The textbook's grammar box for this lesson (extracted from a table layout; columns may be scrambled):
{box}

The grammar sections it refers to:
{sections}
{extra}
Write:
- title: the grammar point in a few words of English, e.g. "Perfect tense: hebben or zijn".
- summary: one sentence saying what the learner can do after this.
- lesson: "rule" (2 to 4 plain English sentences, Dutch examples in single quotes), "why" (one sentence on when it matters), "example" ({{"problem": "...", "steps": ["1 to 3 short lines"], "answer": "..."}}, built on a sentence from the lesson text), "mistake" (the most common learner error and how to avoid it).
- exercises: 8 short exercises on this grammar point. Instructions in English, content in Dutch. Each is answered by handwriting one word or one short sentence and has exactly one correct answer (say which form or word order you want, so no other answer is right). Use words from this lesson and earlier ones. Mix: write the right form, transform a sentence, correct an error. Difficulty: two at 2, four at 3, two at 4. "hint": a nudge that does not give the answer away.
{extra_rule}
Reply with only this JSON:
{{"title": "...", "summary": "...", "lesson": {{"rule": "...", "why": "...", "example": {{"problem": "...", "steps": ["..."], "answer": "..."}}, "mistake": "..."}},
 "exercises": [{{"prompt": "...", "answer": "...", "hint": "...", "difficulty": 3}}]{extra_json}}}"""

FILL_PART = """
The textbook's gap exercise "{name}" (blanks are _____; a blank right after letters, like kinder_____, wants only the rest of that word):
{gaps}
"""

VERIFY_PROMPT = """Answer these Dutch exercises from a course on the Delft method textbook "{book}", lesson {n}.

The lesson text (Dutch):
{text}

Exercises (answer each with the single expected word or short sentence, nothing else):
{exercises}
{extra}
Reply with only this JSON:
{{"exercises": ["answer 1", "answer 2", ...]{extra_json}}}"""


def same(a, b):
    f = lambda s: re.sub(r"[^\w' ]", "", s.lower().replace("’", "'")).split()
    return f(a) == f(b)


def grammar_one(book, lesson, sections):
    path = os.path.join(outdir(book, "grammar"), f"{lesson['n']:02d}.json")
    if os.path.exists(path):
        return 0.0
    t0 = time.time()
    extras, extra_rule, extra_json = [], [], []
    tasks = {}
    if book == "twr" and blanks(lesson["fill"]):
        tasks["fill"] = lesson["fill"]
    if lesson["gap_count"] == 0 and blanks(lesson["gap_text"]):
        tasks["gaps"] = lesson["gap_text"]
    for k, gaps in tasks.items():
        name = "Vul in" if k == "fill" else "the lesson text with gaps"
        extras.append(FILL_PART.format(name=name, gaps=gaps))
        extra_rule.append(f'- {k}: the answer to each blank of {name}, in order ({blanks(gaps)} blanks). Use the lesson text.')
        extra_json.append(f', "{k}": ["answer to blank 1", "..."]')
    secs = "\n\n".join(sections[r] for r in refs(lesson, book) if r in sections) or "(none named)"
    prompt = GRAMMAR_PROMPT.format(book=BOOKS[book]["title"], n=lesson["n"], title=lesson["title"], text=lesson["text"],
                                   box=lesson["grammar"] or "(none)", sections=secs, extra="".join(extras),
                                   extra_rule="\n".join(extra_rule), extra_json="".join(extra_json))
    cost = 0.0
    try:
        out, c = claude(prompt, "medium")
        cost += c
        exs = out.get("exercises", [])
        vextra = "".join(FILL_PART.format(name="Vul in" if k == "fill" else "the lesson text with gaps", gaps=g)
                         for k, g in tasks.items())
        vjson = "".join(f', "{k}": ["answer to blank 1", "..."]' for k in tasks)
        check, c = claude(VERIFY_PROMPT.format(
            book=BOOKS[book]["title"], n=lesson["n"], text=lesson["text"],
            exercises="\n".join(f"{i + 1}. {e['prompt']}" for i, e in enumerate(exs)),
            extra=vextra, extra_json=vjson), "low")
        cost += c
        theirs = check.get("exercises", [])
        out["exercises"] = [e for i, e in enumerate(exs) if i < len(theirs) and same(e["answer"], theirs[i])]
        out["dropped"] = len(exs) - len(out["exercises"])
        for k in tasks:
            a, b = out.get(k, []), check.get(k, [])
            # Keep a blank's answer only when both solves agree; None marks a blank left out.
            out[k] = [x if i < len(b) and same(x, b[i]) else None for i, x in enumerate(a)] \
                if len(a) == blanks(tasks[k]) else []
            out[k + "_text"] = tasks[k]
        out["n"] = lesson["n"]
        json.dump(out, open(path, "w"), ensure_ascii=False, indent=1)
        log(book, "grammar", str(lesson["n"]), cost, t0)
    except Exception as e:  # noqa: BLE001
        log(book, "grammar", str(lesson["n"]), cost, t0, str(e)[:200])
    return cost


def cmd_grammar(book, jobs, limit=None):
    data, sections = load(book), grammar_sections(book)
    lessons = data["lessons"][:limit] if limit else data["lessons"]
    total = 0.0
    with cf.ThreadPoolExecutor(jobs) as ex:
        for c in ex.map(lambda l: grammar_one(book, l, sections), lessons):
            total += c
    done = len(os.listdir(outdir(book, "grammar")))
    print(f"{book} grammar: {done}/{len(data['lessons'])} lessons, ${total:.2f} this run")


# ---------------------------------------------------------------- extra exercises

EXTRA_PROMPT = """You are adding practice to a self-study Dutch course for an adult English speaker, built on the Delft method textbook "{book}", lesson {n}: "{title}".

The lesson text (Dutch):
{text}

The textbook's questions on this lesson ("Vragen"):
{questions}

Grammar point already practised: {grammar}
Its existing exercises (do not repeat them):
{existing}

Write three lists. Every item must have exactly one correct short answer, so it can be checked without judgement.
- book_questions: for each textbook question above, in order, {{"closed": true/false, "answer": "..."}}. A question is closed when the lesson text alone gives its answer (who, where, when, what happened); answer it in a few Dutch words from the text. It is open when it asks about the learner's own life, opinion or experience: set closed false and answer "".
- comprehension: {need} more closed questions on the lesson text, in Dutch, each answered by a few words found in the text. Do not repeat the textbook's questions. Spread them over the whole text.
- grammar: 8 more exercises on the grammar point, different from the existing ones. Instructions in English, content in Dutch, using words from this lesson. Each is answered by one word or one short sentence, and the prompt says exactly which form or word order is wanted. Difficulty: two at 2, four at 3, two at 4. "hint": a nudge that does not give the answer away.

Reply with only this JSON:
{{"book_questions": [{{"closed": true, "answer": "..."}}],
 "comprehension": [{{"question": "...", "answer": "..."}}],
 "grammar": [{{"prompt": "...", "answer": "...", "hint": "...", "difficulty": 3}}]}}"""


def extra_one(book, lesson):
    """The lesson's closed textbook questions, more closed questions on the text, and 8 more grammar
    exercises. A second, blind Opus solve keeps only the answers both agree on."""
    path = os.path.join(outdir(book, "extra"), f"{lesson['n']:02d}.json")
    if os.path.exists(path):
        return 0.0
    g = os.path.join(outdir(book, "grammar"), f"{lesson['n']:02d}.json")
    gram = json.load(open(g)) if os.path.exists(g) else {}
    qs = [re.sub(r"^\d+\s*", "", q).strip() for q in lesson["questions"]]
    t0, cost = time.time(), 0.0
    try:
        out, c = claude(EXTRA_PROMPT.format(
            book=BOOKS[book]["title"], n=lesson["n"], title=lesson["title"], text=lesson["text"],
            questions="\n".join(f"{i + 1}. {q}" for i, q in enumerate(qs)) or "(none)",
            grammar=gram.get("title", "(none)"),
            existing="\n".join(f"- {e['prompt']}" for e in gram.get("exercises", [])) or "(none)",
            need=max(3, 6 - len(qs))), "medium")
        cost += c
        bq = out.get("book_questions", [])
        closed = [(q, a["answer"]) for q, a in zip(qs, bq) if a.get("closed") and a.get("answer")] if len(bq) == len(qs) else []
        items = [(q, a, "q") for q, a in closed] + [(x["question"], x["answer"], "c") for x in out.get("comprehension", [])] \
            + [(x["prompt"], x["answer"], "g") for x in out.get("grammar", [])]
        check, c = claude(VERIFY_PROMPT.format(
            book=BOOKS[book]["title"], n=lesson["n"], text=lesson["text"],
            exercises="\n".join(f"{i + 1}. {q}" for i, (q, _, _) in enumerate(items)), extra="", extra_json=""), "low")
        cost += c
        theirs = check.get("exercises", [])
        kept = [i for i, (_, a, _) in enumerate(items) if i < len(theirs) and same(a, theirs[i])]
        grammar = {x["prompt"]: x for x in out.get("grammar", [])}
        res = {"n": lesson["n"], "questions": [], "grammar": [], "dropped": len(items) - len(kept)}
        for i in kept:
            q, a, kind = items[i]
            if kind == "g":
                res["grammar"].append(grammar[q])
            else:
                res["questions"].append({"question": q, "answer": a, "book": kind == "q"})
        json.dump(res, open(path, "w"), ensure_ascii=False, indent=1)
        log(book, "extra", str(lesson["n"]), cost, t0)
    except Exception as e:  # noqa: BLE001
        log(book, "extra", str(lesson["n"]), cost, t0, str(e)[:200])
    return cost


def cmd_extra(book, jobs, limit=None):
    lessons = load(book)["lessons"]
    lessons = lessons[:limit] if limit else lessons
    with cf.ThreadPoolExecutor(jobs) as ex:
        total = sum(ex.map(lambda l: extra_one(book, l), lessons))
    print(f"{book} extra: {len(os.listdir(outdir(book, 'extra')))}/42 lessons, ${total:.2f} this run")


# ---------------------------------------------------------------- deep (complete coverage, mostly multiple choice)

DEEP_PROMPT = """You are making a self-study Dutch course thorough and demanding, for an adult English speaker. It is built
on the Delft method textbook "{book}", lesson {n}: "{title}". Most exercises are multiple choice, graded on the device;
make the wrong options plausible: the mistakes a learner at this level really makes, never silly ones.

The lesson text (Dutch):
{text}

The textbook's questions on the text:
{questions}

The lesson's grammar box (from a table layout; columns may be scrambled):
{box}

The grammar sections it refers to:
{sections}

The lesson's new words (Dutch: English):
{words}

Write three lists.
1. words: for EVERY word above, in order: "nl" (as given), "pos" (noun, verb, adjective, adverb, phrase or other).
   Nouns: "article" (de or het) and "plural" with "plural_wrong" (3 wrong plurals). Leave the plural out for nouns with
   none. Verbs: "infinitive", "past" (simple past singular) with "past_wrong" (3), and "perfect" (auxiliary + past
   participle, e.g. "heeft gewerkt", "is gegaan") with "perfect_wrong" (3, including the wrong auxiliary). Others: just
   nl and pos. For a separable verb or phrase, give the verb's own forms.
2. comprehension: multiple-choice questions in Dutch that together cover EVERY paragraph of the text (at least two per
   paragraph, more for long ones), plus every textbook question that the text alone answers. Ask about facts, reasons,
   times, people, sequence, and what words in context mean. 4 options each, the right one first.
3. grammar: EVERY grammar point in the box and its sections, each with at least 10 exercises, from easy to hard.
   Instructions in English, content in Dutch, using this lesson's words. At least 7 per point are multiple choice
   ("mc": 4 options, right one first: choose the form, the word order, the correct sentence, the error). The rest are
   written ("write"): rewrite or correct a sentence, with exactly one correct answer (say which form or order is wanted).
   Difficulty 2 to 4, at least a third at 4 (several changes at once, or a trap).

Reply with only this JSON:
{{"words": [{{"nl": "...", "pos": "noun", "article": "de", "plural": "...", "plural_wrong": ["...", "...", "..."]}},
            {{"nl": "...", "pos": "verb", "infinitive": "...", "past": "...", "past_wrong": ["..."], "perfect": "...", "perfect_wrong": ["..."]}}],
 "comprehension": [{{"question": "...", "options": ["right", "wrong", "wrong", "wrong"]}}],
 "grammar": [{{"point": "short English title", "exercises": [
    {{"type": "mc", "prompt": "...", "options": ["right", "...", "...", "..."], "difficulty": 3}},
    {{"type": "write", "prompt": "...", "answer": "...", "hint": "a nudge, not the answer", "difficulty": 4}}]}}]}}"""

DEEP_CHECK = """Solve these Dutch exercises on the Delft method textbook "{book}", lesson {n}, without help.

The lesson text (Dutch):
{text}

A. For each word, give its facts: nouns "article" and "plural" (null if none); verbs "past" (simple past singular)
   and "perfect" (auxiliary + participle, e.g. "heeft gewerkt"). Others: {{}}.
{words}

B. Multiple choice: give the number of the right option (options are numbered from 0).
{mcs}

C. Write the single expected answer.
{writes}

Reply with only this JSON:
{{"words": [{{"article": "de", "plural": "..."}}, {{"past": "...", "perfect": "..."}}, {{}}],
 "mc": [0, 2], "write": ["..."]}}"""


def deep_one(book, lesson, sections):
    """Complete practice for one lesson: word facts (article, plural, verb forms), comprehension over every paragraph,
    every grammar point. Opus writes; a blind Sonnet solve keeps only what it agrees with."""
    path = os.path.join(outdir(book, "deep"), f"{lesson['n']:02d}.json")
    if os.path.exists(path):
        return 0.0
    t0, cost = time.time(), 0.0
    qs = [re.sub(r"^\d+\s*", "", q).strip() for q in lesson["questions"]]
    secs = "\n\n".join(sections[r] for r in refs(lesson, book) if r in sections) or "(none named)"
    try:
        out, c = claude(DEEP_PROMPT.format(
            book=BOOKS[book]["title"], n=lesson["n"], title=lesson["title"], text=lesson["text"],
            questions="\n".join(f"{i + 1}. {q}" for i, q in enumerate(qs)) or "(none)", box=lesson["grammar"] or "(none)",
            sections=secs, words="\n".join(f"{w['nl']}: {w['en']}" for w in lesson["words"])), "medium")
        cost += c
        words = out.get("words", [])
        mcs = [("c", x) for x in out.get("comprehension", []) if len(x.get("options", [])) == 4] + \
              [("g", x, g["point"]) for g in out.get("grammar", []) for x in g.get("exercises", [])
               if x.get("type") == "mc" and len(x.get("options", [])) == 4]
        writes = [(x, g["point"]) for g in out.get("grammar", []) for x in g.get("exercises", [])
                  if x.get("type") == "write" and x.get("answer")]
        # The checker sees options in a shuffled order, so "right one first" cannot leak.
        orders = [sorted(range(4), key=lambda i, k=f"{lesson['n']}{j}": uuid.uuid5(NS, f"{k}{i}").hex) for j in range(len(mcs))]
        mc_lines = "\n".join(f"{j + 1}. {m[1].get('question') or m[1].get('prompt')}\n" +
                             "\n".join(f"   {i}) {m[1]['options'][o]}" for i, o in enumerate(orders[j])) for j, m in enumerate(mcs))
        check, c = claude(DEEP_CHECK.format(
            book=BOOKS[book]["title"], n=lesson["n"], text=lesson["text"],
            words="\n".join(f"{i + 1}. {w['nl']} ({w.get('pos', '')})" for i, w in enumerate(words)),
            mcs=mc_lines or "(none)", writes="\n".join(f"{i + 1}. {x['prompt']}" for i, (x, _) in enumerate(writes)) or "(none)"),
            "medium", model="claude-sonnet-5-5")
        cost += c
        cw, cm, cx = check.get("words", []), check.get("mc", []), check.get("write", [])
        res = {"n": lesson["n"], "words": [], "comprehension": [], "grammar": [], "dropped": 0}
        for i, w in enumerate(words):
            theirs = cw[i] if i < len(cw) and isinstance(cw[i], dict) else {}
            keep = {"nl": w.get("nl", ""), "pos": w.get("pos", "")}
            for f in ("article", "plural", "past", "perfect"):
                if w.get(f):
                    if theirs.get(f) and same(w[f], theirs[f]) and w[f] not in (w.get(f + "_wrong") or []):
                        keep[f] = w[f]
                        if f + "_wrong" in w:
                            keep[f + "_wrong"] = [x for x in w[f + "_wrong"] if not same(x, w[f])][:3]
                    else:
                        res["dropped"] += 1
            res["words"].append(keep)
        for j, m in enumerate(mcs):
            if j < len(cm) and isinstance(cm[j], int) and 0 <= cm[j] < 4 and orders[j][cm[j]] == 0:
                if m[0] == "c":
                    res["comprehension"].append(m[1])
                else:
                    res["grammar"].append({**m[1], "point": m[2]})
            else:
                res["dropped"] += 1
        for i, (x, point) in enumerate(writes):
            if i < len(cx) and same(x["answer"], str(cx[i])):
                res["grammar"].append({**x, "point": point})
            else:
                res["dropped"] += 1
        json.dump(res, open(path, "w"), ensure_ascii=False, indent=1)
        log(book, "deep", str(lesson["n"]), cost, t0)
    except Exception as e:  # noqa: BLE001
        log(book, "deep", str(lesson["n"]), cost, t0, str(e)[:200])
    return cost


def cmd_deep(book, jobs, limit=None):
    data, sections = load(book), grammar_sections(book)
    lessons = data["lessons"][:limit] if limit else data["lessons"]
    with cf.ThreadPoolExecutor(jobs) as ex_:
        total = sum(ex_.map(lambda l: deep_one(book, l, sections), lessons))
    print(f"{book} deep: {len(os.listdir(outdir(book, 'deep')))}/{len(data['lessons'])} lessons, ${total:.2f} this run")


def choice(book, skill, difficulty, prompt, right, wrong, seed):
    """A multiple-choice exercise, graded on the device: options shuffled stably, the right one's index kept."""
    opts = [right] + [w for w in wrong if w and w != right][:3]
    order = sorted(range(len(opts)), key=lambda i: uuid.uuid5(NS, f"{seed}|{i}").hex)
    e = ex(book, skill, difficulty, prompt, right, seed=seed)
    e["choices"], e["correct"] = [opts[i] for i in order], order.index(0)
    return e


def shown(text, field):
    """A word-list entry as an option: 'huisvrouw (de)' -> 'de huisvrouw'; 'x = y' keeps x; '= meaning' drops '='."""
    t = text.strip()
    if field == "nl":
        t = article(t.split(" = ")[0].strip())[0]
    return t.lstrip("= ").strip()


def deep_exercises(book, lesson, deep, k_words, k_text, k_gram, all_words):
    """Multiple choice for every word (meaning both ways, de/het, plural, verb forms), comprehension, grammar."""
    out, n = [], lesson["n"]
    words = [w for w in lesson["words"] if w["nl"].strip() and w["en"].strip()]
    facts = {f["nl"]: f for f in deep.get("words", [])}
    clean = lambda w: w["nl"].strip() and w["en"].strip() and " = " not in w["en"]  # "x = y" in English: a wrapped line
    pool = [w for w in all_words if clean(w)]

    def others(w, field, k=3):
        near = sorted((x for x in pool if x[field].strip().lower() != w[field].strip().lower()),
                      key=lambda x: (abs(x.get("n", 0) - w.get("n", 0)), uuid.uuid5(NS, x["nl"] + w["nl"]).hex))
        seen, got = set(), []
        for x in near:
            v = shown(x[field], field)
            if v.lower() not in seen and v.lower() != shown(w[field], field).lower():
                seen.add(v.lower()); got.append(v)
            if len(got) == k:
                break
        return got

    for w in words:
        nl, en = w["nl"].strip(), shown(w["en"], "en")
        word = shown(nl, "nl")
        if clean(w):
          out.append(choice(book, k_words, 2, f"What does ‘{word}’ mean?", en, others(w, "en"), f"mean|{n}|{nl}"))
          out.append(choice(book, k_words, 2, f"Which Dutch word means ‘{en}’?", word, others(w, "nl"), f"nl|{n}|{nl}"))
        f = facts.get(w["nl"], {})
        bare = re.sub(r"^(de|het) ", "", word)
        if f.get("article"):
            out.append(choice(book, k_words, 2, f"De or het: ___ {bare}", f["article"], ["het" if f["article"] == "de" else "de"],
                              f"art|{n}|{nl}"))
        if f.get("plural") and len(f.get("plural_wrong", [])) >= 2:
            out.append(choice(book, k_words, 3, f"The plural of ‘{bare}’", f["plural"], f["plural_wrong"], f"pl|{n}|{nl}"))
        if f.get("past") and len(f.get("past_wrong", [])) >= 2:
            out.append(choice(book, k_words, 3, f"Simple past, singular (ik/hij): ‘{f.get('infinitive') or bare}’",
                              f["past"], f["past_wrong"], f"past|{n}|{nl}"))
        if f.get("perfect") and len(f.get("perfect_wrong", [])) >= 2:
            out.append(choice(book, k_words, 4, f"Perfect tense, with hij: ‘{f.get('infinitive') or bare}’",
                              f["perfect"], f["perfect_wrong"], f"perf|{n}|{nl}"))
    for q in deep.get("comprehension", []):
        out.append(choice(book, k_text, 3, q["question"], q["options"][0], q["options"][1:], f"comp|{n}|{q['question']}"))
    if k_gram:
        for x in deep.get("grammar", []):
            prompt = f"{x['point']}: {x['prompt']}"
            d = max(2, min(4, int(x.get("difficulty", 3))))
            if x.get("type") == "mc":
                out.append(choice(book, k_gram, d, prompt, x["options"][0], x["options"][1:], f"gmc|{n}|{x['prompt']}"))
            else:
                out.append(ex(book, k_gram, d, prompt, x["answer"], x.get("hint", ""), f"gw|{n}|{x['prompt']}"))
    return out


# ---------------------------------------------------------------- assemble

TOK = re.compile(r"_+|[\wÀ-ÿ'-]+")


def toks(s):
    return TOK.findall(s)


def key(t):
    return t.lower().strip("-'")


def sentences(text):
    out = []
    text = re.sub(r"(?<![.?!:\"'”])\n", " ", text)  # a turn wrapped onto the next line
    for para in text.split("\n"):
        out += [s for s in re.split(r"(?<=[.?!])\s+(?=[\"'‘“A-ZÀ-Ý0-9])", para.strip()) if re.search(r"\w", s)]
    return out


def timings(book, n, sents):
    """Each sentence's (start, end) in the lesson audio, or None where the audio does not match the text."""
    path = os.path.join(DUTCH, book, "whisper", f"les{n:02d}.json")
    if not os.path.exists(path):
        return [None] * len(sents)
    words = [w for s in json.load(open(path))["segments"] for w in s.get("words", [])]
    wk = [key(w["word"].strip().strip(".,?!:;\"'")) for w in words]
    stoks = [[key(t) for t in toks(s)] for s in sents]
    flat = [t for st in stoks for t in st]
    owner = [i for i, st in enumerate(stoks) for _ in st]
    match = {}
    sm = difflib.SequenceMatcher(None, flat, wk, autojunk=False)
    for a, b, size in sm.get_matching_blocks():
        for k in range(size):
            match[a + k] = b + k
    out, pos = [], 0
    for i, st in enumerate(stoks):
        idx = list(range(pos, pos + len(st)))
        pos += len(st)
        hit = [match[j] for j in idx if j in match]
        if not st or len(hit) < 0.85 * len(st) or idx[0] not in match or idx[-1] not in match:
            out.append(None)
            continue
        first, last = words[match[idx[0]]], words[match[idx[-1]]]
        nxt = words[match[idx[-1]] + 1]["start"] if match[idx[-1]] + 1 < len(words) else last["end"] + 0.5
        start = max(0.0, first["start"] - 0.2)
        end = min(nxt, last["end"] + 0.35)
        out.append((round(start, 2), round(end, 2)))
    return out


def article(nl):
    """'bevolking (de)' -> 'de bevolking'; 'hangt ervan af (afhangen van)' -> ('hangt ervan af', 'afhangen van')."""
    m = re.fullmatch(r"(.+?)\s*\((de|het|de/het)\)", nl)
    if m:
        return f"{m[2]} {m[1]}", None
    m = re.fullmatch(r"(.+?)\s*\((.+)\)", nl)
    if m:
        return m[1], m[2]
    return nl, None


def vocab_exercises(book, lesson, skill, sents):
    """One exercise per word: recall it from the English and use it in a sentence of your own."""
    out = []
    seen = Counter(w["en"].strip().lower() for w in lesson["words"])
    for w in lesson["words"]:
        nl, en = w["nl"].strip(), w["en"].strip()
        if not nl or not en:
            continue
        answer, base = article(nl)
        form = re.sub(r"^(de|het) ", "", answer)
        if seen[en.lower()] > 1:  # several Dutch words share this meaning (je, jij, u): say which one
            en += f" (the {len(form)}-letter word starting with ‘{form[0]}’)"
        context = next((s for s in sents if re.search(rf"(?<![\wÀ-ÿ]){re.escape(form)}(?![\wÀ-ÿ])", s)), None)
        meaning = f"the expression that means: {en[1:].strip()}" if en.startswith("=") else f"the word for: {en}"
        prompt = f"Write your own Dutch sentence with {meaning}" + (" (a noun: with de or het)" if answer != nl and base is None else "")
        word = answer + (f" ({base})" if base else "")
        hint = f"It starts with ‘{form[0]}’."
        if context and len(context) < 220:
            blanked = re.sub(rf"(?<![\wÀ-ÿ]){re.escape(form)}(?![\wÀ-ÿ])", "_____", context, count=1)
            hint += f" In the text: ‘{blanked}’"
        ref = f"For example: {context}" if context and len(context) < 220 else word
        e = ex(book, skill, 2, prompt, ref, hint, f"w{lesson['n']}-{nl}")
        e["sentence"] = word
        out.append(e)
    return out


def gap_chunks(aligned, sents):
    """Group the text's sentences into chunks with up to about four gaps; aligned = [[token, missing]]."""
    chunks, cur, gaps, pos = [], [], [], 0
    for s in sents:
        st = toks(s)
        seg = aligned[pos:pos + len(st)]
        pos += len(st)
        if [t for t, _ in seg] != st:
            return []  # tokenisation drifted: no safe answers
        cur.append((s, seg))
        gaps += [m for _, m in seg if m]
        if len(gaps) >= 3 or len(cur) == 3:
            if gaps:
                chunks.append(cur)
            cur, gaps = [], []
    if cur and gaps:
        chunks.append(cur)
    return chunks


def render_chunk(chunk):
    n, parts, answers = 0, [], []
    for s, seg in chunk:
        out, cursor = [], 0
        for tok, miss in seg:
            i = s.index(tok, cursor)
            out.append(s[cursor:i])
            if miss:
                n += 1
                keep = tok[: len(tok) - len(miss)]
                out.append(f"{keep}({n}) _____")
                answers.append(f"({n}) {miss}")
            else:
                out.append(tok)
            cursor = i + len(tok)
        out.append(s[cursor:])
        parts.append("".join(out))
    return " ".join(parts), "  ".join(answers), n


def solved_gap_text(text, answers):
    """A gap text with model answers (None = no agreed answer) -> chunks of (prompt, answer, count)."""
    pieces = re.split(r"(_{3,})", text)
    sents_out, cur, ans, n, k = [], "", [], 0, 0
    for p in pieces:
        if re.fullmatch(r"_{3,}", p):
            a = answers[k] if k < len(answers) else None
            k += 1
            if a is None:
                cur += "…"
                ans.append(None)
                continue
            n += 1
            cur += f"({n}) _____"
            ans.append(f"({n}) {a}")
        else:
            for frag in re.split(r"(?<=[.?!])\s+", p):
                cur += frag
                if re.search(r"[.?!]$", frag) and n >= 3:
                    sents_out.append((cur.strip(), "  ".join(a for a in ans if a), n))
                    cur, ans, n = "", [], 0
                elif re.search(r"[.?!]$", frag):
                    cur += " "
    if n:
        sents_out.append((cur.strip(), "  ".join(a for a in ans if a), n))
    # Renumber within each chunk.
    out = []
    for prompt, answer, count in sents_out:
        nums = re.findall(r"\((\d+)\) _____", prompt)
        for new, old in enumerate(nums, 1):
            prompt = prompt.replace(f"({old}) _____", f"[{new}] _____", 1)
            answer = re.sub(rf"\({old}\) ", f"[{new}] ", answer, count=1)
        out.append((prompt.replace("[", "(").replace("]", ")"), answer.replace("[", "(").replace("]", ")"), count))
    return out


def ex(book, skill, difficulty, prompt, answer, hint="", seed="", audio=None):
    e = {"id": str(uuid.uuid5(NS, f"{book}|{skill}|{seed or prompt}")), "skill": skill, "difficulty": difficulty,
         "prompt": prompt, "answer": answer}
    if hint:
        e["hint"] = hint
    if audio:
        e["audio"] = audio
    return e


GAP_PROMPT = "Fill in the gaps. Write the missing words in order, with their numbers."
DICTATION_PROMPT = "Listen and write exactly what you hear."
STEPS = ("Delft method: listen while reading along until you understand every sentence. Then listen without the text "
         "and repeat each sentence aloud in the pause. You know the text when you can write it from the audio.")


def sources(book, lessons, picks):
    """The library: book PDF, English word list, lesson audio (already on the iPad as <book>/lesNN.m4a) and the
    Dutch videos picked per lesson. PDFs are hard-linked into build/<book>/files/."""
    title, out = BOOKS[book]["title"], []
    for name, sid, kind, label, detail in (("book.pdf", "book", "book", title, f"Book, {len(lessons)} lessons"),
                                           ("words-en.pdf", "words-en", "book", f"{title}: English word list", "Word list")):
        src, dst = os.path.join(DUTCH, book, name), os.path.join(outdir(book, "files"), name)
        if os.path.exists(src) and not os.path.exists(dst):
            os.link(src, dst)
        if os.path.exists(dst):
            out.append({"id": f"{book}-{sid}", "kind": kind, "title": label, "detail": detail, "file": name, "videos": []})
    out.append({"id": f"{book}-audio", "kind": "audio", "title": f"{title}: lesson audio",
                "detail": f"{len(lessons)} lessons", "file": None, "videos": []})
    vids = {}
    for p in picks:
        for v in (p["big_picture"], p["main"]):
            if v and v["id"] not in vids:
                info = os.path.join(outdir(book, "videos", "cand"), v["id"] + ".info.json")
                secs = json.load(open(info)).get("duration") if os.path.exists(info) else None
                vids[v["id"]] = {"id": v["id"], "title": v["title"], "seconds": int(secs or v["end"])}
    if vids:
        out.append({"id": f"{book}-videos", "kind": "videos", "title": f"{title}: Dutch videos",
                    "detail": f"Video course, {len(vids)} videos", "file": None, "videos": list(vids.values())})
    return out


def cmd_mc(book, jobs, limit=None):
    exs = json.load(open(os.path.join(outdir(book), f"{book}.quire.json")))["exercises"]
    mc.run(DATA, book, "language", exs, claude, log, jobs, limit)


def cmd_assemble(book):
    cfg, data = BOOKS[book], load(book)
    units, skills, exercises = [], [], []
    stats = {"words": 0, "gaps": 0, "dictation": 0, "grammar": 0, "no_audio": 0}
    m4a = os.path.join(DUTCH, book, "m4a")
    vpath = os.path.join(DUTCH, book, "visuals.json")
    visuals = json.load(open(vpath)) if os.path.exists(vpath) else {}
    stats.update(figures=0, questions=0)
    for lesson in data["lessons"]:
        n, title = lesson["n"], lesson["title"]
        base = f"{book}.{n:02d}"
        sents = sentences(lesson["text"])
        audio_file = f"{book}/les{n:02d}.m4a"
        has_audio = os.path.exists(os.path.join(m4a, f"les{n:02d}.m4a"))
        full = {"file": audio_file, "start": 0} if has_audio else None
        page = f"{cfg['title']}, les {n}, p. {lesson['pages'][0]}"
        g = os.path.join(outdir(book, "grammar"), f"{n:02d}.json")
        gram = json.load(open(g)) if os.path.exists(g) else None

        k_words, k_text, k_dict, k_gram = f"{base}.woorden", f"{base}.tekst", f"{base}.dictee", f"{base}.grammatica"
        questions = "\n".join(lesson["questions"])
        vis = visuals.get(str(n), {})
        figs = [f"{book}/fig/{f}" for f in vis.get("figures", [])]
        pages = [f"{book}/pages/{f}" for f in vis.get("pages", [])]
        stats["figures"] += len(figs)
        xp = os.path.join(outdir(book, "extra"), f"{n:02d}.json")
        extra = json.load(open(xp)) if os.path.exists(xp) else {"questions": [], "grammar": []}
        text_lesson = {"heading": "Text", "audio": full, "images": figs or None, "pages": pages or None, "rule": lesson["text"],
                       "why": STEPS + (f"\n\nVragen:\n{questions}" if questions else ""),
                       "mistake": "", "sourceRef": page}
        skills.append({"key": k_words, "title": f"Words: {title}", "summary": f"The {len(lesson['words'])} new words of les {n}.",
                       "prerequisites": [], "examples": [],
                       "lesson": {"heading": "Words", "rule": "\n".join(f"{w['nl']}: {w['en']}" for w in lesson["words"]),
                                  "why": "Learn them in the text: each word is printed in italics where it first appears.",
                                  "mistake": "", "sourceRef": page + " (word list)", "pages": pages or None}})
        skills.append({"key": k_text, "title": f"Text: {title}", "summary": "Fill the gaps in the lesson text from memory.",
                       "prerequisites": [k_words], "examples": [], "lesson": text_lesson})
        unit_skills = [k_words, k_text]

        vs = vocab_exercises(book, lesson, k_words, sents)
        exercises += vs
        stats["words"] += len(vs)

        gx = []
        for chunk in gap_chunks(lesson["aligned"], sents):
            prompt, answer, count = render_chunk(chunk)
            gx.append(ex(book, k_text, 3, f"{GAP_PROMPT}\n\n{prompt}", answer, seed=prompt))
        if gram and gram.get("gaps"):
            for prompt, answer, count in solved_gap_text(gram["gaps_text"], gram["gaps"]):
                if count:
                    gx.append(ex(book, k_text, 3, f"{GAP_PROMPT}\n\n{prompt}", answer, seed=prompt))
        exercises += gx
        stats["gaps"] += len(gx)
        # Closed questions on the text: the textbook's own, then more of the same kind.
        for q in extra["questions"]:
            exercises.append(ex(book, k_text, 3 if q["book"] else 2, f"Answer in Dutch, in a few words from the text: {q['question']}",
                                q["answer"], seed="q" + q["question"]))
            stats["questions"] += 1

        if gram:
            skills.append({"key": k_gram, "title": gram["title"], "summary": gram["summary"],
                           "prerequisites": [k_words], "examples": [],
                           "lesson": {**gram["lesson"], "sourceRef": f"{cfg['title']}, les {n}, grammar"}})
            unit_skills.append(k_gram)
            for e in gram["exercises"] + extra["grammar"]:
                exercises.append(ex(book, k_gram, int(e.get("difficulty", 3)), e["prompt"], e["answer"], e.get("hint", "")))
                stats["grammar"] += 1
            if gram.get("fill"):
                # Without a gap version of the text, the "Vul in" (a retelling) is the text skill's practice.
                target = k_text if not gx else k_gram
                for prompt, answer, count in solved_gap_text(gram["fill_text"], gram["fill"]):
                    if count:
                        exercises.append(ex(book, target, 3, f"{GAP_PROMPT}\n\n{prompt}", answer, seed=prompt))
                        stats["gaps" if target == k_text else "grammar"] += 1

        dp = os.path.join(outdir(book, "deep"), f"{n:02d}.json")
        if os.path.exists(dp):
            deep = deep_exercises(book, lesson, json.load(open(dp)), k_words, k_text, k_gram if gram else None,
                                  [w for l in data["lessons"] for w in l["words"]])
            exercises += deep
            stats["deep"] = stats.get("deep", 0) + len(deep)

        if has_audio:
            dx = []
            for s, t in zip(sents, timings(book, n, sents)):
                words = len(toks(s))
                if t is None or words < 3 or words > 22:
                    continue
                dx.append(ex(book, k_dict, 3 if words <= 10 else 4, DICTATION_PROMPT, s, seed=s,
                             audio={"file": audio_file, "start": t[0], "end": t[1]}))
            if dx:
                skills.append({"key": k_dict, "title": f"Dictation: {title}",
                               "summary": "Write the lesson's sentences from the audio, 80% of words right or better.",
                               "prerequisites": [k_text], "examples": [], "lesson": text_lesson})
                unit_skills.append(k_dict)
                exercises += dx
                stats["dictation"] += len(dx)
        else:
            stats["no_audio"] += 1
        units.append({"title": f"{cfg['short']}{n}. {title}", "focus": "", "skills": unit_skills, "intuition": None})

    seen = set()  # a word or prompt repeated within a lesson makes the same id: keep the first
    exercises = [e for e in exercises if not (e["id"] in seen or seen.add(e["id"]))]
    stats.update(mc.merged(DATA, book, "language", exercises))
    bundle = {"format": "quire-curriculum", "version": cfg["version"], "id": book, "title": cfg["title"],
              "subject": "language", "credit": cfg["credit"], "language": "Dutch",
              "sources": sources(book, data["lessons"], []), "units": units, "skills": skills, "exercises": exercises}
    path = os.path.join(outdir(book), f"{book}.quire.json")
    json.dump(bundle, open(path, "w"), ensure_ascii=False)
    print(f"{book}: {len(units)} units, {len(skills)} skills, {len(exercises)} exercises "
          f"({stats}), {os.path.getsize(path) / 1e6:.2f} MB -> {path}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("step", choices=["audio", "grammar", "extra", "deep", "mc", "assemble", "all"])
    ap.add_argument("--book", choices=list(BOOKS), action="append")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--limit", type=int)
    a = ap.parse_args()
    for book in a.book or list(BOOKS):
        if a.step in ("audio", "all"):
            cmd_audio(book)
        if a.step in ("grammar", "all"):
            cmd_grammar(book, a.jobs, a.limit)
        if a.step in ("extra", "all"):
            cmd_extra(book, a.jobs, a.limit)
        if a.step in ("deep", "all"):
            cmd_deep(book, a.jobs, a.limit)
        if a.step == "mc":
            cmd_mc(book, a.jobs, a.limit)
        if a.step in ("assemble", "all"):
            cmd_assemble(book)


if __name__ == "__main__":
    main()
