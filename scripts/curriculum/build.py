#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# ///
"""Build a Quire curriculum bundle for one course from an OpenStax book and the video digests.

  build.py map <course>       Opus, one call per chapter: prerequisites and video clips per objective
  build.py assign <course>    Haiku, one call per section: file pooled exercises under objectives
  build.py extras <course>    Haiku, 20 per call: file digest exercises with official answers (MIT OCW problem
                              sets, books) and the lecturers' worked examples under objectives, LaTeX rewritten as plain text; a rewrite that changes
                              any number is dropped
  build.py lessons <course>   Opus, one call per objective: the lesson
  build.py mc <course>        Haiku, ~20 exercises per call: multiple choice options (--limit = batches)
  build.py assemble <course>  write staging/curriculum/build/<course>/<course>.quire.json, and stage the book PDF
                              in build/<course>/files/ for copying to the iPad
  build.py all <course>       map, assign, extras, lessons and assemble in order

Every step saves its output per chapter or objective and skips what exists, so reruns are cheap.
The book's objectives are the skills, in book order. Exercises are the book's try-its and practice
exercises that have an official answer and no figure.
"""
import argparse, concurrent.futures as cf, csv, glob, json, os, re, subprocess, sys, time, uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mc  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DATA = os.path.join(REPO, "staging", "curriculum")
MODEL = "claude-opus-5-5"
VERSION = 3  # bundle version: the app re-imports a higher one and keeps progress

COURSES = {
    "prealgebra": dict(
        title="Pre-algebra", book=("00-prealgebra", "openstax-prealgebra-2e"), slug="prealgebra-2e",
        book_title="OpenStax Prealgebra 2e",
        primary=[("00-prealgebra", "leonard-prealgebra", "Professor Leonard")],
        supplements=[("00-prealgebra", "khan-arithmetic", "Khan Academy"), ("00-prealgebra", "khan-prealgebra", "Khan Academy")],
        intuition={"Polynomials": ("00-prealgebra", "3b1b-triangle-of-power", "3Blue1Brown")}),
    "algebra": dict(
        title="Algebra", book=("01-algebra", "openstax-elementary-algebra-2e"), slug="elementary-algebra-2e",
        book_title="OpenStax Elementary Algebra 2e",
        primary=[("01-algebra", "leonard-intermediate-algebra", "Professor Leonard")],
        supplements=[("01-algebra", "khan-algebra", "Khan Academy"), ("01-algebra", "robbob-algebra-1", "RobBob"),
                     ("01-algebra", "robbob-algebra-2", "RobBob")],
        intuition={"Quadratic Equations": ("01-algebra", "mindyourdecisions-complete-square", "MindYourDecisions")}),
    "precalculus": dict(
        title="Precalculus and trigonometry", book=("03-precalculus", "openstax-precalculus-2e"), slug="precalculus-2e",
        book_title="OpenStax Precalculus 2e",
        primary=[("03-precalculus", "leonard-precalculus", "Professor Leonard"),
                 ("02-trigonometry", "leonard-trigonometry", "Professor Leonard")],
        supplements=[("03-precalculus", "khan-precalculus", "Khan Academy"), ("02-trigonometry", "khan-trigonometry", "Khan Academy"),
                     ("03-precalculus", "delaware-college-algebra", "University of Delaware")],
        intuition={"Exponential and Logarithmic Functions": ("03-precalculus", "precalc-intuition", "Welch Labs", "OjIwCOevUew"),
                   "Analytic Geometry": ("03-precalculus", "precalc-intuition", "3Blue1Brown", "pQa_tWZmlGs")}),
    "calculus": dict(
        title="Calculus", book=("04-calculus", "openstax-calculus-1-3"), slug="calculus-volume-1",
        book_title="OpenStax Calculus Volumes 1 to 3",
        volumes=[("vol1.pdf", "-vol1", "OpenStax Calculus Volume 1", "Book: limits, derivatives, integrals"),
                 ("vol2.pdf", "-vol2", "OpenStax Calculus Volume 2", "Book: integration techniques, series, polar"),
                 ("vol3.pdf", "-vol3", "OpenStax Calculus Volume 3", "Book: multivariable and vector calculus")],
        primary=[("04-calculus", f"leonard-calculus-{n}", "Professor Leonard") for n in (1, 2, 3)],
        supplements=[("04-calculus", "sorcerer-calculus-1", "The Organic Chemistry Tutor"),
                     ("04-calculus", "sorcerer-calculus-3", "The Organic Chemistry Tutor")],
        intuition={"Limits": ("04-calculus", "3b1b-calculus", "3Blue1Brown", "kfF40MiS7zA"),
                   "Derivatives": ("04-calculus", "3b1b-calculus", "3Blue1Brown", "9vKqVkMQHKk"),
                   "Integration": ("04-calculus", "3b1b-calculus", "3Blue1Brown", "rfG8ce4nNh0"),
                   "Power Series": ("04-calculus", "3b1b-calculus", "3Blue1Brown", "3d6DsjIBzJ4")},
        # (subject, source, credit, difficulty): digest exercises with official answers
        extras=[("04-calculus", "mit-1801sc-problems", "MIT 18.01SC (OCW, CC BY-NC-SA)", 3),
                ("04-calculus", "mit-1802sc-problems", "MIT 18.02SC (OCW, CC BY-NC-SA)", 3),
                ("04-calculus", "spivak-calculus", "Spivak, Calculus", 4),
                ("04-calculus", "courant-calculus", "Courant, Differential and Integral Calculus", 4)]),
    "statistics": dict(
        title="Statistics", book=("07-probability-statistics", "openstax-intro-stats-2e"), slug="introductory-statistics-2e",
        book_title="OpenStax Introductory Statistics 2e",
        primary=[("07-probability-statistics", "statquest-fundamentals", "StatQuest")],
        supplements=[("07-probability-statistics", "mit-6041-lectures", "MIT 6.041"),
                     ("07-probability-statistics", "3b1b-probability", "3Blue1Brown")],
        intuition={"Probability Topics": ("07-probability-statistics", "3b1b-bayes", "3Blue1Brown", "HZGCoVF3YvM"),
                   "The Normal Distribution": ("07-probability-statistics", "3b1b-probability", "3Blue1Brown", "cy8r7WSuT1I"),
                   "The Central Limit Theorem": ("07-probability-statistics", "3b1b-probability", "3Blue1Brown", "zeJD6dqJ5lo")},
        extras=[("07-probability-statistics", "mit-6041sc-problems", "MIT 6.041SC (OCW, CC BY-NC-SA)", 3)]),
    # Phase 2: no OpenStax book. `outline` (Opus) turns the spine lecture series into chapters, sections and
    # skills; the rest of the build runs as for a book. `book` names the free text staged for the Library.
    "linear-algebra": dict(
        title="Linear Algebra", book=("05-linear-algebra", "treil-ladw"), book_title="MIT 18.06 Linear Algebra (Strang)",
        spine=("05-linear-algebra", "mit-1806-lectures"),
        volumes=[("book.pdf", "", "Treil, Linear Algebra Done Wrong", "Free book")],
        credit="Lessons from MIT 18.06 (Strang, OCW, CC BY-NC-SA)",
        primary=[("05-linear-algebra", "mit-1806-lectures", "MIT 18.06 (Strang)")],
        supplements=[("05-linear-algebra", "3b1b-linear-algebra", "3Blue1Brown"),
                     ("05-linear-algebra", "mit-1806-recitations", "MIT 18.06SC recitations")],
        extras=[("05-linear-algebra", "mit-1806sc-problems", "MIT 18.06SC (OCW, CC BY-NC-SA)", 3)]),
    "ode": dict(
        # version 4: two skills' generated exercises were added after the first import
        title="Differential Equations", version=4, book=("08-ode", "lebl-diffyqs"), book_title="Professor Leonard, Differential Equations",
        spine=("08-ode", "leonard-ode"),
        volumes=[("book.pdf", "", "Lebl, Notes on Diffy Qs", "Free book")],
        credit="Lessons from Professor Leonard's Differential Equations lectures",
        primary=[("08-ode", "leonard-ode", "Professor Leonard")],
        supplements=[("08-ode", "sorcerer-ode", "The Organic Chemistry Tutor"), ("08-ode", "3b1b-ode", "3Blue1Brown"),
                     ("08-ode", "mit-1803sc-recitations", "MIT 18.03SC recitations")],
        extras=[("08-ode", "mit-1803sc-problems", "MIT 18.03SC (OCW, CC BY-NC-SA)", 3),
                ("08-ode", "lebl-diffyqs", "Lebl, Notes on Diffy Qs", 3)]),
    "discrete-math": dict(
        title="Discrete Mathematics", book=("06-discrete-math", "mit-6042-problems"), book_title="TrevTutor, Discrete Mathematics",
        spine=("06-discrete-math", "trevtutor-dm1", "trevtutor-dm2"), volumes=[],
        credit="Lessons from TrevTutor's Discrete Mathematics 1 and 2",
        primary=[("06-discrete-math", "trevtutor-dm1", "TrevTutor"), ("06-discrete-math", "trevtutor-dm2", "TrevTutor")],
        supplements=[("06-discrete-math", "mit-6042-lectures", "MIT 6.042")],
        extras=[("06-discrete-math", "mit-6042-problems", "MIT 6.042 (OCW, CC BY-NC-SA)", 3)]),
}


