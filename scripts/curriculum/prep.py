#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["pypdf>=5"]
# ///
"""Prepare curriculum sources, digest them with Claude Haiku, and check the results.

  prep.py list [--wave N]                  every digestible source and its progress
  prep.py next [--wave N]                  the next source to work on
  prep.py prep <source> [--limit N]        fetch units: transcripts, OCW PDFs, book page ranges
  prep.py run <source> [--limit N] [--jobs J] [--frames]
                                           digest units with Haiku (one fresh `claude -p` per unit)
  prep.py check <source>                   validate digests and report what is left
  prep.py frames <source> <unit-stem>      save key frames for one video

Data lives in staging/curriculum/ (git-ignored). See docs/curriculum/haiku-runbook.md.
"""
import argparse, concurrent.futures as cf, csv, glob, json, os, re, shutil, subprocess, sys, tempfile, time, urllib.request, zipfile

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DOCS = os.path.join(REPO, "docs", "curriculum")
DATA = os.path.join(REPO, "staging", "curriculum")
MODEL = "claude-haiku-5-5"
CHUNK_CHARS = 160_000   # about 40K tokens; keeps every request well under Haiku's 100K price step
BOOK_PAGES = 20         # pages per book unit (the Read tool's limit per call)
YT = ("youtube_playlist", "youtube_videos")
REQUIRED = ("schema", "source_id", "unit", "transcript_quality", "needs_frames", "frames_used", "topics", "worked_examples", "exercises")
OCW_KEEP = re.compile(r"(prob|sol|pset|ps\d|hw\d|exam|ex\d|quiz|final|midterm|test|assign|recit|practice)", re.I)
LAYER_HINT = {
    "intuition": "An overview series: capture the ideas and the picture behind them. Worked examples are optional.",
    "lecture": "A full course: capture every topic, rule and worked example.",
    "problems": "A problem source: capture every problem with its answer; topics only as labels for them.",
    "text": "A textbook: capture definitions, theorems, worked examples and end-of-section exercises.",
}


# ---------- manifest and paths

def manifest():
    return json.load(open(os.path.join(DOCS, "manifest.json")))


def lookup(sid):
    m = manifest()
    for s in m["sources"]:
        if s["id"] == sid:
            return s, next(x for x in m["subjects"] if x["id"] == s["subject"])
    sys.exit(f"unknown source: {sid}")


def sdir(s):
    return os.path.join(DATA, s["subject"], s["id"])


def ts(sec):
    sec = int(sec)
    return f"{sec // 3600}:{sec // 60 % 60:02d}:{sec % 60:02d}"


def read_index(d):
    p = os.path.join(d, "index.tsv")
    return list(csv.DictReader(open(p), delimiter="\t")) if os.path.exists(p) else []


def write_index(d, rows):
    with open(os.path.join(d, "index.tsv"), "w", newline="") as f:
        w = csv.DictWriter(f, ["n", "ref", "title", "duration_s", "status"], delimiter="\t")
        w.writeheader()
        w.writerows(rows)


def stem(r):
    return f"{int(r['n']):03d}-{re.sub(r'[^A-Za-z0-9_.-]', '_', r['ref'])[:60]}"


def units(d):
    """Unit stems (one per units/*.txt, parts counted separately)."""
    return sorted(os.path.basename(p)[:-4] for p in glob.glob(os.path.join(d, "units", "*.txt")))


def write_unit(d, name, header, lines):
    os.makedirs(os.path.join(d, "units"), exist_ok=True)
    parts, cur, size = [], [], 0
    for ln in lines:
        if size + len(ln) > CHUNK_CHARS and cur:
            parts.append(cur); cur, size = [], 0
        cur.append(ln); size += len(ln) + 1
    parts.append(cur)
    for i, p in enumerate(parts, 1):
        suffix = "" if len(parts) == 1 else f".part{i}"
        extra = "" if len(parts) == 1 else f"# part {i} of {len(parts)}\n"
        with open(os.path.join(d, "units", name + suffix + ".txt"), "w") as f:
            f.write(header + extra + "\n" + "\n".join(p) + "\n")
    return len(parts)


# ---------- YouTube

