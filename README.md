# Quire

An iPad tutor for one learner and two subjects: a foreign language and math. Add your study material, set a goal and a date, and practise by writing answers with Apple Pencil. Claude reads the material, builds the plan, writes the exercises and checks your handwriting. A local learner model tracks each skill and changes the plan when you fall behind or get ahead.

| Today | Math path | Exam |
|---|---|---|
| ![Today: the session and goals](docs/screenshots/today.png) | ![Math path: milestones and modules](docs/screenshots/path-math.png) | ![A timed module exam](docs/screenshots/exam.png) |

| Math library | Settings |
|---|---|
| ![Math library: books and video courses by milestone](docs/screenshots/library-math.png) | ![Settings: AI grading or multiple choice](docs/screenshots/settings.png) |

Simulator screenshots with the app's demo data. Exercises in the exam come from OpenStax Prealgebra 2e (CC BY-NC-SA 4.0).

## How it works

1. **Library.** Add a PDF, a photo, a camera scan or pasted text, and pick a subject. Claude splits it into small skills with prerequisites and short examples from the source. The skills join one skill map per subject.
2. **Plan.** Write a goal and a target date. Claude groups the skills into dated units and writes a strategy for the exercise writer.
3. **Practice.** The scheduler picks the next skill. Claude writes exercises for it ahead of time, so the next one is ready when you finish. You write on the canvas and tap Check. The feedback shows what the grader read, a verdict, the first wrong step and how to fix it. If the grader misread you, tap "That's not what I wrote" and the grade is dropped. Multiple choice is graded on the device.
4. **Adapting.** Each first attempt updates the skill model. Retries after feedback do not.
   - Mastery: Bayesian Knowledge Tracing with partial credit. Hints count as weaker evidence.
   - Review: skills you have mastered come back at growing intervals. A miss resets the interval.
   - Difficulty: moves up or down to keep your success rate around 70 to 85%.
   - Pacing: compares skills mastered with time used. When you are behind or ahead (and there are at least 15 new attempts and 3 days since the last change), Claude rebuilds the plan from your progress and your most frequent mistakes.

## Layout

| Path | What |
|---|---|
| `App/` | SwiftUI iPad app: PencilKit canvas, import, plan, progress, settings |
| `Packages/TutorCore/` | Platform-free logic: models, learner model, scheduler, pacing, Claude client, prompts |
| `project.yml` | XcodeGen spec. `Quire.xcodeproj` is generated from it and not committed. |
| `docs/research/similar-apps.md` | Notes on 28 similar apps and what to borrow |

## Run it

You need Xcode 26 and an iPad with Apple Pencil (or the iPad simulator).

```sh
brew install xcodegen   # once
xcodegen generate       # after adding or moving files
open Quire.xcodeproj
```

In Xcode, set your team under Signing and change the bundle ID (`local.tutor.app`) to one of your own. Run it on the iPad, then open Settings in the app and paste an Anthropic API key. The iPad keychain stores the key. Calls go straight from the iPad to the API, which is fine for one person but not for an App Store release.

## Tests

```sh
cd Packages/TutorCore && swift test   # with Xcode installed
scripts/test-core.sh                  # Command Line Tools only
```

`scripts/test-core.sh` builds with `swiftc` directly. It exists because SwiftPM in Command Line Tools 26.2 cannot link package manifests. Xcode does not have this problem.

## Model calls

All calls use `claude-opus-5-5` with structured JSON output and streaming. Effort is set per task: high for reading material and planning, medium for writing exercises, low for grading so feedback comes back fast. Requests opt into server-side refusal fallback.

## Not done yet

- The app layer has not been compiled. Xcode is not installed on the build machine, so expect a few fixes on the first build.
- No speaking or listening practice.
- One learner per device. No sync.
