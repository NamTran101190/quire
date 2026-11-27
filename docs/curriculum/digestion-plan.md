# Curriculum digestion plan

Quire will ship preloaded with a math program built from the "Complete Math Self-Study Roadmap" (github.com/Jaybhade/Math-self-study-roadmap). Digesting material in the app costs too much, so it happens once, on the Mac, with Claude Haiku 5.5. A later step turns the digests into Quire's skills, lessons and exercise bank.

Planned and tested 2026-11-26. Nothing is built into the app yet.

## Files

| File | What it is |
|---|---|
| `manifest.json` | Every source: 23 subjects, 125 sources, with URLs, video counts and hours. Each playlist link was checked on 2026-11-26. |
| `books-to-buy.md` | Paid books, in the order you will need them. |
| `haiku-runbook.md` | How to run the digestion, by hand or from a Haiku session. |
| `digest-prompt.md` | The prompt Haiku gets for each unit, and the digest format. |
| `scripts/curriculum/prep.py` | Fetches units, runs Haiku on each, checks the results. |

## What changed from the roadmap

The roadmap's links were checked one by one.

- **Broken:** Professor Leonard's Trigonometry playlist and The Math Sorcerer's ODE playlist no longer exist. Leonard's trigonometry lectures are items 74 to 115 of his Precalculus playlist. The Math Sorcerer's 22 ODE lectures are in a viewer's playlist.
- **Missing:** the roadmap gives no link for Leonard's Pre-Algebra, Calculus 2 or Calculus 3, Khan's arithmetic and pre-algebra, or Richard Delaware. All were found. Leonard's Pre-Algebra videos are his own uploads, but only a viewer has put them in a playlist.
- **Re-uploads replaced:** 3Blue1Brown's Essence of Calculus and Strang's 18.06 lectures now point to the official playlists.
- **Not digested:** Jason Gibson's courses sit behind a paid subscription.
- **Intuition added:** 26 short visual sources (3Blue1Brown, Mathemaniac, Welch Labs, Cofiber, Aleph 0 and others) for the subjects where the roadmap gives no intuition step. Each was checked to allow embedding. Pre-algebra, algebra and functional analysis have only stand-alone videos; nothing good exists as a series.
- **Added:** free texts where the roadmap names only paid ones (Lebl, Judson, Axler 4th ed.), MIT OCW problem sets for every subject that has them, and OpenStax books as computational drill.

## How each source becomes a digest

Every source is split into **units**: one video, one MIT OCW problem set with its solutions, or 20 pages of a book. Haiku digests one unit at a time, each in a fresh `claude -p` call, so context never builds up. It writes one JSON file per unit: topics (each tagged with a roadmap topic), rules, common mistakes, prerequisites, worked examples with answers, and exercises with answers where the source has them.

- **Videos:** the script downloads YouTube captions and merges them into one timestamped line per 30 seconds. Raw captions repeat every phrase two or three times, so this cuts tokens. Videos without captions are transcribed locally with Whisper large-v3-turbo on the Mac's GPU.
- **Board work:** captions mishear math and miss what is written on the board. When Haiku is unsure of any worked example, it flags the unit. A second pass saves up to 60 frames from the video (one per 20 s, duplicates dropped), and Haiku checks the unsure examples against them. In testing this recovered a problem the lecturer never read aloud.
- **MIT OCW:** the script downloads the course zip, keeps the problem, solution and exam PDFs, and pairs each problem set with its solutions.
- **Books:** free PDFs are split into 20-page units. A paid book joins once you put its PDF in its `raw/` folder.
- **OpenStax:** not digested. Its source on GitHub tags every exercise with its answer, so a local parser reads it exactly and for free. That parser is part of the build step below.

Each source has a `digest` value in the manifest: `yes`, `after_purchase`, `parse` (OpenStax), `manual` (the Princeton exam archive: save its pages as PDF first) or `no`.

## Where the digests go