def slugify(s):
    return re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")[:48]


def secs(t):
    if not t or not re.fullmatch(r"\d+(:\d\d){0,2}", str(t)):
        return None
    n = 0
    for p in str(t).split(":"):
        n = n * 60 + int(p)
    return n


def book(c):
    if c.get("spine"):
        return json.load(open(os.path.join(DATA, "build", c["id"], "outline-book.json")))
    subj, sid = c["book"]
    return json.load(open(os.path.join(DATA, subj, sid, "parsed.json")))


def objectives(c):
    """[(key, chapter index, chapter title, section title, objective)] in book order."""
    out = []
    for ci, ch in enumerate(book(c)["chapters"], 1):
        for si, sec in enumerate(ch["sections"], 1):
            for oi, o in enumerate(sec["objectives"], 1):
                out.append((f"{c['id']}.{ci}.{si}.{oi}-{slugify(o['title'])}", ci, ch["title"], sec["title"], o, sec))
    return out


def videos(subj, sid, playable=False):
    """{video id: (title, duration)} from a source's index; playable leaves out unavailable videos."""
    rows = csv.DictReader(open(os.path.join(DATA, subj, sid, "index.tsv")), delimiter="\t")
    return {r["ref"]: (r["title"], int(r["duration_s"] or 0)) for r in rows
            if not playable or r.get("status", "ready") != "unavailable"}


