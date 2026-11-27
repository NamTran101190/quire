#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# ///
"""Build a Quire curriculum bundle for one course from an OpenStax book and the video digests.

  build.py map <course>       Opus, one call per chapter: prerequisites and video clips per objective
  build.py lessons <course>   Opus, one call per objective: the lesson
  build.py assemble <course>  write staging/curriculum/build/<course>/<course>.quire.json
  build.py all <course>       the three in order

Every step saves its output per chapter or objective and skips what exists, so reruns are cheap.
The book's objectives are the skills, in book order. Exercises are the book's try-its and practice
exercises that have an official answer and no figure.
"""
import argparse, concurrent.futures as cf, csv, glob, json, os, re, subprocess, sys, time, uuid

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DATA = os.path.join(REPO, "staging", "curriculum")
MODEL = "claude-opus-5-5"

COURSES = {
    "prealgebra": dict(
        title="Pre-algebra", book=("00-prealgebra", "openstax-prealgebra-2e"), slug="prealgebra-2e",
        book_title="OpenStax Prealgebra 2e",
        primary=[("00-prealgebra", "leonard-prealgebra", "Professor Leonard")],
        supplements=[("00-prealgebra", "khan-arithmetic", "Khan Academy"), ("00-prealgebra", "khan-prealgebra", "Khan Academy")],
        intuition={"Polynomials": ("00-prealgebra", "3b1b-triangle-of-power", "3Blue1Brown")}),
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


def videos(subj, sid):
    """{video id: (title, duration)} from a source's index."""
    rows = csv.DictReader(open(os.path.join(DATA, subj, sid, "index.tsv")), delimiter="\t")
    return {r["ref"]: (r["title"], int(r["duration_s"] or 0)) for r in rows}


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


def claude(prompt, effort="medium"):
    """One fresh Opus call with no tools. Returns (parsed JSON, cost)."""
    cmd = ["claude", "-p", prompt, "--model", MODEL, "--effort", effort, "--tools", "", "--strict-mcp-config",
           "--no-session-persistence", "--output-format", "json"]
    p = subprocess.run(cmd, cwd=REPO, capture_output=True, text=True)
    out = json.loads(p.stdout)
    text = out.get("result", "")
    m = re.search(r"\{.*\}", text, re.S)
    if not m:
        raise ValueError(f"no JSON in reply: {text[:200]}")
    return json.loads(m.group(0)), out.get("total_cost_usd", 0)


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


def cmd_assemble(c):
    objs, tps, m = objectives(c), topics(c), mapping(c)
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
                      "example": {"problem": ex["problem"], "steps": ex.get("steps", []), "answer": ex["answer"]} if ex.get("problem") else None,
                      "mistake": L.get("mistake", ""), "sourceRef": f"{c['book_title']}, {section}"}
        skills.append({"key": key, "title": obj["title"], "summary": e.get("summary", ""),
                       "prerequisites": e.get("prerequisites", []),
                       "examples": [x["problem"][:200] for x in obj["tries"][:3]], "lesson": lesson})
        usable = [x for x in obj["practice"] if x["answer"] and not x["has_media"]]
        for x in obj["tries"]:
            if x["answer"] and not x["has_media"]:
                exercises.append((key, 2, x))
        for i, x in enumerate(usable):
            exercises.append((key, 1 + min(3, 1 + 3 * i // max(1, len(usable))), x))
        if not units or units[-1]["title"] != chapter:
            units.append({"title": chapter, "focus": "", "skills": [], "intuition": None})
        units[-1]["skills"].append(key)
    for u in units:
        if u["title"] in c.get("intuition", {}):
            subj, sid, channel = c["intuition"][u["title"]]
            vid, (title, dur) = next(iter(videos(subj, sid).items()))
            u["intuition"] = {"videoID": vid, "start": 0, "end": dur or None, "title": title, "channel": channel}
    bundle = {"format": "quire-curriculum", "version": 1, "id": c["id"], "title": c["title"], "subject": "math",
              "credit": f"Exercises and lesson examples from {c['book_title']} (CC BY-NC-SA 4.0). Video clips play from YouTube.",
              "units": units, "skills": skills,
              "exercises": [{"id": str(uuid.uuid5(NS, f"{c['id']}:{x['id']}")), "skill": k, "difficulty": d,
                             "prompt": x["problem"], "answer": x["answer"]} for k, d, x in exercises]}
    path = os.path.join(outdir(c["id"]), f"{c['id']}.quire.json")
    json.dump(bundle, open(path, "w"), ensure_ascii=False, indent=1)
    with_lesson = sum(1 for s in skills if s["lesson"])
    with_clip = sum(1 for s in skills if s["lesson"] and s["lesson"]["clip"])
    print(f"{path}: {len(units)} units, {len(skills)} skills ({with_lesson} with lesson, {with_clip} with clip), "
          f"{len(bundle['exercises'])} exercises")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("step", choices=["map", "lessons", "assemble", "all"])
    ap.add_argument("course", choices=sorted(COURSES))
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--limit", type=int)
    a = ap.parse_args()
    c = dict(COURSES[a.course], id=a.course)
    if a.step in ("map", "all"):
        cmd_map(c, a.jobs)
    if a.step in ("lessons", "all"):
        cmd_lessons(c, a.jobs, a.limit)
    if a.step in ("assemble", "all"):
        cmd_assemble(c)


if __name__ == "__main__":
    main()