def yt_entries(s):
    if s["kind"] == "youtube_videos":
        out = []
        for v in s["video_ids"]:
            j = json.loads(subprocess.run(["yt-dlp", "-J", "--skip-download", f"https://youtu.be/{v}"],
                                          capture_output=True, text=True).stdout)
            out.append(dict(id=j["id"], title=j["title"], duration=j.get("duration") or 0))
        return out
    cmd = ["yt-dlp", "--flat-playlist", "-J"] + (["--playlist-items", s["items"]] if s.get("items") else []) + [s["url"]]
    j = json.loads(subprocess.run(cmd, capture_output=True, text=True, check=True).stdout)
    return [dict(id=e["id"], title=e["title"], duration=e.get("duration") or 0) for e in j["entries"] if e]


def captions(vid, tmp):
    """[(start_s, text)] from YouTube captions (manual preferred over automatic), or None."""
    subprocess.run(["yt-dlp", "--skip-download", "--write-subs", "--write-auto-subs", "--sub-langs", "en,en-orig,en-US,en-GB",
                    "--sub-format", "json3", "-o", os.path.join(tmp, "%(id)s.%(ext)s"), f"https://youtu.be/{vid}"],
                   capture_output=True, text=True)
    files = sorted(glob.glob(os.path.join(tmp, f"{vid}.*.json3")), key=lambda p: (".en-orig." in p, p))
    if not files:
        return None
    segs = []
    for ev in json.load(open(files[0])).get("events", []):
        text = "".join(x.get("utf8", "") for x in ev.get("segs") or []).replace("\n", " ").strip()
        if text:
            segs.append((ev.get("tStartMs", 0) / 1000, text))
    return segs or None


def whisper(vid, tmp):
    """Fallback for videos without captions: local Whisper large-v3-turbo on the Apple GPU (mlx-whisper)."""
    audio = os.path.join(tmp, f"{vid}.m4a")
    subprocess.run(["yt-dlp", "-f", "bestaudio[ext=m4a]/bestaudio", "-o", audio, f"https://youtu.be/{vid}"],
                   capture_output=True, check=True)
    subprocess.run(["mlx_whisper", audio, "--model", "mlx-community/whisper-large-v3-turbo", "--language", "en",
                    "--output-dir", tmp, "--output-format", "json", "--verbose", "False"], capture_output=True, check=True)
    return [(x["start"], x["text"].strip()) for x in json.load(open(os.path.join(tmp, f"{vid}.json")))["segments"]]


def paragraphs(segs, every=30):
    """One line per ~30 s with its timestamp; drops rolling-caption repeats."""
    lines, start, buf = [], None, []
    for t, text in segs:
        start = t if start is None else start
        if buf and buf[-1] == text:
            continue
        buf.append(text)
        if t - start >= every:
            lines.append(f"[{ts(start)}] " + re.sub(r"\s+", " ", " ".join(buf))); start, buf = None, []
    if buf:
        lines.append(f"[{ts(start)}] " + re.sub(r"\s+", " ", " ".join(buf)))
    return lines


def prep_youtube(s, d, limit, whisper_ok=True):
    rows = read_index(d)
    if not rows:
        rows = [dict(n=i, ref=e["id"], title=e["title"], duration_s=int(e["duration"]), status="new")
                for i, e in enumerate(yt_entries(s), 1)]
        write_index(d, rows)
    done = skipped = 0
    for r in rows:
        if r["status"] != "new" or (limit and done >= limit):
            continue
        with tempfile.TemporaryDirectory() as tmp:
            segs, how = captions(r["ref"], tmp), "captions"
            if not segs and not whisper_ok:
                skipped += 1; continue
            if not segs:
                try:
                    segs, how = whisper(r["ref"], tmp), "whisper"
                except subprocess.CalledProcessError:
                    r["status"] = "unavailable"; write_index(d, rows)
                    print(f"{stem(r)}: no captions and no audio, marked unavailable"); continue
        header = (f"# source: {s['id']} | unit {r['n']} | {r['title']}\n"
                  f"# url: https://youtu.be/{r['ref']} | duration {ts(r['duration_s'] or 0)} | transcript: {how}\n")
        n = write_unit(d, stem(r), header, paragraphs(segs))
        r["status"] = "ready"; write_index(d, rows); done += 1
        print(f"{stem(r)}: {how}, {n} part(s)")
    if skipped:
        print(f"{skipped} videos have no captions; prep again without --no-whisper to transcribe them")


