# Status

Last updated 2026-11-20. The v2 screens are built and checked in the simulator with sample data. They have not run against the real Claude API or with an Apple Pencil. The handwriting logic in `TutorCore` is done; its screens are not. Next: parked work item 1, the handwriting screens.

## Where it stands

- **Core logic:** `TutorCore` (models, learner model, scheduler, pacing, Claude client, prompts) is done. Its 64 tests pass with `swift test`. Saved state loads even when fields were added later: missing keys fall back to defaults. The grading prompt tells the reader what kind of writing to expect and keeps the fix out of the feedback text.
- **Core for v2, added 2026-11-20:**
  - `Grade.lines` holds per-line readings. A line the grader is unsure of carries other readings, which makes the grade pending. `Tutor.confirm` takes the learner's picks and grades again from the text if a pick differs. `Learner.record` now throws for a pending grade.
  - `SkillReview`: rename, merge or remove found skills before they join the map.
  - `Diagnostic`: about 8 questions, each on the middle of the skills not yet settled. A right answer makes the skill and its prerequisites ready (p = 0.8). Attempts are not counted.
  - `CatchUp`: more minutes a day (capped at 3 times the current), drop not-started skills nothing else needs, or move the date. Dropped skills go in `Goal.droppedSkillKeys`, which plans skip.
  - `Rhythm`: a run of practice days with `Profile.restDaysPerWeek` (default 2) days off a week, and the marks for the week strip.
  - `SkillState.status`: not started, learning, learned (first mastery), retained (a pass 7 or more days after learning) or needs review (a failed check after learning). The learned and retained dates are never cleared, so their counts only grow.
  - Not built: the page ranges and "read 81 of 84 pages" on the Review Skills sheet. Skill extraction does not return them yet.
  - `InkLines` groups pen strokes into written lines, so each margin note sits beside its line. Small marks (dots, the bars of "=") join the nearest line.
  - New stored fields have no decode defaults. No saved state exists yet, so this is safe until the first install.
- **iPad app (v2, 2026-11-20):** builds with no warnings for iPadOS 26 and later (Xcode 27.2, iOS 27.2 simulator).
  - Screens: Today, Library with the Review Skills sheet, Progress, a Plan per subject with Edit Goal and Catch Up, Settings, the practice session, and the quick check.
  - Session: the paper is a fixed 820 by 1100 pt page. After Check, notes appear in the margin beside each line. Unclear readings are picked on the paper, and the verdict waits for them. If the number of ink lines and readings differ, or at accessibility text sizes, the readings are listed in the feedback panel.
  - Checked in the simulator, light and dark, on the 11-inch and 13-inch iPad Pro in portrait: every screen, the confirm-then-verdict flow, and the panel layouts.
  - Differs from the mockups: feedback is a plain side column, not `.inspector`, which overlapped the paper. Where the paper and the column don't fit side by side (11-inch portrait), feedback docks under the paper. The retained series in the chart is a dashed line, not striped bars.
  - Not built: the Handwriting tab and Link GitHub Repo (their core logic does not exist yet), and the menu bar commands. Check, Nudge, Clear, Next and End have keyboard shortcuts.
  - Not checked: landscape (the headless simulator does not rotate), the largest text sizes, VoiceOver, real Pencil input and real Claude calls.
  - Demo mode for checking screens, debug builds only: launch with `-demo` for sample data and a canned model in a separate store. Add `-tab plan-math|plan-language|library|progress|settings`, `-session math|language`, `-demoInk` (four lines of fake ink), `-autoCheck`, `-autoPick` or `-review`.
  - Stage mode, debug builds only: the **Quire Stage** scheme launches with `-stage staging/algebraicskills.pdf`. It uses the real model and its own store, and reads the PDF as math material on the first run, which opens the Review Skills sheet. It needs an API key in Settings. `staging/` is git-ignored: the PDF (TU/e "Algebraic Skills", 83 pages) is for personal use only.