def topics(c):
    """Every video topic of the course's sources: {id: dict}. Id is source:video:key."""
    out = {}
    for role, lst in (("primary", c["primary"]), ("supplement", c["supplements"])):
        for subj, sid, channel in lst:
            vids = videos(subj, sid)
            for f in sorted(glob.glob(os.path.join(DATA, subj, sid, "digests", "*.json"))):
                d = json.load(open(f))
                vid = re.sub(r"^\d+-", "", os.path.basename(f)[:-5]).split(".part")[0]
                if vid not in vids:
                    continue
                starts = sorted({secs(t.get("start")) for t in d["topics"] if secs(t.get("start")) is not None})
                for t in d["topics"]:
                    s = secs(t.get("start"))
                    if s is None:
                        continue
                    end = next((x for x in starts if x > s), vids[vid][1] or None)
                    out[f"{sid}:{vid}:{t['key']}"] = dict(
                        role=role, source=sid, channel=channel, video=vid, video_title=vids[vid][0],
                        video_seconds=vids[vid][1], start=s, end=end, title=t["title"], summary=t.get("summary", ""),
                        rules=t.get("rules", []), mistakes=t.get("mistakes", []))
    return out


def claude(prompt, effort="medium", model=MODEL):
    """One fresh model call (Opus unless told) with no tools. Returns (parsed JSON, cost)."""
    cmd = ["claude", "-p", prompt, "--model", model, "--effort", effort, "--tools", "", "--strict-mcp-config",
           "--no-session-persistence", "--output-format", "json"]
    p = subprocess.run(cmd, cwd=REPO, capture_output=True, text=True)
    out = json.loads(p.stdout)
    text = out.get("result", "")
    i = text.find("{")
    if i < 0:
        raise ValueError(f"no JSON in reply: {text[:200]}")
    obj, _ = json.JSONDecoder().raw_decode(text[i:])  # the first object; a reply may add a second block
    return obj, out.get("total_cost_usd", 0)


def outdir(cid, *parts):
    d = os.path.join(DATA, "build", cid, *parts)
    os.makedirs(d, exist_ok=True)
    return d


def log(cid, step, name, cost, t0, err=""):
    with open(os.path.join(DATA, "build", cid, "runs.tsv"), "a") as f:
        f.write("\t".join([time.strftime("%Y-%m-%d %H:%M:%S"), step, name, f"{cost:.4f}", f"{time.time() - t0:.0f}s", err or "ok"]) + "\n")


# ---------- map

MAP_PROMPT = """You are building a self-study math course. Its skills are the learning objectives of {book_title}, in book order.
For each objective in chapter {ci}, "{chapter}", pick its prerequisites and its best video clips.

Objectives in this chapter (key | section | objective | opening of the book's text):
{objs}

Earlier objectives you may name as prerequisites (key | objective):
{earlier}

Video topics (id | video | start | topic | summary). Primary course first, then supplements:
{topics}

Rules:
- prerequisites: 0 to 3 keys of objectives this one directly builds on, from this chapter (earlier in the list) or the earlier list. Direct dependencies only.
- clips: up to 2 topic ids that teach this objective, best first. Prefer the primary course when it teaches the same idea well. Use [] if nothing fits; never force a weak match.
- summary: one sentence saying what the learner can do after this objective.

Reply with only this JSON, one entry per objective, in the same order:
{{"objectives": [{{"key": "...", "summary": "...", "prerequisites": ["..."], "clips": ["..."]}}]}}"""


def cmd_map(c, jobs):
    objs, tps = objectives(c), topics(c)
    tlines = "\n".join(f"{i} | {t['video_title'][:60]} | {t['start']}s | {t['title']} | {t['summary'][:140]}"
                       for i, t in sorted(tps.items(), key=lambda kv: kv[1]["role"] != "primary"))
    chapters = sorted({o[1] for o in objs})

    def one(ci):
        path = os.path.join(outdir(c["id"], "map"), f"{ci:02d}.json")
        if os.path.exists(path):
            return ci, "cached"
        mine = [o for o in objs if o[1] == ci]
        earlier = "\n".join(f"{k} | {o['title']}" for k, cj, _, _, o, _ in objs if cj < ci) or "(none)"
        prompt = MAP_PROMPT.format(book_title=c["book_title"], ci=ci, chapter=mine[0][2], earlier=earlier, topics=tlines,
                                   objs="\n".join(f"{k} | {st} | {o['title']} | {o['text'][:240].replace(chr(10), ' ')}"
                                                  for k, _, _, st, o, _ in mine))
        t0 = time.time()
        try:
            out, cost = claude(prompt, "medium")
            got = {e["key"] for e in out["objectives"]}
            missing = [k for k, *_ in mine if k not in got]
            for e in out["objectives"]:
                e["clips"] = [x for x in e.get("clips", []) if x in tps]
            json.dump(out, open(path, "w"), indent=1)
            log(c["id"], "map", f"{ci:02d}", cost, t0, f"missing {missing}" if missing else "")
            return ci, f"ok ${cost:.3f}" + (f", missing {len(missing)}" if missing else "")
        except Exception as e:
            log(c["id"], "map", f"{ci:02d}", 0, t0, str(e)[:200])
            return ci, f"FAILED {e}"

    with cf.ThreadPoolExecutor(jobs) as ex:
        for ci, msg in ex.map(one, chapters):
            print(f"map chapter {ci}: {msg}", flush=True)


def mapping(c):
    m = {}
    for f in glob.glob(os.path.join(DATA, "build", c["id"], "map", "*.json")):
        for e in json.load(open(f))["objectives"]:
            m[e["key"]] = e
    return m