# ---------- MIT OCW

def prep_ocw(s, d):
    raw = os.path.join(d, "raw")
    if not os.path.isdir(raw):
        page = urllib.request.urlopen(s["url"] + "download/").read().decode()
        url = re.search(r'href="([^"]+\.zip)"', page).group(1)
        print(f"downloading {url}")
        with tempfile.TemporaryDirectory() as tmp:
            z = os.path.join(tmp, "c.zip")
            urllib.request.urlretrieve(url, z)
            with zipfile.ZipFile(z) as zf:
                for n in zf.namelist():
                    base = re.sub(r"^[0-9a-f]{32}_", "", os.path.basename(n))
                    if n.lower().endswith(".pdf") and OCW_KEEP.search(base):
                        os.makedirs(raw, exist_ok=True)
                        with zf.open(n) as src, open(os.path.join(raw, base), "wb") as dst:
                            shutil.copyfileobj(src, dst)
    # pair problems with solutions: strip prob/sol endings to get a group key
    groups = {}
    for p in sorted(glob.glob(os.path.join(raw, "*.pdf"))):
        key = re.sub(r"(_?(prob|probs|problems?|sols?|soln|solutions?|s))?\.pdf$", "", os.path.basename(p), flags=re.I)
        groups.setdefault(key, []).append(p)
    rows = [dict(n=i, ref=k, title=k, duration_s=0, status="ready") for i, k in enumerate(sorted(groups), 1)]
    write_index(d, rows)
    for r in rows:
        files = groups[r["ref"]]
        header = f"# source: {s['id']} | unit {r['n']} | {r['ref']}\n# kind: MIT OCW PDFs (problems and their solutions)\n"
        lines = ["Read each PDF below in full (use the pages parameter, at most 20 pages per Read). Pair problems with solutions."]
        lines += [f"- {os.path.relpath(p, REPO)} ({pages(p)} pages)" for p in files]
        write_unit(d, stem(r), header, lines)
    print(f"{len(rows)} units from {sum(len(v) for v in groups.values())} PDFs")


def pages(p):
    from pypdf import PdfReader
    try:
        return len(PdfReader(p).pages)
    except Exception:
        print(f"cannot read {p}; skipped")
        return 0


# ---------- books (free PDFs, or bought ones placed in raw/)

def prep_book(s, d):
    pdfs = sorted(glob.glob(os.path.join(d, "raw", "*.pdf")))
    if not pdfs:
        os.makedirs(os.path.join(d, "raw"), exist_ok=True)
        print(f"Put the book's PDF in {os.path.relpath(d, REPO)}/raw/ and run prep again. Get it from: {s.get('url', 'books-to-buy.md')}")
        return
    rows, n = [], 0
    for p in pdfs:
        total = pages(p)
        for a in range(1, total + 1, BOOK_PAGES):
            b = min(a + BOOK_PAGES - 1, total); n += 1
            r = dict(n=n, ref=f"p{a}-{b}", title=f"{os.path.basename(p)} pages {a}-{b}", duration_s=0, status="ready")
            rows.append(r)
            header = f"# source: {s['id']} | unit {n} | {r['title']}\n# kind: book pages\n"
            write_unit(d, stem(r), header, [f"Read {os.path.relpath(p, REPO)} with pages=\"{a}-{b}\". "
                                            f"Use printed page numbers in refs if visible, else PDF page numbers."])
    write_index(d, rows)
    print(f"{n} units of up to {BOOK_PAGES} pages")


def cmd_prep(a):
    s, _ = lookup(a.source)
    with lock(s):
        prep_source(s, a)


def prep_source(s, a):
    d = sdir(s)
    os.makedirs(os.path.join(d, "digests"), exist_ok=True)
    if s["kind"] in YT:
        prep_youtube(s, d, a.limit, not a.no_whisper)
    elif s["kind"] == "ocw_course":
        prep_ocw(s, d)
    elif s["kind"] == "book":
        prep_book(s, d)
    else:
        print(f"{s['kind']}: no automatic prep. See the runbook. Source: {s.get('url')}")
    report(s)


# ---------- validation and progress

