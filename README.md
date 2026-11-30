# Quire

An iPad tutor for one learner and two subjects: a foreign language and math. You follow a path of prebuilt courses, or add your own material, and practise by writing answers with Apple Pencil. Claude checks the handwriting, and a local learner model decides what comes next. When there is no API credit, practice switches to multiple choice graded on the iPad.

| Today | Math path | Exam |
|---|---|---|
| ![Today: one session over both subjects, and the goals](docs/screenshots/today.png) | ![Math path: milestones and modules](docs/screenshots/path-math.png) | ![A timed module exam](docs/screenshots/exam.png) |

| Math library | Settings |
|---|---|
| ![Math library: books and video courses by milestone](docs/screenshots/library-math.png) | ![Settings: AI grading or multiple choice, and the grader](docs/screenshots/settings.png) |

Simulator screenshots with the app's demo data. The exam's exercises come from OpenStax Prealgebra 2e (CC BY-NC-SA 4.0).

## How it works

1. **Path.** A Dutch | Math switcher sits apart from the tabs. Each subject has a path of milestones, one course each, made of modules (a book chapter, or one Dutch lesson) and sections (a book section, or one part of a lesson). Each section ends with a short quiz and each module with a timed exam: no hints, marks at hand-in, 80% to pass. Locks are advisory, so any module can be opened, and "Test out" means taking a module's exam early.
2. **Today.** One session covers both subjects for their daily minutes, or just one with One Subject. A new unit opens with a short intuition video, a new skill with its lesson: a clip from a lecture, the rule, a worked example and the common mistake. Then practice.
3. **Practice.** Write on the paper and tap Check. The grader's reading of each line appears in the margin. Unclear characters ("2 or z?") are confirmed before anything is graded, and a misread never counts. The feedback names the first wrong step and keeps the fix behind a tap. Dutch adds dictation from the course audio and words used in your own sentences.
4. **Adapting.** Only a first attempt updates the learner model.
   - Mastery: Bayesian Knowledge Tracing with partial credit. Hints and picked answers count as weaker evidence.
   - Review: mastered skills come back at growing intervals. A miss resets the interval.
   - Difficulty: moves to keep your success rate around 70 to 85%.
   - Pacing: compares skills mastered with time used, and Claude rebuilds the plan when you fall behind or get ahead.
5. **Library.** Each subject's library lists the books, video courses and audio its courses were built from, by milestone. Books open in a PDF reader. Your own PDFs, scans, photos and text go in too, and Claude turns them into skills.

## Courses

Courses are JSON bundles (`<id>.quire.json`) copied into the app's `Documents/Tutor/Courses/`. The scripts in `scripts/curriculum/` build them on a Mac, and the bundles are not in this repo.

- **Math:** Pre-algebra, Algebra, then Precalculus and trigonometry. OpenStax books give the skills, in book order, and the exercises with official answers. Lesson clips come from Professor Leonard's lectures, with Khan Academy and others as supplements. Claude Haiku digested about 3,700 parts of lecture videos and books from a self-study roadmap (`docs/curriculum/`), so the later subjects (calculus to graduate topics) can be built the same way.
- **Dutch:** built from the owner's own copies of the Delftse methode books and audio, which are copyrighted and stay out of the repo.
- **Multiple choice:** every exercise gets four options: rules for spelling slips and number answers, Haiku for the rest, each one checked.

## Layout

| Path | What |
|---|---|
| `App/` | SwiftUI iPad app: paths and exams, practice on a PencilKit canvas, lessons with video, library, progress, settings |
| `Packages/TutorCore/` | Platform-free logic: models, learner model, scheduler, pacing, paths and exams, course import, Claude client, prompts |
| `scripts/curriculum/` | Course builds: digestion with Haiku, OpenStax parsing, lessons, multiple-choice options |
| `docs/STATUS.md` | Where work stands and what is not checked yet |
| `docs/curriculum/` | The roadmap's sources and the digestion plan |
| `project.yml` | XcodeGen spec. `Quire.xcodeproj` is generated from it and not committed. |

## Run it

You need Xcode 26 and an iPad with Apple Pencil (or the iPad simulator).

```sh
brew install xcodegen   # once
xcodegen generate       # after adding or moving files
open Quire.xcodeproj
```

In Xcode, set your team under Signing and change the bundle ID (`local.quire.app`) to one of your own. Run it on the iPad, then open Settings in the app and paste an Anthropic API key. The iPad keychain stores the key. Calls go straight from the iPad to the API, which is fine for one person but not for an App Store release.

To look around without a key, launch a debug build with `-demo` (sample data, canned model). `docs/STATUS.md` lists the other launch flags.

## Tests

```sh
cd Packages/TutorCore && swift test
```

Model calls are faked in tests; nothing hits the API.

## Model calls

The app calls the Claude API over raw HTTP with structured JSON output and streaming. Grading uses the model chosen in Settings: Sonnet by default, or Haiku or Opus. On 62 recorded answers, Sonnet agreed with Opus's verdict 58 times and Haiku 57. Reading material, planning and writing exercises use Opus. Course builds on the Mac call Claude through the `claude` CLI: Opus for lessons and video mapping, Haiku for digestion and multiple-choice options.

## Not done yet

- Proof grading, needed before the proof-heavy subjects become courses.
- AI marking of a whole exam has not been tried on the device.
- No speaking practice. One learner per device, no sync.
