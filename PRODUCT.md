# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

iPad only, either orientation, iPadOS 26. Native SwiftUI with PencilKit.

## Users

One adult learner, the owner. They study a foreign language (English for now) and math on an iPad with Apple Pencil, in short daily sessions at a desk or on a couch.

## Product Purpose

The learner adds their own study material. The app turns it into a skill map, a dated plan toward a goal, and exercises they answer by hand. It grades the handwriting right away and adjusts the plan to how they actually do. Success means reaching the goal by its date with less planning work than a textbook and a notebook take.

## Positioning

The material is the learner's own, not a fixed course. Answers are handwritten, as on paper, and graded line by line. The plan re-forms around measured progress.

## Operating Context

- Material arrives as PDFs, photos (often HEIC), camera scans, pasted text, Markdown, and a private GitHub repo that mixes all of these.
- Sessions are about 15 to 20 minutes per subject. Pencil writes; fingers scroll and tap.
- Grading needs the internet (Claude API). Multiple choice and prepared exercises work offline.

## Capabilities and Constraints

- Skill extraction, plan building, exercise writing and handwriting grading run on Claude (`claude-opus-5-5`), called directly from the iPad with the owner's API key.
- The learner model is local: mastery per skill (BKT), spaced review, difficulty targeting 70 to 85% success, and pacing against the goal date.
- Only a first try counts toward mastery. Misreads and retries never do.
- Undecided: speaking and listening practice, sync across devices, more subjects.

## Evidence on Hand

- Research on 28 similar apps: `docs/research/similar-apps.md`.
- No real learner data yet. Mockups use synthetic data and must say so.

## Product Principles

1. Paper first: the writing surface is the product. Everything else gets out of its way.
2. Show what was read before judging it. A misread is the app's error, never the learner's.
3. Point at the first wrong step and stop. Offer more help after a miss; never push the answer first.
4. Never punish: no falling scores, no limits on practice, rest days built in.
5. The learner decides plan changes; the tutor proposes them.

## Accessibility & Inclusion

Dynamic Type, VoiceOver labels on every control, Dark Mode, Reduce Motion, and colour never the only signal. The learner's native language is configurable for explanations.
