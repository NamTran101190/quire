#!/usr/bin/env python3
"""Find Dutch videos for each Delftse methode lesson and write a background note and quiz from them.

Usage: delft_videos.py queries|search|pick|all [--book nva|twr] [--jobs N] [--limit N]

  queries  Opus writes 3 Dutch YouTube searches per lesson (one call per book)
  search   yt-dlp runs them; keeps public, embeddable videos of 1 to 15 minutes with Dutch captions,
           and saves their captions as timestamped lines
  pick     per lesson, Opus reads the candidates' transcripts and picks a short Big Picture clip and a
           main video, writes a background note at the lesson's level and 6 multiple-choice questions
           answerable from the videos; a blind second solve keeps only the questions both agree on

Output: staging/curriculum/build/<book>/videos/{queries.json, cand/<id>.info.json|.txt, pick/NN.json}.
YouTube is asked politely: one request at a time with a pause, so it can run beside a captions pass.
"""
import argparse
import concurrent.futures as cf
import glob
import json
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from build import claude  # noqa: E402
from delft_build import BOOKS, load, log, outdir  # noqa: E402

LEVEL = {"nva": "A1 to A2 (beginner)", "twr": "A2 to B1 (intermediate)"}

QUERY_PROMPT = """Below are the lessons of the Dutch course "{book}" (level {level}). For each lesson, write 3 YouTube searches, in Dutch, that would find short videos in Dutch about the lesson's topic and about life in the Netherlands around it: NOS Jeugdjournaal, Het Klokhuis, Schooltv, NOS, or for beginner everyday topics, Dutch-teaching channels that speak Dutch slowly (e.g. Bart de Pau). Make the searches specific to the Netherlands (e.g. "jeugdjournaal deltawerken", "klokhuis huisarts").

Lessons (number | title | opening of the text):
{lessons}

Reply with only this JSON:
{{"lessons": [{{"n": 1, "queries": ["...", "...", "..."]}}]}}"""

PICK_PROMPT = """You are adding videos about the Netherlands to lesson {n} of the Dutch course "{book}" (level {level}) for an adult English speaker who lives in the Netherlands.

Lesson {n}: "{title}"
{text}

Candidate videos (id | channel | title | minutes), each with its Dutch transcript (lines start with the second they begin):
{cands}

Choose:
- big_picture: a short clip (1 to 4 minutes) that introduces the lesson's topic, shown before the lesson starts. Give id, start and end seconds (a stretch of one video).
- main: the best video (or stretch of one, 2 to 10 minutes) to watch with this lesson: about the Netherlands, clear Dutch, close to the learner's level. Give id, start and end seconds. It may be the same video as big_picture only if nothing else fits.
- note: a background note in simple Dutch at the lesson's level, 80 to 150 words, about the Netherlands and this topic. Use only facts said in the chosen videos or the lesson text.
- note_en: one English sentence saying what the note is about.
- quiz: 6 multiple-choice questions in Dutch, each answerable from the main video's chosen stretch (most) or the big picture clip, with 4 options and exactly one right. Test facts and understanding, not trivia like exact numbers unless the video stresses them. "correct" is the 0-based index of the right option; vary its position.
If no candidate is about the topic and in Dutch, reply {{"none": true}}.

Reply with only this JSON:
{{"big_picture": {{"id": "...", "start": 0, "end": 180}}, "main": {{"id": "...", "start": 0, "end": 420}}, "note": "...", "note_en": "...",
 "quiz": [{{"question": "...", "options": ["...", "...", "...", "..."], "correct": 0}}]}}"""

VERIFY_PROMPT = """Answer these multiple-choice questions using only the video transcripts below.

{cands}

Questions:
{questions}

Reply with only this JSON, one 0-based option index per question:
{{"answers": [0, 2, ...]}}"""


def vdir(book, *parts):
    return outdir(book, "videos", *parts)


def cmd_queries(book):
    path = os.path.join(vdir(book), "queries.json")
    if os.path.exists(path):
        return
    t0 = time.time()
    lessons = "\n".join(f"{l['n']} | {l['title']} | {l['text'][:250].replace(chr(10), ' ')}" for l in load(book)["lessons"])
    out, cost = claude(QUERY_PROMPT.format(book=BOOKS[book]["title"], level=LEVEL[book], lessons=lessons), "low")
    json.dump(out, open(path, "w"), ensure_ascii=False, indent=1)
    log(book, "videos", "queries", cost, t0)


def ytdlp(*args):
    time.sleep(1.5)
    return subprocess.run(["yt-dlp", *args], capture_output=True, text=True)


def vtt_lines(path):
    """Captions as one line per ~20 s: '123 text'. Auto captions repeat lines; keep each new phrase once."""
    out, cur_t, cur, seen = [], None, [], set()
    for block in open(path, encoding="utf-8").read().split("\n\n"):
        m = re.search(r"(\d+):(\d+):(\d+)\.\d+ -->", block)
        if not m:
            continue
        t = int(m[1]) * 3600 + int(m[2]) * 60 + int(m[3])
        for line in block.splitlines()[1:]:
            line = re.sub(r"<[^>]+>", "", line).strip()
            if not line or "-->" in line or line in seen:
                continue
            seen.add(line)
            if cur_t is None:
                cur_t = t
            cur.append(line)
        if cur and t - cur_t >= 20:
            out.append(f"{cur_t} {' '.join(cur)}")
            cur_t, cur = None, []
    if cur:
        out.append(f"{cur_t} {' '.join(cur)}")
    return out