def validate(p, sid):
    try:
        j = json.load(open(p))
    except Exception as e:
        return f"not valid JSON: {e}"
    miss = [k for k in REQUIRED if k not in j]
    if miss:
        return "missing keys: " + ", ".join(miss)
    if j["source_id"] != sid:
        return f"source_id is {j['source_id']}, expected {sid}"
    for t in j["topics"]:
        if any(k not in t for k in ("key", "title", "roadmap_topic", "summary")):
            return "a topic lacks key, title, roadmap_topic or summary"
    for e in j["worked_examples"] + j["exercises"]:
        if "problem" not in e or "answer" not in e:
            return "an example or exercise lacks problem or answer"
    return None


def status(s):
    d = sdir(s)
    us = units(d)
    done, bad, frames = [], [], []
    for u in us:
        p = os.path.join(d, "digests", u + ".json")
        if not os.path.exists(p):
            continue
        err = validate(p, s["id"])
        if err:
            bad.append((u, err)); continue
        done.append(u)
        j = json.load(open(p))
        if j["needs_frames"] and not j["frames_used"]:
            frames.append(u)
    rows = read_index(d)
    return dict(units=us, done=done, bad=bad, frames=frames, unfetched=sum(r["status"] == "new" for r in rows),
                unavailable=sum(r["status"] == "unavailable" for r in rows), prepped=bool(rows) or bool(us))


def report(s):
    st = status(s)
    print(f"{s['id']}: {len(st['done'])}/{len(st['units'])} units digested, {st['unfetched']} not fetched, "
          f"{len(st['bad'])} to fix, {len(st['frames'])} want frames, {st['unavailable']} unavailable")
    return st


def cmd_check(a):
    s, _ = lookup(a.source)
    st = report(s)
    for u, err in st["bad"]:
        print(f"FIX {u}: {err}")
    if st["frames"]:
        print("want frames: " + " ".join(st["frames"]))


class Locked(Exception):
    pass


class lock:
    """One process per source at a time, so two jobs never fetch or digest the same units.
    The lock file holds the owner's pid; a lock left by a process that died is taken over."""
    def __init__(self, s):
        self.p = os.path.join(sdir(s), ".lock"); self.mine = False

    def __enter__(self):
        os.makedirs(os.path.dirname(self.p), exist_ok=True)
        try:
            pid = int(open(self.p).read().strip())
        except (OSError, ValueError):
            pid = None
        if pid and pid != os.getpid():
            try:
                os.kill(pid, 0)
                raise Locked(f"another job (pid {pid}) is working on this source")
            except ProcessLookupError:
                pass
        if pid != os.getpid():
            open(self.p, "w").write(str(os.getpid())); self.mine = True
        return self

    def __exit__(self, *exc):
        if self.mine and os.path.exists(self.p):
            os.remove(self.p)


def digestible(m, wave=None):
    w = {x["id"]: x["wave"] for x in m["subjects"]}
    out = [s for s in m["sources"] if s["digest"] == "yes" and (wave is None or w[s["subject"]] == wave)]
    return sorted(out, key=lambda s: (w[s["subject"]], s["role"] != "primary", s["kind"] not in YT)), w


def cmd_list(a):
    m = manifest()
    todo, w = digestible(m, a.wave)
    for s in todo:
        st = status(s)
        prog = f"{len(st['done'])}/{len(st['units']) + st['unfetched']}" if st["prepped"] else "not prepped"
        print(f"w{w[s['subject']]} {s['role']:<10} {s['id']:<30} {prog}")


def cmd_next(a):
    m = manifest()
    todo, _ = digestible(m, a.wave)
    for s in todo:
        st = status(s)
        if not st["prepped"] or st["unfetched"] or len(st["done"]) < len(st["units"]) or st["frames"]:
            print(s["id"]); return
    print("nothing left")


# ---------- frames

def cmd_frames(a):
    s, _ = lookup(a.source)
    frames_for(s, a.unit)