# ---------- assign

ASSIGN_PROMPT = """These exercises come from the end of one section of {book_title}, "{section}", grouped by type.
File each exercise under the learning objective it practises.

Objectives (number | objective | opening of the book's text):
{objs}

Exercises (number | group | problem):
{exs}

Use -1 when an exercise fits no objective. Reply with only this JSON, one entry per exercise:
{{"assign": [{{"n": 0, "objective": 1}}]}}"""


def usable(x):
    """Has a checkable answer and needs no figure. "Answers may vary" gives the grader nothing to check."""
    return bool(x["answer"]) and not x["has_media"] and not re.search(r"\bvar(y|ies)\b", x["answer"], re.I)


def cmd_assign(c, jobs):
    """Files each section's exercise pool under its objectives (Haiku, one call per section)."""
    todo = []
    for ch in book(c)["chapters"]:
        for sec in ch["sections"]:
            pool = [x for x in sec.get("pool", []) if usable(x)]
            path = os.path.join(outdir(c["id"], "assign"), sec["module"] + ".json")
            if pool and len(sec["objectives"]) == 1 and not os.path.exists(path):
                json.dump({x["id"]: 0 for x in pool}, open(path, "w"), indent=1)  # one skill per section
            elif pool and sec["objectives"] and not os.path.exists(path):
                todo.append((sec, pool, path))

    def one(job):
        sec, pool, path = job
        t0 = time.time()
        objs = "\n".join(f"{i} | {o['title']} | {o['text'][:200]}" for i, o in enumerate(sec["objectives"]))
        short = lambda p: p if len(p) <= 320 else p[:120] + " … " + p[-200:]  # instruction, then the problem
        exs = "\n".join(f"{n} | {x['group']} | {short(x['problem']).replace(chr(10), ' ')}" for n, x in enumerate(pool))
        try:
            out, cost = claude(ASSIGN_PROMPT.format(book_title=c["book_title"], section=sec["title"], objs=objs, exs=exs),
                               effort="low", model="claude-haiku-5-5")
            ids = {int(a["n"]): int(a["objective"]) for a in out["assign"]}
            json.dump({x["id"]: ids.get(n, -1) for n, x in enumerate(pool)}, open(path, "w"), indent=1)
            log(c["id"], "assign", sec["module"], cost, t0)
        except Exception as e:  # noqa: BLE001 - logged, rerun picks it up
            log(c["id"], "assign", sec["module"], 0, t0, str(e)[:200])

    with cf.ThreadPoolExecutor(jobs) as pool_:
        list(pool_.map(one, todo))
    print(f"assign: {len(todo)} sections")


def assigned(c, sec, obj):
    """Pool exercises the assign step filed under this objective."""
    path = os.path.join(DATA, "build", c["id"], "assign", sec["module"] + ".json")
    if not os.path.exists(path):
        return []
    a, i = json.load(open(path)), sec["objectives"].index(obj)
    return [x for x in sec.get("pool", []) if a.get(x["id"]) == i and usable(x)]


# ---------- outline (courses without a book)

OUTLINE_PROMPT = """You are building a self-study course, "{title}", for an adult on an iPad. Its spine is this lecture
series, given as its topics in teaching order (id | lecture | topic | summary):
{topics}

Group the topics into the course's skills. A skill is one thing the learner can practise with exercises and master in
15 to 30 minutes, e.g. "Multiply matrices" or "Solve a separable equation". Aim for {target} skills in all.
- Keep the lecture order. Chapters of 4 to 10 sections; sections of 1 to 4 skills; chapter and section titles short.
- Each skill lists the topic ids that teach it (1 to 6). Leave out topics that are logistics, reviews, history or asides.
- Skill titles are imperative and specific ("Find the eigenvalues of a 2×2 matrix"), plain text with Unicode math.

Reply with only this JSON:
{{"chapters": [{{"title": "...", "sections": [{{"title": "...", "skills": [{{"title": "...", "topics": ["id"]}}]}}]}}]}}"""


def cmd_outline(c):
    """Opus, one call: the spine lectures' topics become chapters, sections and skills, saved as a book."""
    path = os.path.join(outdir(c["id"]), "outline-book.json")
    if os.path.exists(path):
        print("outline: cached")
        return
    subj, *sids = c["spine"]
    spine = {k: t for k, t in topics(c).items() if t["source"] in sids}
    order = list(spine)  # teaching order: topics() reads each source's digests in file order
    lines = "\n".join(f"{k} | {spine[k]['video_title'][:50]} | {spine[k]['title']} | {spine[k]['summary'][:110]}" for k in order)
    t0 = time.time()
    out, cost = claude(OUTLINE_PROMPT.format(title=c["title"], topics=lines, target=c.get("target", "90 to 130")), "medium")
    log(c["id"], "outline", c["id"], cost, t0)
    # Worked examples per topic, from the digests, for the lessons.
    examples = {}
    for sid in sids:
        for f in sorted(glob.glob(os.path.join(DATA, subj, sid, "digests", "*.json"))):
            d = json.load(open(f))
            vid = re.sub(r"^\d+-", "", os.path.basename(f)[:-5]).split(".part")[0]
            for x in d.get("worked_examples", []):
                if x.get("problem") and x.get("answer"):
                    examples.setdefault(f"{sid}:{vid}:{x.get('topic_key')}", []).append(
                        {"id": "", "problem": x["problem"], "answer": "\n".join(x.get("steps", [])) + "\nAnswer: " + x["answer"],
                         "has_media": False})
    chapters = []
    for ci, ch in enumerate(out["chapters"], 1):
        secs = []
        for si, sec in enumerate(ch["sections"], 1):
            objs = []
            for sk in sec["skills"]:
                tps = [spine[t] for t in sk.get("topics", []) if t in spine]
                text = "\n".join(f"{t['title']}: {t['summary']}" + "".join(f"\n- {r}" for r in t["rules"][:4]) for t in tps)
                exs = [e for t in sk.get("topics", []) for e in examples.get(t, [])]
                objs.append({"title": sk["title"], "text": text, "examples": exs[:4], "tries": [], "practice": [],
                             "topics": sk.get("topics", [])})
            secs.append({"module": f"{c['id']}-{ci}-{si}", "title": sec["title"], "objectives": objs,
                         "key_concepts": "", "howto": [], "pool": []})
        chapters.append({"title": ch["title"], "sections": secs})
    json.dump({"slug": c["id"], "chapters": chapters}, open(path, "w"), ensure_ascii=False, indent=1)
    n = sum(len(s["objectives"]) for ch in chapters for s in ch["sections"])
    print(f"outline: {len(chapters)} chapters, {n} skills, ${cost:.2f}")


