# Design

Quire is a stock iPadOS 26 app. It uses system components, colours, type and symbols, and owns one idea: the paper, where the tutor writes margin notes beside the learner's handwriting. Mockups: https://claude.ai/artifact/HhoCE7b426jQzeywj8AsJm (page "v2 iPadOS native"), sources in `docs/design/mockups/`. Why it looks this way: `docs/design/surface-brief.md`.

## Structure

| Surface | SwiftUI |
|---|---|
| App shell | `TabView` with `.tabViewStyle(.sidebarAdaptable)`. Tabs: Today, Library, Progress. A `TabSection("Plans")` holds English and Math. Settings is the last tab, after Plans (an adaptable sidebar can't pin it to the bottom). |
| Top-level screens | `NavigationStack` with large titles. Content in `List` with `.listStyle(.insetGrouped)`, or a two-column layout of inset groups at regular width. Search is `.searchable`, which iPadOS 26 places in the toolbar. |
| Practice session | `.fullScreenCover`. The paper is a fixed coordinate space, 820 by 1100 pt, with the margin column at x 540 to 806 inside it, so ink and notes never collide. `PKCanvasView` scales the paper to the space it has (scale = available width / 820, clamped to 0.75 to 1.25). At regular width the paper sits centred on a light grey desk, with the inspector closed before Check so the paper comes first. Nudge is the lightbulb in the toolbar. On Check the inspector opens and the paper slides left into the freed space (300 ms, the same ease as the notes). In portrait and compact widths the paper fills the width and feedback overlays it as a sheet. Toolbar: End (xmark), session progress, Nudge, Undo, Clear, inspector toggle, then Check as `.buttonStyle(.glassProminent)`. |
| Feedback | `.inspector(isPresented:)` on the trailing edge. In compact width it becomes a sheet with medium and large detents, and margin notes move under each line. Order: margin notes appear, then the learner confirms any unclear reading, then the verdict. Notes point at the first slip only and never give the fix; the fix sits behind Show Next Step (math) or Show the Fix (language). |
| Self-contained tasks | `.sheet` with iOS 26 circular toolbar buttons: xmark to cancel, checkmark (prominent) to confirm, and one way to commit. Review Skills (confirm adds the skills, then the quick check is offered), Link GitHub Repo, Edit Goal. |
| Buttons | Glass (`.glass`, `.glassProminent`) only in toolbars. Content buttons are `.bordered` (Fix on Page, One Subject) and `.borderedProminent` (Start Session, Next, Update Plan). No custom shadows. |
| Add material | A toolbar `Menu` (plus): Import Files, Scan Documents, Choose Photos, Paste Text, Link GitHub Repo. Also `dropDestination` on the Library list. |
| Choices | Catch-up options are a selectable list with a checkmark, confirmed by an Update Plan button. The subject switch on Progress is a segmented `Picker` in the toolbar. |

## Colour

System semantic colours only. No raw hex in code. Custom colours live in the asset catalog with light, dark and increased-contrast values: `NoteInk` (accessible indigo: #3634A3 light, #A5A3FF dark), `Retained` (#3634A3 light, #A5A3FF dark, so it stays the strongest state on a dark group), `Paper` (white, #121214 dark), `PaperRule` and `Desk` (systemGray5). Charts never separate series by shade alone: retained bars are also striped and every series is labelled.

| Role | Token | Notes |
|---|---|---|
| Ground | `systemGroupedBackground` | Behind inset groups |
| Groups | `secondarySystemGroupedBackground` | |
| Text | `label` | Anything the learner must read: row descriptions, states, instructions, warnings |
| Supporting text | `secondaryLabel` | Metadata only (dates, counts, "In your map"). About 3.5:1 on white, so never for essential text. |
| Separators | `separator` | |
| Tint | `.indigo` | Interactive elements and skill states only. Tinted text (margin notes, bordered buttons) uses `NoteInk` so it passes 4.5:1. |
| English | `.pink` + book symbol | Subject identity: sidebar tile, session row, progress bar. Always with its symbol. |
| Math | `.teal` + function symbol | Fills and icons only. Teal text fails contrast. Always with its symbol. |
| Pace | On track: checkmark.circle in `label`. Behind: clock.fill in orange plus how far, "About 3 weeks behind". | No alarm triangles |
| Correct | `.green` + checkmark.circle.fill | Never colour alone |
| Slip or needs review | `.orange` + exclamationmark.circle.fill or arrow.clockwise.circle.fill | |
| Paper | `systemBackground` with a 5.5% `label` grid (math) or ruled lines every 64 pt (language) | Dark Mode: near-black paper, 8% white lines. PencilKit inverts ink colours on its own. |

## Type

San Francisco through system text styles, so Dynamic Type works everywhere. Large Title for screen titles, Title for the feedback verdict, Title 3 (semibold) for section headers, Body for rows, Subheadline for row detail, Footnote for group footers. The only other faces: handwriting is the learner's own ink, and file paths use SF Mono (`.monospaced()`).

## Skill states

One tint ramp plus a symbol for each state, so colour is never the only signal.

| State | Symbol | Colour |
|---|---|---|
| Not started | circle | secondaryLabel |
| Learning | circle.lefthalf.filled | indigo |
| Learned | checkmark.circle.fill | indigo |
| Retained | checkmark.seal.fill | indigo, darker shade |
| Needs review | arrow.clockwise.circle.fill | orange |

A skill never shows a falling score. A failed review moves it to Needs Review. The skill map uses these same symbols on 44 pt tiles. Progress charts only counts that grow (skills learned, skills retained), never an average score.

## App icon

`App/Quire.icon`, made for Icon Composer. A handwritten Q in graphite whose tail is the tutor's indigo tick, as two glass layers on a white to pale indigo gradient. Dark: a light grey Q and a #A5A3FF tick on near-black. Tinted: a grey Q and a white tick. The options are on the canvas page "App name and icon".

## Symbols

SF Symbols only, hierarchical rendering, matched to the text style beside them. Main ones: sun.max (Today), books.vertical (Library), chart.bar.xaxis (Progress), gearshape (Settings), plus, xmark, checkmark, lightbulb (Hint), arrow.uturn.backward (Undo), trash (Clear), sidebar.trailing (feedback inspector), arrow.clockwise (Sync), doc, doc.viewfinder, photo, doc.on.clipboard, arrow.triangle.branch (repo).

## Pencil and keyboard

- `PKCanvasView` with `drawingPolicy = .pencilOnly`: Pencil writes, fingers scroll, the palm rests freely.
- The system `PKToolPicker`. Pencil Pro squeeze opens it. Double-tap keeps the system eraser switch.
- Scribble works in every text field.
- Menu bar commands: Check (Command-Return), Hint (Command-H), Next (Command-Right Arrow), Clear (Command-Delete), End Session (Escape).

## Motion

System transitions everywhere: pushes, sheets, the full-screen cover and the inspector. One authored moment, the margin notes. After Check, each line's note fades in and slides 8 pt from the left: 300 ms, ease-out (cubic-bezier 0.16, 1, 0.3, 1), 150 ms apart, top to bottom. With Reduce Motion on, all notes appear together with a 200 ms crossfade. Nothing else animates on its own.

## Layout

- Regular width: the sidebar plus two columns of inset groups (main column flexible, side column 300 to 340 pt). Practice gives the paper about 70% of the width and keeps a margin column for notes.
- Compact width (Split View, Slide Over, small Stage Manager windows): one column. Margin notes move under each written line, and feedback opens as a bottom sheet.
- Group corner radius 22 pt, sidebar 26 pt, capsule buttons at least 44 to 50 pt tall. Spacing on an 8 pt rhythm: 22 to 28 pt between sections, 8 pt from a section header to its group.
- Dynamic Type: minimum heights, never fixed ones. `ViewThatFits` drops two columns to one. At accessibility text sizes, margin notes move into the inspector as a list keyed to line numbers, because notes beside ink can't grow.
- Every touch target is at least 44 by 44 pt, including skill-map tiles and inline buttons such as Rescan. The Pencil palette is the system `PKToolPicker`, never a drawn one.
- First-run tips (such as "Pencil writes, fingers scroll") show once, then go away. No permanent captions on the paper.

## Copy

- Buttons use title case and name the action: Start Session, Check, Fix on Page, Show Next Step, Update Plan.
- Feedback: lead with the verdict in two or three words, then one or two sentences naming the first wrong step. The fix sits behind Show Next Step (math) or Show the Fix (language). No "Oops", no exclamation marks.
- Explanations in the learner's native language (Settings). Language content stays in the target language.
