# Audit: first-draft mockups (v1)

2026-11-20. Scope: the nine v1 artboards on the design canvas (https://claude.ai/artifact/HhoCE7b426jQzeywj8AsJm), read as a spec for a native iPad app. Scored against impeccable's native audit and Apple's Human Interface Guidelines for iPadOS 26. No build exists yet, so performance is judged from the planned implementation only.

## Health score

| # | Dimension | Score | Key finding |
|---|---|---|---|
| 1 | Accessibility | 2 | Fixed pixel type everywhere. No Dynamic Type plan. Secondary text set in custom greys |
| 2 | Performance | 3 | Plan is sound (lazy lists, background exercise writing). Canvas image size is capped |
| 3 | Appearance and theming | 1 | Raw hex on every screen. No Dark Mode at all |
| 4 | Platform conformance | 1 | Reads as a web app: custom sidebar, custom segmented control, web buttons, web icon set, Inter instead of SF |
| 5 | Adaptivity | 2 | One 1180 pt wide layout only. No portrait, Split View or Stage Manager window sizes |
| | **Total** | **9/20** | **Poor: major overhaul** |

## Platform conformance verdict

Fail. A fluent iPad user would read v1 as a website in an app frame. The structure is right (sidebar sections, a focused practice mode, side-by-side feedback), but almost every control is redrawn by hand.

- The sidebar is a hand-drawn panel, not the iPadOS 26 floating sidebar, and it can't collapse to a tab bar.
- The subject switch on Plan and Progress is a custom pill, not a segmented control in the toolbar.
- Buttons are bordered web rectangles. Primary actions should be glass prominent buttons in the toolbar.
- Icons are a home-made stroke set. iPad users expect SF Symbols.
- Inter replaces San Francisco, so the type ignores the system text styles and Dynamic Type.
- The feedback panel is a fixed 400 pt column. iPadOS has the inspector for this. It resizes and becomes a sheet in narrow windows.
- Practice is a screen inside the sidebar app. A full-screen cover suits a focused session and gives the canvas the whole display.
- Import review, plan options and repo linking are full pages. They are self-contained tasks and belong in sheets.

## Findings

### P0

None. Nothing blocks a task.

### P1

- **No Dark Mode.** All screens. Theming. Studying in the evening on a bright white screen is tiring, and raw hex values can't adapt. Use semantic system colours (label, secondaryLabel, systemBackground, systemGroupedBackground, separator) and one tint. Command: colorize, then polish.
- **No Dynamic Type.** All screens. Accessibility. Fixed pixel sizes clip or overlap at large text sizes. Use the system text styles (Large Title to Caption). Command: typeset.
- **Custom navigation chrome.** Sidebar, subject pill, page headers. Conformance (HIG: sidebars, tab bars, toolbars). Use `TabView` with `.sidebarAdaptable`, large titles, and a segmented control in the toolbar. Command: adapt.
- **Web-shaped buttons and icons.** All screens. Conformance. Use system button styles (`.glass`, `.glassProminent`, `.bordered`) and SF Symbols. Command: polish.
- **Feedback is a fixed column.** Screens 3 and 4. Adaptivity. Use `.inspector`, which resizes and collapses to a sheet in compact width. Command: adapt.

### P2

- **Tasks shown as pages instead of sheets.** Screens 5, 6, 9. Conformance (HIG: modality). Review skills, catch-up options and linking a repo are self-contained. Use form sheets with Cancel and Done.
- **Colour-only state on the skill map.** Screen 7. Accessibility. Squares differ only by colour. Add a symbol per state or VoiceOver labels and a list alternative.
- **No portrait or window-size layouts.** All screens. Adaptivity. Stage Manager and Split View windows can be any width. Define compact and regular layouts.
- **Pencil features unused.** Screen 2. Conformance. Use the system tool picker (Pencil Pro squeeze opens it), keep double-tap as the eraser switch, and allow Scribble in text fields.
- **No keyboard shortcuts or menu commands.** Practice. Adaptivity. iPadOS 26 has a menu bar. Add Check (Command-Return), Hint, Next and Clear.

### P3

- **Hand-rolled progress bars.** Screens 1, 6. Use `Gauge` and `ProgressView` so they adapt and announce their values.
- **Eyebrow labels above headings** ("English goal", "Yours"). Remove them. The heading carries the meaning.

## Patterns

- Every colour is a raw hex value. One mapping to system semantic colours fixes theming, Dark Mode and contrast together.
- Every control is redrawn. The redesign should start from stock SwiftUI components and add only one signature element.

## What works, keep it

- The information architecture: four sections, with practice as a separate focused mode.
- The practice flow: transcription shown before the verdict, the first slip marked, help offered after a miss, a misread button.
- The plan shows learned and retained states, and "needs review" instead of a falling score.
- Catch-up choices the learner picks from.
- An import report that names pages it could not read.

## Recommended order

1. **[P1] adapt:** move navigation to `TabView` (`.sidebarAdaptable`), practice to a full-screen cover, feedback to an inspector, tasks to sheets.
2. **[P1] colorize and typeset:** semantic colours, one tint, system text styles, Dark Mode.
3. **[P2] harden:** states that don't rely on colour, Pencil and keyboard support, and compact layouts.
4. **[P3] polish:** gauges, eyebrow removal, final check in the Simulator in light, dark and the largest text size.

The v2 mockups apply all of these.