# ---------- extras

EXTRAS_PROMPT = """These exercises come from {source}, digested with their answers. File each one under the
skill of the course "{course}" that it practises, and rewrite it for an iPad app that shows plain text.

Skills (key | chapter | skill):
{skills}

Exercises (n | topic in the source | problem | official answer), math in LaTeX:
{exs}

For each exercise:
- skill: the key of the one skill it mainly practises, or null when none fits.
- problem, answer: the same text with the math as plain text and Unicode (x², √x, 3/4, −5, ∫, π, ≤, →, ∞, θ), no LaTeX,
  no $ signs. Use ^( ) for exponents that are not a single digit or letter, e.g. e^(−x²). Change nothing else: same
  numbers, same wording, same final answer.
- ok: false when it cannot stand alone: it needs a figure, a graph or table not given, another part ("part (a)", "the
  previous problem"), or software; or when the answer is not a checkable result (only a proof outline or a hint,
  or a lecture answer that stops short of what the problem asks); or when the text shows a transcription slip.

Reply with only this JSON, one entry per exercise:
{{"exercises": [{{"n": 0, "skill": "...", "problem": "...", "answer": "...", "ok": true}}]}}"""

SUPS = str.maketrans("⁰¹²³⁴⁵⁶⁷⁸⁹₀₁₂₃₄₅₆₇₈₉", "01234567890123456789")


def numbers(s):
    """The numbers in a text, with LaTeX commands and superscripts normalised, for checking a rewrite."""
    s = re.sub(r"\\[a-zA-Z]+", " ", s.translate(SUPS))
    return sorted(re.findall(r"\d+(?:\.\d+)?", s.replace(",", "")))


def digest_exercises(subj, sid, lecture=False):
    """Exercises with an official answer from a source's digests, with their topic title. For a lecture
    (video) source: the problems the lecturer solves on screen (high confidence) and answers in class."""
    out = []
    for f in sorted(glob.glob(os.path.join(DATA, subj, sid, "digests", "*.json"))):
        d = json.load(open(f))
        tops = {t["key"]: t["title"] for t in d.get("topics", [])}
        for i, x in enumerate(d.get("exercises", [])):
            if x.get("answer") and x.get("answer_source") in (("lecturer",) if lecture else ("official",)):
                out.append({"id": f"{sid}:{d['unit']['ref']}:{i}", "topic": tops.get(x.get("topic_key"), ""),
                            "problem": x["problem"], "answer": x["answer"]})
        for i, x in enumerate(d.get("worked_examples", []) if lecture else []):
            if x.get("answer") and x.get("problem") and x.get("confidence") == "high":
                out.append({"id": f"{sid}:{d['unit']['ref']}:we{i}", "topic": tops.get(x.get("topic_key"), ""),
                            "problem": x["problem"], "answer": x["answer"]})
    return out


def extra_sources(c):
    """(subject, source, credit, difficulty, is lecture): the course's problem sets and books, then its video lectures."""
    return [(*e, False) for e in c.get("extras", [])] + \
           [(subj, sid, f"{channel} video lectures", 2, True) for subj, sid, channel in c["primary"] + c["supplements"]]


def cmd_extras(c, jobs, size=20):
    keys = {k for k, *_ in objectives(c)}
    skills = "\n".join(f"{k} | {ch} | {o['title']}" for k, _, ch, _, o, _ in objectives(c))
    todo = []
    for subj, sid, credit, _, lecture in extra_sources(c):
        xs = digest_exercises(subj, sid, lecture)
        for b in range(0, len(xs), size):
            path = os.path.join(outdir(c["id"], "extras"), f"{sid}-{b // size:03d}.json")
            if not os.path.exists(path):
                todo.append((credit, xs[b:b + size], path))

    def one(job):
        credit, xs, path = job
        t0 = time.time()
        exs = "\n".join(f"{n} | {x['topic']} | {x['problem']} | {x['answer']}".replace("\n", " ") for n, x in enumerate(xs))
        try:
            out, cost = claude(EXTRAS_PROMPT.format(source=credit, course=c["title"], skills=skills, exs=exs),
                               effort="low", model="claude-haiku-5-5")
            got, keep = {int(e["n"]): e for e in out["exercises"]}, []
            for n, x in enumerate(xs):
                e = got.get(n)
                if not e or not e.get("ok") or e.get("skill") not in keys:
                    continue
                if numbers(e["problem"]) != numbers(x["problem"]) or numbers(e["answer"]) != numbers(x["answer"]):
                    continue  # the rewrite changed a number; keep only faithful ones
                keep.append({"id": x["id"], "skill": e["skill"], "problem": e["problem"], "answer": e["answer"]})
            json.dump({"tried": len(xs), "kept": keep}, open(path, "w"), indent=1, ensure_ascii=False)
            log(c["id"], "extras", os.path.basename(path), cost, t0)
            return path, f"{len(keep)}/{len(xs)} ${cost:.3f}"
        except Exception as e:  # noqa: BLE001 - logged, rerun picks it up
            log(c["id"], "extras", os.path.basename(path), 0, t0, str(e)[:200])
            return path, f"FAILED {e}"

    with cf.ThreadPoolExecutor(jobs) as ex:
        for path, msg in ex.map(one, todo):
            print(f"extras {os.path.basename(path)}: {msg}", flush=True)


