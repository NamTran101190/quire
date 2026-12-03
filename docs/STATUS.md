# Status

Last updated 2026-11-26. The v2 screens are built and checked in the simulator with sample data. They have not run against the real Claude API or with an Apple Pencil. The handwriting logic in `TutorCore` is done; its screens are not. Next: parked work item 1, the handwriting screens.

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
  - "Lessons with video", 4 screens (approved 2026-11-26): Big Picture (an intuition video once at the start of a unit), a lesson that opens with its lecture clip, practice with the clip in picture in picture, and feedback that offers the clip again.
  - "v1 first draft": kept for comparison.
- **Design docs:** `DESIGN.md` (visual system), `PRODUCT.md` (product facts), `docs/design/surface-brief.md` (direction) and `docs/design/audit-v1.md` (v1 scored 9/20).
- **Design review:** an independent reviewer checked v2 twice; the last verdict was "fix". That batch is applied but was not re-reviewed. Known gaps: Plan and Progress are only specified in dark, not drawn. The 13-inch and portrait layouts are written in `DESIGN.md`, not drawn.
- **Name and icon:** the app is called Quire. The icon is `App/Quire.icon` (option 3 on the canvas page "App name and icon"). `ictool` renders it cleanly in all six iOS appearances, and it shows on the simulator home screen. It has not been seen on a real iPad yet.
- **Research:** `docs/research/similar-apps.md` (28 apps) and `docs/research/handwriting-training.md` (43 sources).
- **Preloaded math program (2026-11-26):** a plan and tooling to digest the Math Self-Study Roadmap with Claude Haiku 5.5 on the Mac. Start at `docs/curriculum/digestion-plan.md`.
  - `docs/curriculum/manifest.json` lists 125 sources in 23 subjects, every link checked (26 intuition sources added the same day, for the subjects the roadmap gives none); `books-to-buy.md` lists the paid books.
  - `scripts/curriculum/prep.py` fetches units (captions, OCW PDFs, book pages), runs one `claude -p` Haiku call per unit, and validates the JSON. `docs/curriculum/haiku-runbook.md` has the commands.
  - **Books and OCW done (2026-11-26, 18:50).** Every book and MIT problem-set source is digested, including the free books Axler, Treil, Lebl (both), Hammack and Hatcher, downloaded from the authors' sites. Missing: Judson's *Abstract Algebra*, because its site (abstract.ups.edu) did not respond; put its PDF in `staging/curriculum/11-abstract-algebra/judson-aata/raw/` and run `batch --kinds book`. Munkres pp. 361-380 still wants frames. Wave 1 videos were resumed at 16:30 and run as below. 1,985 Haiku calls so far, $17.24.
  - **Digestion paused (2026-11-26, 14:10), resumed 16:30.** At the pause, 1,221 Haiku calls so far, $8.77. Each source has a lock so parallel jobs never overlap, and every command can be rerun without redoing work (see the runbook, "Batches and running jobs side by side"). To see progress: `scripts/curriculum/prep.py list`; costs per call are in `staging/curriculum/runs.tsv`.
    - Done: all 8 MIT problem-set sources of wave 2, and Spivak, Courant, Hoffman & Kunze and Abbott. Wave 1 captions pass done up to RobBob Algebra 1 (53/59).
    - To resume, run these two from the repo root in separate terminals; each picks up where it stopped:
      - `scripts/curriculum/prep.py batch --kinds yt --wave 1 --no-whisper >> staging/curriculum/logs/wave1.log 2>&1`, then the same without `--no-whisper` to transcribe videos without captions (about 10 minutes each). This also covers the 5 wave 1 intuition sources added later.
      - `scripts/curriculum/prep.py batch --kinds ocw,book >> staging/curriculum/logs/books-ocw.log 2>&1`. It also finishes Axler (11/21), which was added after the first batch passed it.
    - Left at the pause: about 4 hours of wave 1 captions, 10 to 13 hours of WhisperX, and 2 to 2.5 hours of books and OCW.
    - Waves 2 to 4 videos, started 2026-11-27 10:45 (the owner said to run them without asking): two jobs. One runs the captions pass for waves 2, 3 and 4 in turn (log `staging/curriculum/logs/waves2-4.log`) and marks each wave done in `staging/curriculum/logs/marks/`. The other transcribes each wave once its mark exists and wave 1 has finished (log `transcribe2-4.log`), so the GPU is busy while captions continue. Transcription uses `mlx-whisper` on the GPU since 2026-11-27 14:19. If stopped, rerun per wave: `batch --kinds yt --wave N --no-whisper`, then without the flag.
    - The 16 paid books (514 units, with Spivak's answer book) are in `staging/curriculum/*/*/raw/`; see `books-to-buy.md`.
    - Captions take about 11 s a video and WhisperX about 10 minutes, hence the two passes. 20 of Leonard's 46 Intermediate Algebra videos have no captions.
  - Video clips (2026-11-26): `App/Views/VideoClipView.swift` plays a stretch of a YouTube video in YouTube's embedded player inside a web view, from a start to an end second. Debug launch: `-clip fYyARMqiaag 70 360 -autoplay` (Leonard, slope from two points). No simulator plays YouTube video, Safari included: it buffers forever. On a real iPad (iPad Pro 13-inch M4, iPadOS 26.5) it plays. YouTube ignores its own end time once the viewer seeks, so the page pauses at the end itself; tested, it stops on time. The owner checked it on 2026-11-26: playback and picture in picture work, and no ads showed. The lesson screens are mocked up on the canvas page "Lessons with video".
  - Lesson data in `TutorCore` (`Lesson.swift`, 2026-11-26): `Skill.lesson` (clip, rule, why, worked example, common mistake, source page), `PlanUnit.intuition` (the Big Picture video), and `TutorState.seenLessons` and `watchedIntuition`. `needsLesson` and `bigPicture(before:)` decide when to show them; Big Picture shows only before a unit's first skill, once. `VideoClip.split` turns a video's topic starts into clips, ending each at the next later start. The app's player uses this `VideoClip`. The lesson screens are built (`App/Views/LessonViews.swift`): a session opens a new unit with Big Picture, a new skill with its lesson, then practice. "Keep Playing While I Practise" floats the clip over the paper until Check; feedback after a slip offers "Rewatch the Lesson Clip" at no cost; Show Lesson in the toolbar reopens the lesson; the plan's current unit has a Big Picture button. Checked in the simulator (11-inch and 13-inch portrait) with `-demo -lessons -session math`; add `-lessonsAt lesson|practice` to skip earlier stages and `-floatClip` to start with the clip floating. The owner tried it on the iPad on 2026-11-26.
  - **Courses (build step, started 2026-11-27).** The owner is rusty on the basics and chose to start with pre-algebra, then algebra, trigonometry and precalculus in turn.
    - `scripts/curriculum/openstax.py` parses an OpenStax book from its CNXML source (cloned into the book's `raw/src`) into objectives, lesson text, worked examples, try-its and practice exercises with official answers. No model. Math becomes plain text with Unicode. Exercises that need a figure are flagged and left out.
    - `scripts/curriculum/build.py all <course>` makes `staging/curriculum/build/<course>/<course>.quire.json`. The book's learning objectives are the skills, in book order. `map` (Opus, one call per chapter) picks each skill's prerequisites and its Leonard clip, Khan when Leonard has none. `lessons` (Opus, one call per skill) writes rule, why, a book example and the common mistake. `assemble` adds the try-its (difficulty 2) and the practice exercises with answers (2 to 4 by position). Each step caches its output, so reruns only do what is missing. Costs go to `build/<course>/runs.tsv`.
    - Pre-algebra: OpenStax Prealgebra 2e, 11 chapters, 247 skills, about 2,800 exercises. Map cost $7.
    - In the app: `CourseBundle` (`Course.swift`) imports a bundle into the state. It adds the skills with lessons and fills `TutorState.bank`, and dates one plan unit per chapter at 15 minutes per skill. Course units go before units from the learner's own material, which move to after them. An expired goal date moves to the plan's end. `Learner.stockFromBank` queues unused bank exercises near the skill's difficulty before anything is generated. The quick check uses a bank exercise when there is one. At launch the app imports any `*.quire.json` in `Documents/Tutor/Courses/` and then offers the quick check. Copy a bundle there with `xcrun devicectl device copy to --device <id> --domain-type appDataContainer --domain-identifier local.quire.app --source <file> --destination Documents/Tutor/Courses/<file>`.
    - The owner's state before the first import is saved in `staging/backups/`.
    - Algebra (OpenStax Elementary Algebra 2e: 238 skills, 3,187 exercises, $20.88) and Precalculus and trigonometry (OpenStax Precalculus 2e, which holds the trig chapters: 327 skills, 2,284 exercises, $30.43), built 2026-11-29 and 30. None of the owner's paid books cover these levels. Precalculus 2e groups its exercises by type, not objective: `openstax.py` puts them in each section's `pool` (Technology left out), and `build.py assign` files them under objectives with one Haiku call per section. Answers that "may vary" are left out. Both were imported on the iPad 2026-11-30; the math plan now has 33 units. Backup before: `staging/backups/ipad-state-2026-11-30.json`.
    - Not done yet: hints for book exercises (the Hint button stays off), checking lecture answers with a second solve, checkpoint tests.
    - **Calculus and statistics, and exercises from beyond OpenStax (2026-12-03, math bundle version 3).**
      - Calculus: OpenStax Calculus Volumes 1 to 3 as one book, 16 chapters and 350 skills. Chapters an earlier volume already has are left out, and so is Volume 1's "Functions and Graphs" (Precalculus covers it). `openstax.py` takes several slugs, `--skip` and `--per-module`, reads Calculus's checkpoints and flat exercise lists, and the Statistics practice and homework sections. The Library lists the three volumes as separate PDFs (`volumes` in `build.py`).
      - Statistics: OpenStax Introductory Statistics 2e, one skill per book section (it has no smaller headings), 58 skills. Class labs are left out.
      - New step `build.py extras` (Haiku, 20 exercises a call) files digest exercises under the course's skills and rewrites their LaTeX as plain text. A rewrite that changes any number is dropped. Sources: the course's problem sets and books with official answers (MIT 18.01SC, 18.02SC, 6.041SC, Spivak, Courant) and its lecturers' worked examples with high confidence (difficulty 2). Lecture answers that stop at the setup, and caption slips, are filtered when the bundle is packed. RobBob Algebra 2 and Delaware College Algebra joined the algebra and precalculus sources.
      - Bundles mark OpenStax exercises `fallback`. The app serves a skill's other exercises first, in practice and in exams (`Exercise.isFallback`).
      - Exercises (from digests in brackets): pre-algebra 3,526 (702), algebra 4,077 (890), precalculus 3,018 (734), calculus 3,935 (1,035), statistics 767 (269). Cost: calculus $40.67, statistics $11.00, the foundations' extras $1.84.
      - Copied to the iPad 2026-12-03 with the new app build. Backup before: `staging/backups/ipad-state-2026-12-03-before-calculus.json`.
      - **Phase 2, the same day:** linear algebra, ODE and discrete math, built from lectures, not a book. `build.py outline` (Opus, one call) turns the spine series (MIT 18.06; Leonard; TrevTutor 1 and 2) into chapters, sections and skills; map, lessons, extras and mc then run as for a book. The Library has Treil (linear algebra) and Lebl (ODE); discrete math has videos only.
        - The free texts have almost no answer keys, so `build.py generate` fills skills with fewer than 6 exercises: Sonnet writes 8, a blind Sonnet solve answers, Haiku judges agreement, and only agreeing ones are kept, marked fallback.
        - Linear algebra 127 skills, 1,173 exercises (236 from sources, 937 generated), $20.32. ODE 130 skills, 1,138 (297, 841), $23.55. Discrete math 129 skills, 1,227 (423, 804), $25.41. Two ODE skills first got no generated exercises because a reply held two JSON blocks; `claude()` now reads the first one, and ODE version 4 (1,153 exercises) carries them.
        - Copied to the iPad 2026-12-03 11:45; the math path now runs to discrete math.
      - Not done: about 2,000 digest exercises without an official answer (Spivak, Courant, MIT sets without solutions) could join after two blind solves agree. Phase 3 and later subjects still to build.
  - **Paths, exams, multiple choice and subject libraries (2026-11-30).** Mockups: canvas page "Paths and exams" (P1 to P7). The owner chose advisory locks, one Dutch module per lesson, and timed exams.
    - The sidebar has Dutch and Math sections, each with Path and Library; the old plan screen opens from Path's Schedule button.
    - `TutorCore/Path.swift`. A course import saves a `CourseOutline`: modules (a chapter; a Dutch lesson) made of sections (a book section; a lesson's parts), plus Library sources. `LearningPath.all` lists the paths (Math: prealgebra to statistics, then linear-algebra, ode, discrete-math; Dutch: nva, twr); each course is a milestone.
    - `Exams` builds quizzes (a section: math 8 questions in 16 min, Dutch 5 in 5 min) and exams (a module: math 20 plus 4 earlier in 40 min, Dutch 15 plus 2 in 20 min) from bank exercises, unused first. Pass mark 80%. Every answer is a first try and counts; passing marks the scope's skills ready. A failed exam reopens the next day. The exam screen hands itself in at 0.
    - Multiple choice: Settings > Answering picks "Write It, AI Checks" or "Multiple Choice, No AI", plus "Switch to Multiple Choice When AI Fails". Exercises carry `choiceOptions` (right option first; `choiceVersion` shuffles them stably). A skill passed only by picking goes into `choiceOnlySkills` until written once. The options come from `scripts/curriculum/mc.py`: rules for dictation slips and plain-number math answers, Haiku in batches of 20 for the rest, validated and cached in `build/<course>/mc/`.
    - Bundles gained `units[].sections`, `sources` and `exercises[].mc` (math version 2, Dutch version 5). Course PDFs are staged in `build/<course>/files/` for copying to `Documents/Tutor/Courses/<course>/`. The OpenStax PDFs come from openstax.org.
    - Debug flags: `-tab path-math|path-language|library-math|library-language`, and `-exam quiz|module` with `-demo -courses` opens the Up Next quiz or the module exam.
    - On the iPad since 2026-11-30 23:30: bundles math v2 and Dutch v5 with all PDFs. Multiple-choice options cost $3.17 (661 Haiku calls); 15,929 of 17,632 bank exercises have them (Precalculus 74%, the rest 90 to 93%). Backup before: `staging/backups/ipad-state-2026-11-30-before-paths.json`.
    - Known: about 65 bank exercises share an id with another; exams skip repeats.
    - Not checked yet: AI marking of a real exam, multiple-choice mode on the device, the Library on the iPad.
  - **Dutch without videos, more exercises (2026-12-01, bundle version 6).** The owner found the Dutch videos poor: the Big Picture clips, the Nederland part (video, note, quiz, all written from the videos) and the Library's video list are gone. New step `delft_build.py extra` (Opus, blind second solve, $11.98 for both books): each lesson's closed textbook questions ("Vragen" answered by the text) and up to 6 more closed questions on the text join the Text part; 8 more grammar exercises join Grammar. Open questions about the learner stay out. Lessons now have four parts. `CourseBundle.apply` drops a course's skills a newer version no longer has, with their bank and queue items. On the iPad 2026-12-01; backup before: `staging/backups/ipad-state-2026-12-01-before-dutch-v6.json`.
  - **Curriculum export (2026-12-01).** `staging/exports/math-curriculum-digests.zip` (7 MB): all 3,680 digested units from 118 sources, with `sources.json`, the digest prompt and a README. Local only: the paid books' digests quote their exercises.
  - **Grader model (2026-11-30).** Settings has a Grader picker (Sonnet, the default; Haiku; Opus), kept in UserDefaults; grading and confirm use it, everything else stays on Opus. `ClaudeClient` leaves out `fallbacks` for Haiku, which rejects it. Test on the 62 recorded handwritten answers, regraded from their transcriptions: Sonnet agreed with Opus's verdict on 58 with no clear mistakes; Haiku on 57 with 2 (it missed what the task asked). Reading handwriting itself is not tested yet. Next ideas: a grading rubric for each skill written at build time, so Haiku can grade; checking exact answers (dictation, single words, numbers) on the device with Apple's handwriting recognition.
  - **Dutch courses (2026-11-27).** Built from the owner's Delftse methode books in OneDrive (`Dutch Journey/raw/digested/Delfse Methode`): *Nederlands voor anderstaligen* (`nva`, 0 to A2) then *Tweede ronde* (`twr`, A2 to B1), 42 lessons each. The owner chose both books, with the quick check skipping what they know, and asked for dictation.
    - Copies live in `staging/curriculum/dutch/<book>/`: `book.pdf`, `words-en.pdf`, `audio/` (MP3s), `m4a/` (48 kbps mono, what the iPad gets), `whisper/` (mlx_whisper transcripts with word times).
    - `scripts/curriculum/delft.py <book> <dir> <opentaal list>` parses a book into `parsed.json`: text, the book's gap version, questions, grammar box, "Vul in", and the English word list. The NVA PDF drops its f-ligature glyphs; the parser restores them from the OpenTaal list (`dutch/ref/opentaal.txt`), ranked by frequency in Tweede ronde. The build then takes the audio's word where the two disagree only in ligature letters.
    - `scripts/curriculum/delft_build.py audio|grammar|assemble` makes `build/<book>/<book>.quire.json`. Each lesson has 4 skills: words (English to Dutch, with the sentence from the text), text (gap fill: answers from aligning the gap version with the text), grammar (Opus lesson and 8 exercises, plus the book's "Vul in" and Tweede ronde's retold gap texts), dictation (one exercise per sentence, clip times from the transcript). Model answers count only where a second, blind Opus solve agrees. Grammar cost $6.06 (nva) and $6.82 (twr).
    - In the app: `AudioClip` on `Exercise` and `Lesson`. A dictation exercise plays its clip over the paper (Listen Again, Slower), and the grader compares word by word: correct when all words are right, partial at 80%. A lesson with audio shows a player. A course's `language` sets `profile.targetLanguage`. Audio files go to `Documents/Tutor/Courses/<book>/lesNN.m4a`; copy them before the bundle. In zsh, write the devicectl arguments out: a variable holding several arguments is passed as one.
    - Demo check: `-demo -courses -session language` imports the bundles in the simulator demo store (`tmp/QuireDemo/Courses/`).
    - NVA was imported on the iPad 2026-11-27: 168 skills, 4,513 exercises, plan to 2 April 2027 at 20 minutes a day. Backup before it: `staging/backups/ipad-state-2026-11-27-before-dutch.json`.
    - Not checked yet: the dictation and lesson-audio screens on a device.
    - Visuals and videos (added 2026-11-27, bundle version 2). The owner asked for the books' pictures, knowledge about the Netherlands leaning on videos, and a quiz (not KNM).
      - `scripts/curriculum/delft_visuals.py <book dir>` renders each lesson page (`pages/`, 110 dpi) and cuts out the figures (`fig/`). Each page's artwork is one image under the text: its large non-white areas are the figures, cropped from the rendered page so chart labels come along; areas with more than 25 words (word lists, grammar boxes) are skipped. Nine Tweede ronde pages have their text baked into the artwork (maps): the whole page is the figure, and their questions and two "Vul in" boxes are not in the exercises. 123 figures (nva) and 44 (twr).
      - `scripts/curriculum/delft_videos.py queries|search|pick` finds Dutch YouTube videos per lesson: Opus writes the searches, yt-dlp keeps public, embeddable videos of 1 to 15 minutes with Dutch captions, and Opus reads the transcripts to pick a Big Picture clip (shown before the unit) and a main video. From the videos it writes a background note at the lesson's level and 6 multiple-choice questions; a blind second solve keeps the questions both agree on. About $0.21 a lesson. yt-dlp calls are paced, one at a time.
      - Each lesson gains a fifth skill, "Nederland" (video, note, quiz). Lessons show their figures and a Show Book Pages button. Multiple choice is graded on the device.
      - Version 2 was pushed to the iPad on 2026-11-27, with all pictures and pages. Backup before it: `staging/backups/ipad-state-2026-11-27-before-v2.json`.
    - Words in context (bundle version 3, 2026-11-27). Each word exercise asks for the learner's own Dutch sentence with the word for an English meaning: recall plus use. The grader accepts any correct sentence that uses the word in a fitting form, with that meaning and the right article (`Tutor.sentenceRule`, on when `Exercise.sentenceWord` is set); a one-word answer fails. The text's sentence, with the word blanked, is in the hint. Where several words in a lesson share a meaning (je, jij, u), the prompt gives the word's first letter and length.
      - Version 4 (same day): NVA lesson texts read as whole turns and paragraphs. The parser treated NVA's hanging indent (a turn starts at the margin, its wrapped lines are indented) as a new paragraph on every line; `paragraphs(hanging=True)` fixes that, per block, so prose without indents joins too. Question lists count up from the first number and need a finished question before an item number, so "om 8 uur" no longer starts an item. The lesson screen shows each line as its own block with spacing, 680 pt wide at most.
      - Tried first and dropped the same day: a hidden memory palace (sound-alike scenes in a made-up house, de words burning, het words frozen, served as scene, riddle, plain). The owner found it didn't work well and asked for sentences instead.
      - Demo check: `-demo -courses -session language -lessonsAt paper` opens straight on an exercise.
- **Git:** first commit 2026-11-20 on `master`; remote `origin` is github.com/NamTran101190/quire. The repo uses the GitHub no-reply address as author. Ask before committing.

## Owner decisions

The owner approved the v2 and handwriting screens on 2026-11-20, and chose the name Quire and the Q-with-a-tick icon the same day. On 2026-11-26 the owner approved the four "Lessons with video" screens, and agreed to add intuition sources for subjects the roadmap gives none.

Later on 2026-11-20 the owner decided:
- **Sources, 2026-12-03:** OpenStax is the fallback, not the default. Exercises and material come first from the digested sources (MIT OCW problem sets, the books, lectures). The calculus and statistics builds started that day still take their skills from OpenStax and add the digests' answered exercises on top; they predate this rule.
- **Grounding:** use the source book's own exercises and answers first, per skill. Generate new exercises only when those run out, and keep a generated one only if a second independent solve gets the same answer.
- **Lessons:** each skill gets a lesson (the rule, why, a worked example, the common mistake) written from its source pages in the book's notation, saved, shown before the first exercise and on demand. Skill extraction must record page numbers per skill for this.
- **Providers:** support Google Gemini, OpenAI and DeepSeek alongside Claude, through the existing `LLMClient` interface. This changes the "Claude only" rule in `CLAUDE.md` once built.
- The owner will supply more documents to digest before this work starts.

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