- **Handwriting (core, 2026-11-20):** `Handwriting.swift`, following `docs/research/handwriting-training.md`.
  - Glyph states New, Practising, Steady and Fluent, with the research's promotion rules, plus "needs practice" after 2 misreads in 7 days. The Steady count only grows.
  - Legibility L per glyph: the lower of drill and real-answer scores, weighted toward recent attempts. Each reading scores 1, 0.5 (unsure, or close to a look-alike) or 0.
  - Today's targets: 2 to 4 glyphs by priority (recent misreads, low L, use, review due), the worst look-alike pair, and up to 3 due reviews. Reviews space out at 1, 2, 4, 7, 14 and 30 days.
  - Warm-up stroke rows that lead into today's letters. There is no way to record a stroke, so strokes never count toward letter progress.
  - Writing style and look-alike forms in `Profile`, sent to the grader. Forms default to plain, so the grader is never told about a crossed 7 the learner doesn't write. Both are set in Settings.
  - In a session, picking a different reading (z, not 2) records a misread of that glyph. Misreads change handwriting state only.
  - Not built: the Handwriting tab, the drills, and reading drills on-device with Apple Vision (test early whether its confidence values are too coarse).
- **Design:** the canvas https://claude.ai/artifact/HhoCE7b426jQzeywj8AsJm has three pages. Copies of every screen are in `docs/design/mockups/`.
  - "v2 iPadOS native", 11 screens: the current app design.
  - "Handwriting training", 6 screens: the new feature.
  - "v1 first draft": kept for comparison.
- **Design docs:** `DESIGN.md` (visual system), `PRODUCT.md` (product facts), `docs/design/surface-brief.md` (direction) and `docs/design/audit-v1.md` (v1 scored 9/20).
- **Design review:** an independent reviewer checked v2 twice; the last verdict was "fix". That batch is applied but was not re-reviewed. Known gaps: Plan and Progress are only specified in dark, not drawn. The 13-inch and portrait layouts are written in `DESIGN.md`, not drawn.
- **Name and icon:** the app is called Quire. The icon is `App/Quire.icon` (option 3 on the canvas page "App name and icon"). `ictool` renders it cleanly in all six iOS appearances, and it shows on the simulator home screen. It has not been seen on a real iPad yet.
- **Research:** `docs/research/similar-apps.md` (28 apps) and `docs/research/handwriting-training.md` (43 sources).
- **Git:** first commit 2026-11-20 on `master`, no remote. The repo uses the GitHub no-reply address as author. Ask before committing.

## Owner decisions

The owner approved the v2 and handwriting screens on 2026-11-20, and chose the name Quire and the Q-with-a-tick icon the same day.

## Parked work, in suggested order

1. **Handwriting screens, per the "Handwriting training" mockups (H1 to H6).** The logic is in `TutorCore` (see "Handwriting (core)").
   - A Vision reader in `App/` that turns one written glyph into a `GlyphReading`. Test first whether Vision's confidence is too coarse (reports say it clusters at 0.5 and 1.0), and send a sample of drills to Claude.
   - Screens: Handwriting home with the glyph map, the drill (trace, copy, memory, dictation, pair), set feedback, the look-alike pair screen, the writing style sheet and stroke practice.
   - The warm-up before Today's session, about 30 seconds of strokes and then today's targets. It can be skipped.
2. **GitHub sync in `TutorCore`, with a fake HTTP transport for tests.**
   - A private repo, read with a fine-grained read-only token kept in the keychain.
   - Folders map to subjects. Each file's SHA decides what is new, changed or removed, so only changed files go to Claude.
   - Formats are mixed: PDF, Markdown with linked images (sent together), text, and photos including HEIC (converted to JPEG in the app).
   - Files over 20 MB are skipped with a reason.

## Resume steps

1. `cd Packages/TutorCore && swift test`.
2. `xcodegen generate`, then build: `xcodebuild -project Quire.xcodeproj -scheme Quire -destination 'generic/platform=iOS Simulator' build`.
3. To look at screens, install on a simulator and launch with `-demo` (see the iPad app section).
4. Work through "Parked work".
5. For the real iPad, the owner:
   - sets a signing team and their own bundle ID (now `local.quire.app`);
   - turns on Developer Mode on the iPad;
   - pastes an Anthropic API key in Settings.

   With a free Apple ID, the install lasts 7 days.

## Machine notes

- Xcode 27.2 came from its App Store page; `mas get 497799835` fails with `ISErrorDomain Code=4`.
- Xcode 27.2 has no separate Simulator app, so simulators run headless through `xcrun simctl`, which cannot rotate them.
- `scripts/test-core.sh` predates Xcode. It worked around broken Command Line Tools and is no longer needed.

## Open items after the first build

- Try the grading prompt on real handwriting, for both math working and English sentences.
- Check how long grading takes at low effort. If feedback is too slow, try a faster model for grading only.
- Ideas from the research not built yet:
  - practising a skill also counts as partial review of its prerequisites (Math Academy);
  - a re-test after a long break;
  - links from each skill to its source page;
  - cloze exercises built from the learner's own text.