def frames_for(s, u):
    d = sdir(s)
    vid = next(r["ref"] for r in read_index(d) if u.startswith(stem(r)))
    out = os.path.join(d, "frames", u.split(".part")[0])
    if glob.glob(os.path.join(out, "*.jpg")):
        return sorted(glob.glob(os.path.join(out, "*.jpg")))
    os.makedirs(out, exist_ok=True)
    step, cap = 20, 60
    with tempfile.TemporaryDirectory() as tmp:
        v = os.path.join(tmp, "v.mp4")
        subprocess.run(["yt-dlp", "-f", "bv*[height<=480][ext=mp4]/bv*[height<=480]/b[height<=720]", "-o", v, f"https://youtu.be/{vid}"],
                       check=True, capture_output=True)
        # one frame every 20 s, near-duplicates dropped, 768 px wide; with fps=1/20 a frame's pts counts 20 s steps
        subprocess.run(["ffmpeg", "-loglevel", "error", "-i", v, "-vf",
                        f"fps=1/{step},mpdecimate=hi=64*48:lo=64*20:frac=0.5,scale=768:-2",
                        "-fps_mode", "vfr", "-frame_pts", "1", "-q:v", "5", os.path.join(tmp, "f%06d.jpg")], check=True)
        fr = sorted(glob.glob(os.path.join(tmp, "f*.jpg")))
        if len(fr) > cap:
            fr = [fr[round(i * (len(fr) - 1) / (cap - 1))] for i in range(cap)]
        for f in fr:
            m = re.search(r"f(\d+)", os.path.basename(f))
            shutil.copy(f, os.path.join(out, ts(int(m.group(1)) * step).replace(":", "-") + ".jpg"))
    print(f"{u}: {len(fr)} frames")
    return sorted(glob.glob(os.path.join(out, "*.jpg")))


# ---------- digest with Haiku

def build_prompt(s, subj, d, u, frames=None):
    rows = {stem(r): r for r in read_index(d)}
    r = rows.get(u.split(".part")[0], {})
    unit = dict(n=int(r.get("n", 0)), ref=r.get("ref", u), title=r.get("title", u))
    if s["kind"] in YT:
        unit.update(url=f"https://youtu.be/{r.get('ref')}", duration_s=int(r.get("duration_s") or 0))
    if ".part" in u:
        unit["part"] = int(u.rsplit(".part", 1)[1])
    rel = lambda p: os.path.relpath(p, REPO)
    frames_line = ""
    if frames:
        frames_line = ("- Frames from the video (file name = time, h-mm-ss). Your earlier digest of this unit is "
                       f"`{rel(os.path.join(d, 'digests', u + '.json'))}`: read it, then open only the frames within 2 minutes "
                       "of each low-confidence example, fix those examples, set `frames_used` to true and `needs_frames` to false. "
                       "Rewrite the whole file under every rule below, LaTeX included. "
                       "Frames: " + ", ".join(rel(f) for f in frames))
    tpl = open(os.path.join(DOCS, "digest-prompt.md")).read()
    return tpl.format(
        unit_file=rel(os.path.join(d, "units", u + ".txt")), digest_file=rel(os.path.join(d, "digests", u + ".json")),
        frames_line=frames_line, source_id=s["id"], source_title=s["title"], layer=s["layer"], layer_hint=LAYER_HINT[s["layer"]],
        subject_name=subj["name"], roadmap_topics="\n".join(f"  - {t}" for t in subj["roadmap_topics"]),
        unit_json=json.dumps(unit, ensure_ascii=False))


def digest_one(s, subj, d, u, frames=None):
    prompt = build_prompt(s, subj, d, u, frames)
    cmd = ["claude", "-p", prompt, "--model", MODEL, "--effort", "low", "--tools", "Read,Write", "--allowedTools", "Read,Write",
           "--strict-mcp-config", "--no-session-persistence", "--output-format", "json"]
    t0 = time.time()
    p = subprocess.run(cmd, cwd=REPO, capture_output=True, text=True)
    try:
        out = json.loads(p.stdout)
    except json.JSONDecodeError:
        out = {"result": (p.stdout or p.stderr)[-300:]}
    use = out.get("usage") or {}
    err = validate(os.path.join(d, "digests", u + ".json"), s["id"])
    line = [time.strftime("%Y-%m-%d %H:%M:%S"), s["id"], u, f"{out.get('total_cost_usd', 0):.4f}",
            use.get("input_tokens", 0) + use.get("cache_read_input_tokens", 0) + use.get("cache_creation_input_tokens", 0),
            use.get("output_tokens", 0), f"{time.time() - t0:.0f}s", err or "ok"]
    if err:  # keep Haiku's own reply for diagnosis
        line.append(re.sub(r"\s+", " ", str(out.get("result", "")))[:300])
    with open(os.path.join(DATA, "runs.tsv"), "a") as f:
        f.write("\t".join(map(str, line)) + "\n")
    return u, err, out.get("total_cost_usd", 0)