def cmd_search(book, limit=None):
    queries = json.load(open(os.path.join(vdir(book), "queries.json")))["lessons"]
    cand_dir = vdir(book, "cand")
    fpath = os.path.join(vdir(book), "found.json")
    found = {int(k): v for k, v in json.load(open(fpath)).items()} if os.path.exists(fpath) else {}
    for item in queries[:limit] if limit else queries:
        n, ids = item["n"], []
        if n in found:
            continue
        for q in item["queries"]:
            r = ytdlp("--flat-playlist", "-J", f"ytsearch8:{q}")
            try:
                entries = json.loads(r.stdout).get("entries", [])
            except json.JSONDecodeError:
                continue
            for e in entries:
                d = e.get("duration") or 0
                if 60 <= d <= 900 and e["id"] not in ids:
                    ids.append(e["id"])
        keep = []
        for vid in ids[:8]:
            info = os.path.join(cand_dir, f"{vid}.info.json")
            if not os.path.exists(info):
                ytdlp("--skip-download", "--write-info-json", "--write-subs", "--write-auto-subs", "--sub-langs", "nl.*",
                      "--sub-format", "vtt", "-o", os.path.join(cand_dir, "%(id)s"), f"https://www.youtube.com/watch?v={vid}")
            if not os.path.exists(info):
                continue
            meta = json.load(open(info))
            subs = sorted(glob.glob(os.path.join(cand_dir, f"{vid}*.vtt")))
            if not meta.get("playable_in_embed") or meta.get("availability") not in (None, "public") or not subs:
                continue
            txt = os.path.join(cand_dir, f"{vid}.txt")
            if not os.path.exists(txt):
                # Prefer human captions (nl) over automatic ones (nl-orig or similar).
                best = next((s for s in subs if s.endswith(".nl.vtt")), subs[0])
                open(txt, "w").write("\n".join(vtt_lines(best)))
            keep.append(vid)
        found[n] = keep
        print(f"{book} {n}: {len(keep)} candidates", flush=True)
        json.dump(found, open(os.path.join(vdir(book), "found.json"), "w"), indent=1)


def cand_block(book, vid, chars=6000):
    meta = json.load(open(os.path.join(vdir(book, "cand"), f"{vid}.info.json")))
    text = open(os.path.join(vdir(book, "cand"), f"{vid}.txt")).read()[:chars]
    return f"### {vid} | {meta.get('channel')} | {meta.get('title')} | {round((meta.get('duration') or 0) / 60, 1)}\n{text}"


def pick_one(book, lesson, vids):
    path = os.path.join(vdir(book, "pick"), f"{lesson['n']:02d}.json")
    if os.path.exists(path) or not vids:
        return 0.0
    t0, cost = time.time(), 0.0
    try:
        cands = "\n\n".join(cand_block(book, v) for v in vids[:6])
        out, c = claude(PICK_PROMPT.format(n=lesson["n"], book=BOOKS[book]["title"], level=LEVEL[book],
                                           title=lesson["title"], text=lesson["text"][:2500], cands=cands), "medium")
        cost += c
        if not out.get("none"):
            chosen = {out["main"]["id"], out["big_picture"]["id"]}
            if not chosen <= set(vids):
                raise ValueError(f"picked unknown video {chosen - set(vids)}")
            quiz = out.get("quiz", [])
            check, c = claude(VERIFY_PROMPT.format(
                cands="\n\n".join(cand_block(book, v, 12000) for v in chosen),
                questions="\n".join(f"{i + 1}. {q['question']}\n" + "\n".join(f"   {k}) {o}" for k, o in enumerate(q["options"]))
                                    for i, q in enumerate(quiz))), "low")
            cost += c
            answers = check.get("answers", [])
            out["quiz"] = [q for i, q in enumerate(quiz) if i < len(answers) and answers[i] == q["correct"]]
            out["dropped"] = len(quiz) - len(out["quiz"])
            for k in ("main", "big_picture"):
                meta = json.load(open(os.path.join(vdir(book, "cand"), f"{out[k]['id']}.info.json")))
                out[k].update(title=meta.get("title", ""), channel=meta.get("channel", ""))
        json.dump(out, open(path, "w"), ensure_ascii=False, indent=1)
        log(book, "videos", str(lesson["n"]), cost, t0)
    except Exception as e:  # noqa: BLE001
        log(book, "videos", str(lesson["n"]), cost, t0, str(e)[:200])
    return cost


def cmd_pick(book, jobs, limit=None):
    found = json.load(open(os.path.join(vdir(book), "found.json")))
    lessons = load(book)["lessons"][:limit] if limit else load(book)["lessons"]
    with cf.ThreadPoolExecutor(jobs) as ex:
        total = sum(ex.map(lambda l: pick_one(book, l, found.get(str(l["n"]), [])), lessons))
    print(f"{book} videos: {len(os.listdir(vdir(book, 'pick')))} lessons picked, ${total:.2f} this run")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("step", choices=["queries", "search", "pick", "all"])
    ap.add_argument("--book", choices=list(BOOKS), action="append")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--limit", type=int)
    a = ap.parse_args()
    for book in a.book or list(BOOKS):
        if a.step in ("queries", "all"):
            cmd_queries(book)
        if a.step in ("search", "all"):
            cmd_search(book, a.limit)
        if a.step in ("pick", "all"):
            cmd_pick(book, a.jobs, a.limit)


if __name__ == "__main__":
    main()
