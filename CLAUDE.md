# Quire

A native SwiftUI iPad tutor for one learner: a foreign language and math, with answers written using Apple Pencil. See `README.md` for how it works.

**Read `docs/STATUS.md` first.** It says where work stopped and the next steps.

## Layout

- Code keeps the working name Tutor (`TutorCore`, the `Tutor` type, this folder); the app is called Quire.
- `Packages/TutorCore/`: platform-free logic and the Claude client. Keep UIKit, PencilKit and SwiftUI out of it so it builds and tests on macOS.
- `App/`: the iPad UI. It compiles in Swift 5 mode (`project.yml`).
- `project.yml`: the XcodeGen spec. `Quire.xcodeproj` is generated and not committed. Run `xcodegen generate` after adding or moving files.

## Commands

- Tests: `cd Packages/TutorCore && swift test`.
- Build: `xcodebuild -project Quire.xcodeproj -scheme Quire -destination 'generic/platform=iOS Simulator' build`
- Look at screens: launch a debug build with `-demo` (sample data, canned model, separate store). Other flags are listed in `docs/STATUS.md`.

## Design skills

UI work follows the approved mockups (see `docs/STATUS.md`). Skills for it:
- `impeccable` and `ui-ux-pro-max` (stack `swiftui`): design, critique and polish of the native screens.
- `motion-design`: transitions and feedback animation.
- `design-taste-frontend` and `frontend-design`: web only. Use them for HTML mockups, not SwiftUI.

`ui-ux-pro-max` and `design-taste-frontend` are project skills pinned in `skills-lock.json` and not committed. Restore them with `npx skills experimental_install`. The other three are installed for the user.

## Rules

- Claude calls use raw HTTP in `ClaudeClient.swift` (there is no official Swift SDK), with model `claude-opus-5-5`, structured JSON output, streaming, and `fallbacks: "default"`. Set effort per task in `Tutor.swift`. Do not add a `thinking` field.
- Only a learner's first try counts toward mastery. Retries after feedback, and grades the learner marks as misread, must never update `SkillState`.
- Course material comes from the digested sources in `staging/curriculum/` first: MIT OCW problem sets with solutions, the bought and free books, and lecture worked examples (see `docs/curriculum/manifest.json`). OpenStax is the fallback, used only where no other source covers a skill or has answered exercises. Check the digests before reaching for an OpenStax book.
- New logic in `TutorCore` gets tests in `Tests/TutorCoreTests`. Use `FakeLLM` for model calls; tests must not hit the API.