Everything lives in `staging/curriculum/`, which git ignores. Transcripts and book pages are copyrighted and for personal use only, like the Algebraic Skills PDF already in `staging/`.

```
staging/curriculum/
  runs.tsv                       one line per Haiku call: cost, tokens, time, result
  <subject>/                     e.g. 04-calculus, numbered in roadmap order
    <source>/                    e.g. leonard-calculus-1, as in manifest.json
      index.tsv                  every unit: number, ref (video id, file group or pages), title, status
      raw/                       PDFs (OCW, books)
      units/NNN-<ref>.txt        what Haiku reads: a clean transcript, or the PDFs and pages to open
      units/NNN-<ref>.partK.txt  long transcripts split at about 40K tokens
      frames/NNN-<ref>/          key frames, only for flagged videos; file name = time in the video
      digests/NNN-<ref>.json     what Haiku writes, one per unit file
```

The build step only needs `manifest.json` and the `digests/` folders.

## Order

Waves follow the roadmap's phases. Within a wave, primary sources come before supplements, and videos before problem sets. `prep.py next` always names the next source.

| Wave | Phases | Primary | Supplements |
|---|---|---|---|
| 1 | 0 and 1: pre-algebra to precalculus | 205 videos, 169 h | 481 videos, 151 h |
| 2 | 2: calculus, linear algebra, discrete math, probability and statistics, ODEs | 545 videos, 374 h | 210 videos, 180 h |
| 3 | Proofs bridge and 3 | 346 videos, 123 h | 205 videos, 90 h |
| 4 | 4: graduate topics | 95 videos, 115 h | 23 videos, 30 h |

Plus 12 MIT OCW courses and 7 free books across the waves.

## Cost and time

Measured on test runs, at Haiku 5.5 rates ($0.10 and $0.50 per million input and output tokens). If Claude Code runs on a subscription, these figures count against its usage limits instead of being billed.

| Unit | Cost | Time |
|---|---|---|
| Lecture, first pass | about $0.009 per hour of video | 25 to 45 s |
| Lecture, frames pass | about $0.012 per lecture | 30 s, plus about 30 s to download |
| OCW problem set with solutions | $0.003 to $0.011 | 13 to 44 s |
| 20 book pages | about $0.012 | about 30 s |

All 1,230 hours of video come to about $25 if every lecture needs frames. Wave 1 and wave 2 primaries come to about $11. With 3 calls in parallel, wave 1 primaries take about 2 to 3 hours.

Each call stays under 40K tokens of content plus Claude Code's own prompt, well below the 100K mark where Haiku's price rises fivefold.

## After digestion: the build step

This runs with a stronger model, because it needs judgment. How it is built so far is in `docs/STATUS.md` ("Courses"); for wave 1 courses, the OpenStax book's objectives serve as the skill list, which settles step 2 without merging.

1. Parse the OpenStax books into exercises with answers.
2. Merge topics across a subject's sources into one skill list. Topic keys differ between sources; `roadmap_topic` groups them first.
3. Link prerequisites within and across subjects, following the roadmap's dependency map.
4. Check every answer that did not come from a printed solution (lecture examples, low-confidence ones): keep it only if a second independent solve agrees. This is the owner's rule from 2026-11-20.
5. Write one bundle per subject in the format `TutorCore` imports, with lessons drawn from the digests' rules, examples and mistakes, and each skill linked to its book page and its video clip (video id, from the topic's `start` to the next topic's `start`).
6. Show the learner one path per subject: one primary video course and one primary text (the roadmap's "one trusted path"). Supplements stay out of sight; they add exercises to the bank and a second explanation when the learner is stuck.
7. Turn each subject's exit checklist from the roadmap into a checkpoint test taken under exam conditions: no hints, timed.

## Open questions

- Quire grades handwritten computation well and proofs poorly. Waves 3 and 4 are almost all proofs, so they can be digested now but need a proof-grading design before they are useful in the app.
- The Algebraic Skills book could stay its own subject, or join the new skills so its exercises land in the same bank.
