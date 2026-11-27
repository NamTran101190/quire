# Digestion runbook

How to digest the sources in `manifest.json`. The why is in `digestion-plan.md`.

The digesting itself is done by `scripts/curriculum/prep.py run`, which starts one fresh Claude Haiku 5.5 call per unit (`claude -p`, low effort, only the Read and Write tools, no MCP servers). You can run the commands yourself, or hand this file to a Claude Code session on Haiku.

## Setup, once

Run from the repo root (`~/dev/tutor`). All were installed and tested on 2026-11-26.

- `yt-dlp`, `ffmpeg`, `deno` (yt-dlp uses it to solve YouTube's download challenge), `poppler` (the Read tool needs `pdftoppm` to open PDF page ranges): `brew install yt-dlp ffmpeg deno poppler`
- `mlx-whisper`, for videos without captions: `uv tool install mlx-whisper` (Apple silicon only; it runs Whisper large-v3-turbo on the GPU and downloads the model on first use)
- `uv`, which runs `prep.py` with its one dependency, `pypdf`
- `claude`, signed in

## The loop

```bash
scripts/curriculum/prep.py next              # name of the next source, e.g. leonard-prealgebra
scripts/curriculum/prep.py prep <source>     # fetch its units
scripts/curriculum/prep.py run <source>      # digest every unit not yet digested (3 at a time)
scripts/curriculum/prep.py run <source> --frames   # second pass for videos Haiku flagged
scripts/curriculum/prep.py check <source>    # must end with 0 to fix and 0 want frames
```

Repeat until `next` prints `nothing left`. `--wave N` on `next` and `list` keeps to one wave; start with `--wave 1`.

Every command can be rerun safely. `prep` fetches only what is missing, and `run` skips units that already have a valid digest. Use `--limit N` to try a few units first, and `--jobs N` to change how many calls run at once.

Transcribing takes about 13 minutes per hour of lecture, against about 11 seconds for captions. To keep Haiku busy, run `prep <source> --no-whisper` over a whole wave first, digest that, then prep again without the flag to transcribe the videos that have no captions.

`scripts/curriculum/prep.py list` shows progress for every source.

## Batches and running jobs side by side

`batch` runs the whole loop over many sources in plan order, so one command can run for hours:

```bash
scripts/curriculum/prep.py batch --kinds yt --wave 1 --no-whisper   # captioned videos of wave 1
scripts/curriculum/prep.py batch --kinds yt --wave 1                # then the rest, transcribed
scripts/curriculum/prep.py batch --kinds ocw,book                   # MIT OCW and books, all waves
```

Send each batch's output to its own file in `staging/curriculum/logs/`, for example `>> staging/curriculum/logs/books-ocw.log 2>&1`.

Rules for running more than one job:

- Each source has a lock (`.lock` in its folder, holding the job's process id). A second job skips a locked source, and a lock left by a job that died is taken over. Two jobs can never fetch or digest the same units.
- Run at most one captions pass (`--no-whisper`) at a time. Two would double the requests to YouTube and risk being blocked. A transcribing pass (no `--no-whisper`) downloads only a few audio files an hour, so one captions pass may run beside it. Run only one transcribing pass at a time: each uses the whole GPU. Books and OCW never touch YouTube.
- Each job runs `--jobs` Haiku calls at once (3 by default). Two jobs means 6 at a time, which uses a subscription's limit twice as fast.
- A stopped or failed batch loses nothing: rerun the same command. Fetched units and valid digests are kept.

## When something fails

| You see | Do |
|---|---|
| `FIX <unit>: ...` from `check` | Delete that digest and rerun `run`. If it fails twice, read the last column of `staging/curriculum/runs.tsv`: it holds Haiku's own reply. |
| `run` fails a unit with a `fail ...` reply about PDFs | Check `pdftoppm` is installed. |
| A unit marked `unavailable` | The video is private or deleted. Leave it. |
| `prep` fails on a playlist | Check the URL in `manifest.json` still works in a browser. If the playlist is gone, find a replacement, update the manifest entry, delete that source's folder and prep again. |
| Book or `manual` source | `prep` says where to put the files. See `books-to-buy.md`. |

## If you are a Claude Code session running this

Your job is to run the loop above. The digesting happens in separate Haiku calls, so keep your own context small:

1. Run only the `prep.py` commands. Do not open files in `units/`, `digests/`, `frames/` or `raw/`, and do not digest anything yourself.
2. Work on one source at a time, in the order `next` gives, wave 1 first.
3. After each `run`, run `check`. If it reports units to fix, follow the table above once. If they still fail, note them and move on.
4. Do not change `digest-prompt.md`, `prep.py` or `manifest.json`. If something looks wrong with them, stop and report.
5. Stop after the wave you were asked to do. Report what was digested, what failed, and the total in the cost column of `runs.tsv`.

## The digest format

Defined in `digest-prompt.md`. `check` enforces it: every file needs `schema`, `source_id`, `unit`, `transcript_quality`, `needs_frames`, `frames_used`, `topics`, `worked_examples` and `exercises`; every topic needs `key`, `title`, `roadmap_topic` and `summary`; every example and exercise needs `problem` and `answer`.