UNFINISHED = re.compile(r"not \w+ in (this|the) (video|lecture|clip)|system only|\(spoken as", re.I)


def extras(c):
    """{skill key: [(difficulty, exercise)]} from the extras step. Drops lecture answers that stop at the
    setup and caption slips, which the extras prompt did not catch in its first runs."""
    diff = {sid: d for _, sid, _, d, _ in extra_sources(c)}
    out = {}
    for f in sorted(glob.glob(os.path.join(DATA, "build", c["id"], "extras", "*.json"))):
        for x in json.load(open(f))["kept"]:
            sid = x["id"].split(":")[0]
            if sid in diff and not UNFINISHED.search(x["problem"] + " " + x["answer"]):
                out.setdefault(x["skill"], []).append((diff[sid], {"id": x["id"], "problem": x["problem"], "answer": x["answer"]}))
    return out


# ---------- generate (skills the sources leave short)

GEN_PROMPT = """Write {n} practice exercises for one skill of a self-study course, "{course}".
Skill: {title}
What it covers: {text}

Each exercise has one short, checkable final answer (a number, an expression, a matrix, a set, yes/no with a value).
No proofs, no "explain", no figures. Range from routine to harder. Math as plain text with Unicode (x², √x, A⁻¹, λ,
[[1, 2], [3, 4]] for matrices), no LaTeX.

Reply with only this JSON:
{{"exercises": [{{"problem": "...", "answer": "...", "difficulty": 2}}]}}  (difficulty 2 to 4)"""

SOLVE_PROMPT = """Solve each problem. Work carefully, then give only the final answer, as short as possible, plain text
with Unicode math, no LaTeX.
{probs}
Reply with only this JSON: {{"answers": [{{"n": 0, "answer": "..."}}]}}"""

JUDGE_PROMPT = """For each pair, say whether the two final answers are mathematically the same (equivalent forms count;
a different value, a missing case or an extra case does not).
{pairs}
Reply with only this JSON: {{"same": [{{"n": 0, "same": true}}]}}"""


def cmd_generate(c, jobs, want=6):
    """For skills with fewer than `want` exercises: Sonnet writes exercises, a blind Sonnet solve answers them, Haiku
    judges agreement. Only agreeing exercises are kept (the owner's grounding rule), marked fallback."""
    have = {}
    for k, xs in extras(c).items():
        have[k] = len(xs)
    todo = [(k, o) for k, *_, o, _ in [(x[0], x[4], x[5]) for x in objectives(c)]
            if have.get(k, 0) + sum(1 for x in o["tries"] + o["practice"] if usable(x)) < want
            and not os.path.exists(os.path.join(outdir(c["id"], "generated"), k + ".json"))]
    print(f"generate: {len(todo)} skills", flush=True)

    def one(job):
        k, o = job
        t0, cost = time.time(), 0
        try:
            g, c1 = claude(GEN_PROMPT.format(n=8, course=c["title"], title=o["title"], text=o["text"][:1500]),
                           "low", model="claude-sonnet-5-5")
            xs = [x for x in g["exercises"] if x.get("problem") and x.get("answer")]
            sv, c2 = claude(SOLVE_PROMPT.format(probs="\n".join(f"{n}. {x['problem']}" for n, x in enumerate(xs))),
                            "medium", model="claude-sonnet-5-5")
            got = {int(a["n"]): a["answer"] for a in sv["answers"]}
            jd, c3 = claude(JUDGE_PROMPT.format(pairs="\n".join(f"{n}. A: {x['answer']} | B: {got.get(n, '(none)')}"
                                                                for n, x in enumerate(xs))),
                            "low", model="claude-haiku-5-5")
            same = {int(j["n"]) for j in jd["same"] if j.get("same")}
            keep = [{"id": f"gen:{k}:{n}", "problem": x["problem"], "answer": x["answer"],
                     "difficulty": max(2, min(4, int(x.get("difficulty", 3))))} for n, x in enumerate(xs) if n in same]
            cost = c1 + c2 + c3
            json.dump({"tried": len(xs), "kept": keep}, open(os.path.join(outdir(c["id"], "generated"), k + ".json"), "w"),
                      indent=1, ensure_ascii=False)
            log(c["id"], "generate", k, cost, t0)
            return k, f"{len(keep)}/{len(xs)} ${cost:.3f}"
        except Exception as e:  # noqa: BLE001 - logged, rerun picks it up
            log(c["id"], "generate", k, cost, t0, str(e)[:200])
            return k, f"FAILED {e}"

    with cf.ThreadPoolExecutor(jobs) as ex:
        for k, msg in ex.map(one, todo):
            print(f"generate {k}: {msg}", flush=True)