def cmd_run(a):
    s, subj = lookup(a.source)
    with lock(s):
        run_source(s, subj, a)


def run_source(s, subj, a):
    d = sdir(s)
    st = status(s)
    if a.frames:
        todo = st["frames"]
    else:
        todo = [u for u in st["units"] if u not in st["done"]]
    todo = todo[: a.limit] if a.limit else todo
    if not todo:
        print("nothing to digest; run prep first" if not st["units"] else "all units digested"); report(s); return
    jobs = []
    with cf.ThreadPoolExecutor(a.jobs) as ex:
        for u in todo:
            try:
                fr = frames_for(s, u) if a.frames else None
            except subprocess.CalledProcessError as e:
                print(f"{u}: frames failed ({os.path.basename(e.cmd[0])} exit {e.returncode}); skipped, rerun later")
                continue
            jobs.append(ex.submit(digest_one, s, subj, d, u, fr))
        cost = 0
        for j in cf.as_completed(jobs):
            u, err, c = j.result(); cost += c or 0
            print(f"{u}: {err or 'ok'} (${c or 0:.4f})")
    print(f"spent ${cost:.4f} on {len(jobs)} units")
    report(s)


KINDS = {"yt": YT, "ocw": ("ocw_course",), "book": ("book",)}


def cmd_batch(a):
    """Every source of the chosen kinds (and wave), in plan order: prep, digest, frames, check.
    Sources another job holds are skipped; rerunning picks up where it stopped."""
    m = manifest()
    kinds = sum((KINDS[k] for k in a.kinds.split(",")), ())
    todo, w = digestible(m, a.wave)
    for s in (x for x in todo if x["kind"] in kinds):
        subj = next(x for x in m["subjects"] if x["id"] == s["subject"])
        print(f"=== {s['id']} (wave {w[s['subject']]}) {time.strftime('%H:%M:%S')}", flush=True)
        try:
            with lock(s):
                prep_source(s, argparse.Namespace(limit=None, no_whisper=a.no_whisper))
                run_source(s, subj, argparse.Namespace(limit=None, jobs=a.jobs, frames=False))
                if s["kind"] in YT:
                    run_source(s, subj, argparse.Namespace(limit=None, jobs=a.jobs, frames=True))
        except Locked as e:
            print(f"skipped: {e}")
        except Exception as e:
            print(f"failed: {e!r}; moving on")
        sys.stdout.flush()
    print(f"=== batch done {time.strftime('%H:%M:%S')}")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    for name in ("list", "next"):
        sub.add_parser(name).add_argument("--wave", type=int)
    q = sub.add_parser("prep"); q.add_argument("source"); q.add_argument("--limit", type=int)
    q.add_argument("--no-whisper", action="store_true", help="captions only; leave videos without captions for later")
    r = sub.add_parser("run"); r.add_argument("source"); r.add_argument("--limit", type=int)
    r.add_argument("--jobs", type=int, default=3); r.add_argument("--frames", action="store_true")
    c = sub.add_parser("check"); c.add_argument("source")
    b = sub.add_parser("batch"); b.add_argument("--kinds", default="yt,ocw,book", help="comma list of yt, ocw, book")
    b.add_argument("--wave", type=int); b.add_argument("--jobs", type=int, default=3)
    b.add_argument("--no-whisper", action="store_true")
    f = sub.add_parser("frames"); f.add_argument("source"); f.add_argument("unit")
    a = p.parse_args()
    cmds = {"list": cmd_list, "next": cmd_next, "prep": cmd_prep, "run": cmd_run, "check": cmd_check, "frames": cmd_frames, "batch": cmd_batch}
    try:
        cmds[a.cmd](a)
    except Locked as e:
        sys.exit(f"{getattr(a, 'source', '')}: {e}")


if __name__ == "__main__":
    main()