def generated(c):
    out = {}
    for f in glob.glob(os.path.join(DATA, "build", c["id"], "generated", "*.json")):
        for x in json.load(open(f))["kept"]:
            out.setdefault(x["id"].split(":")[1], []).append((x["difficulty"], {**x, "fallback": True}))
    return out


# ---------- lessons

LESSON_PROMPT = """Write the lesson for one skill of a self-study math course on an iPad. The learner is an adult relearning math, rusty on the basics.
The lesson comes before the first exercise. It is short: the learner reads it in two minutes, then practises.

Skill: {title} (from {book_title}, chapter "{chapter}", section "{section}")

The book's text for this objective:
{text}

The book's procedure boxes for this section:
{howto}

The book's worked examples (problem, then solution):
{examples}

What the video lecture says (rules and warned mistakes):
{video}

Write in plain English, second person, in the book's notation. Math is plain text with Unicode (x², √x, 3/4, −5), no LaTeX, no $ signs.
- rule: the rule or procedure in 1 to 3 short sentences or numbered steps (use "1. ", "2. " and a newline between steps).
- why: one or two sentences on why it works or when to use it. Empty string if nothing useful.
- example: one worked example from the book's examples above, the most typical one. Copy its problem and final answer exactly. steps: 2 to 6 short lines of working.
- mistake: the most common mistake for this skill, and how to avoid it, in one or two sentences. Prefer one the lecture or book warns about.

Reply with only this JSON:
{{"rule": "...", "why": "...", "example": {{"problem": "...", "steps": ["..."], "answer": "..."}}, "mistake": "..."}}"""


def cmd_lessons(c, jobs, limit=None):
    objs, tps, m = objectives(c), topics(c), mapping(c)
    todo = [o for o in objs if not os.path.exists(os.path.join(outdir(c["id"], "lessons"), o[0] + ".json"))]
    if limit:
        todo = todo[:limit]
    print(f"{len(todo)} lessons to write", flush=True)

    def one(o):
        key, ci, chapter, section, obj, sec = o
        clips = [tps[i] for i in m.get(key, {}).get("clips", []) if i in tps]
        video = "\n".join(f"- {r}" for t in clips for r in t["rules"][:5]) + "\n" + \
                "\n".join(f"- mistake: {x}" for t in clips for x in t["mistakes"][:3])
        ex = "\n\n".join(f"Problem: {e['problem'][:500]}\nSolution: {e['answer'][:900]}" for e in obj["examples"][:3]) or "(none)"
        prompt = LESSON_PROMPT.format(title=obj["title"], book_title=c["book_title"], chapter=chapter, section=section,
                                      text=obj["text"][:4000], howto="\n\n".join(sec.get("howto", []))[:2500] or "(none)",
                                      examples=ex, video=video.strip() or "(no video for this skill)")
        t0 = time.time()
        try:
            out, cost = claude(prompt, "low")
            assert out.get("rule"), "no rule"
            json.dump(out, open(os.path.join(outdir(c["id"], "lessons"), key + ".json"), "w"), indent=1, ensure_ascii=False)
            log(c["id"], "lesson", key, cost, t0)
            return key, f"ok ${cost:.3f}"
        except Exception as e:
            log(c["id"], "lesson", key, 0, t0, str(e)[:200])
            return key, f"FAILED {e}"

    with cf.ThreadPoolExecutor(jobs) as ex:
        for key, msg in ex.map(one, todo):
            print(f"lesson {key}: {msg}", flush=True)


# ---------- assemble

NS = uuid.UUID("6f1d2c1e-6a43-4c39-9a7e-3c1c2f6d9a10")


def clip(t, title=None):
    return {"videoID": t["video"], "start": t["start"], "end": t["end"], "title": title or t["video_title"], "channel": t["channel"]}


def sources(c):
    """The course's library: the book (its PDF staged in build/<course>/files/) and every video source."""
    subj, sid = c["book"]
    out = []
    if c.get("volumes") == []:
        out = []  # no free book: the Library lists the videos only
    # (file, id suffix, title, detail): one Library entry per PDF; Calculus comes in three volumes
    for name, suffix, title, detail in c.get("volumes") if c.get("volumes") is not None else [("book.pdf", "", c["book_title"], f"Book, {len(book(c)['chapters'])} chapters")]:
        pdf, dst = os.path.join(DATA, subj, sid, "pdf", name), os.path.join(outdir(c["id"], "files"), name)
        if os.path.exists(pdf) and not os.path.exists(dst):
            os.link(pdf, dst)
        if not os.path.exists(dst):
            print(f"warning: no {pdf}; the book source has no file", file=sys.stderr)
        out.append({"id": sid + suffix, "kind": "book", "title": title, "detail": detail,
                    "file": name if os.path.exists(dst) else None, "videos": []})
    titles = {s["id"]: s["title"] for s in json.load(open(os.path.join(REPO, "docs", "curriculum", "manifest.json")))["sources"]}
    seen = set()
    for subj, sid, *_ in c["primary"] + c["supplements"] + list(c.get("intuition", {}).values()):
        if sid in seen:
            continue
        seen.add(sid)
        vids = videos(subj, sid, playable=True)
        n = len(vids)
        out.append({"id": sid, "kind": "videos", "title": titles.get(sid, sid).replace(" - ", ": "),
                    "detail": f"Video course, {n} videos" if n > 1 else "1 video", "file": None,
                    "videos": [{"id": v, "title": t, "seconds": d} for v, (t, d) in vids.items()]})
    return out


def bundle_exercises(c, exercises):
    # OpenStax is the fallback source: the app serves a skill's exercises from the digests (MIT OCW, books) first.
    return [{"id": str(uuid.uuid5(NS, f"{c['id']}:{x['id']}")), "skill": k, "difficulty": d,
             "prompt": x["problem"], "answer": x["answer"], **({"fallback": True} if x.get("fallback") else {})}
            for k, d, x in exercises]


def cmd_mc(c, jobs, limit=None):
    exs = json.load(open(os.path.join(DATA, "build", c["id"], f"{c['id']}.quire.json")))["exercises"]
    mc.run(DATA, c["id"], "math", exs, claude, log, jobs, limit)


def cmd_assemble(c):
    objs, tps, m, more, gen = objectives(c), topics(c), mapping(c), extras(c), generated(c)
    skills, exercises, units = [], [], []
    for key, ci, chapter, section, obj, sec in objs:
        e = m.get(key, {})
        lp = os.path.join(DATA, "build", c["id"], "lessons", key + ".json")
        lesson = None
        if os.path.exists(lp):
            L = json.load(open(lp))
            first = next((tps[i] for i in e.get("clips", []) if i in tps), None)
            ex = L.get("example") or {}
            lesson = {"clip": clip(first) if first else None, "rule": L["rule"], "why": L.get("why", ""),
                      "example": {"problem": ex["problem"], "steps": ex.get("steps", []), "answer": ex.get("answer", "")} if ex.get("problem") and ex.get("answer") else None,
                      "mistake": L.get("mistake", ""), "sourceRef": f"{c['book_title']}, {section}"}
        skills.append({"key": key, "title": obj["title"], "summary": e.get("summary", ""),
                       "prerequisites": e.get("prerequisites", []),
                       "examples": [x["problem"][:200] for x in obj["tries"][:3]], "lesson": lesson})
        practice = [x for x in obj["practice"] if usable(x)] + assigned(c, sec, obj)
        for d, x in more.get(key, []) + gen.get(key, []):
            exercises.append((key, d, x))
        for x in obj["tries"]:
            if usable(x):
                exercises.append((key, 2, {**x, "fallback": True}))
        for i, x in enumerate(practice):
            exercises.append((key, 1 + min(3, 1 + 3 * i // max(1, len(practice))), {**x, "fallback": True}))
        if not units or units[-1]["title"] != chapter:
            units.append({"title": chapter, "focus": "", "skills": [], "intuition": None, "sections": []})
        units[-1]["skills"].append(key)
        si = key.split(".")[2]
        title = f"{ci}.{si} {section}"
        if not units[-1]["sections"] or units[-1]["sections"][-1]["title"] != title:
            units[-1]["sections"].append({"title": title, "skills": []})
        units[-1]["sections"][-1]["skills"].append(key)
    for u in units:
        if u["title"] in c.get("intuition", {}):
            subj, sid, channel, *pick = c["intuition"][u["title"]]
            vids = videos(subj, sid)
            vid = pick[0] if pick else next(iter(vids))
            title, dur = vids[vid]
            u["intuition"] = {"videoID": vid, "start": 0, "end": dur or None, "title": title, "channel": channel}
    exs = bundle_exercises(c, exercises)
    counts = mc.merged(DATA, c["id"], "math", exs)
    bundle = {"format": "quire-curriculum", "version": c.get("version", VERSION), "id": c["id"], "title": c["title"], "subject": "math",
              "credit": (c.get("credit") or f"Exercises and lesson examples from {c['book_title']} (CC BY-NC-SA 4.0)")
                        + "".join(f"; exercises from {cr}" for _, _, cr, _ in c.get("extras", []))
                        + "; worked examples from the video lectures. Video clips play from YouTube.",
              "sources": sources(c), "units": units, "skills": skills, "exercises": exs}
    path = os.path.join(outdir(c["id"]), f"{c['id']}.quire.json")
    json.dump(bundle, open(path, "w"), ensure_ascii=False, indent=1)
    with_lesson = sum(1 for s in skills if s["lesson"])
    with_clip = sum(1 for s in skills if s["lesson"] and s["lesson"]["clip"])
    print(f"{path}: {len(units)} units, {len(skills)} skills ({with_lesson} with lesson, {with_clip} with clip), "
          f"{len(bundle['exercises'])} exercises, mc {counts}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("step", choices=["generate", "outline", "map", "assign", "extras", "lessons", "mc", "assemble", "all"])
    ap.add_argument("course", choices=sorted(COURSES))
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--limit", type=int)
    a = ap.parse_args()
    c = dict(COURSES[a.course], id=a.course)
    if c.get("spine") and a.step in ("outline", "all"):
        cmd_outline(c)
    if a.step in ("map", "all"):
        cmd_map(c, a.jobs)
    if a.step in ("assign", "all"):
        cmd_assign(c, a.jobs)
    if a.step in ("extras", "all"):
        cmd_extras(c, a.jobs)
    if a.step in ("lessons", "all"):
        cmd_lessons(c, a.jobs, a.limit)
    if a.step == "generate":
        cmd_generate(c, a.jobs)
    if a.step == "mc":
        cmd_mc(c, a.jobs, a.limit)
    if a.step in ("assemble", "all"):
        cmd_assemble(c)


if __name__ == "__main__":
    main()
