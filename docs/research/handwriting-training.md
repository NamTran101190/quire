# Handwriting training for the iPad tutor

Goal: fast, legible, consistent handwriting that a recogniser reads correctly. Scope: English lowercase and uppercase, digits, and math notation, written with Apple Pencil.

**Calligraphy or legibility training?** Train legibility. Calligraphy is artistic lettering: slow, tool-specific, judged by beauty. The learner needs everyday writing that a model reads at speed. I found no study showing that calligraphy practice improves everyday legibility (searched, none found). Three calligraphy ideas do help and are kept: a constant slant, a constant x-height, and teaching letters in families that share strokes.

Evidence labels used below: **[strong]** meta-analysis or several experiments; **[moderate]** one or two good studies; **[weak]** expert practice, small or child-only samples; **(unverified)** I could not check the claim in the primary source. Most handwriting research is on children. Adult evidence is thin, so treat child findings as a starting point.

---

## 1. Ten principles the program must follow

1. **Practise writing letters, not underlying motor skills.** Motor-only training (tracing mazes, finger exercises) did not improve handwriting: effect size 0.10 for legibility and -0.07 for fluency [1] [strong]. Reviews agree that a handwriting intervention must contain handwriting practice [7]. Keep warm-up strokes under a minute.

2. **Fade the scaffold: model, then copy, then write from memory.** In a randomised trial of 144 first graders, numbered arrows (showing order and direction of strokes) combined with writing the letter from memory beat all other methods, including plain copying [2] [moderate]. Graham's later program uses the same sequence [4]. Tracing is a first step only: copying gives more varied output and better symbol learning than tracing in young children [22] [23] [moderate].

3. **Introduce in short blocks, then interleave.** Random (interleaved) practice beat blocked practice for retention in the classic lab study [8], and random practice of letters improved retention and transfer of handwriting in children [9] [moderate]. The general contextual interference effect is real but its size is disputed: one meta-analysis calls it a myth in sport [10], another finds a medium benefit for retention (SMD 0.63) that is larger in adults and older adults and in lab tasks [11]. Use blocked practice for the first few attempts at a new form, then mix glyphs.

4. **Give feedback after the attempt, not during it, and give it less over time.** Continuous concurrent feedback helps during practice and harms retention [12] [strong]. Feedback on 50% of trials beat 100% for retention [13], and feedback only when error exceeds a tolerance band ("bandwidth") also helps [15] [strong]. The guidance hypothesis explains this: frequent feedback creates dependence on it [14].

5. **Point feedback at the result on the page, not at the hand.** An external focus ("make the top of the 4 open") beat an internal focus ("move your fingers") for learning, Hedges' g about 0.58 [16]. A 2024 re-analysis says reporting bias explains much of this effect [17]. The cost is zero, so use it anyway.

6. **Let the learner steer, and frame progress positively.** The OPTIMAL theory claims that autonomy and positive expectations improve learning [20]. A bias-corrected meta-analysis puts the self-control benefit near zero (g = 0.107) [18]. Offer choices because they cost nothing and adults like them; do not expect a large effect.

7. **Short sessions, spaced over weeks.** Spaced practice beats massed practice (mean effect 0.46 across 63 studies) [21] [strong]. The benefit depends on the task and may be small for short, discrete movements such as a single glyph [21]. Handwriting programs that worked ran many short lessons: Graham's program uses 27 lessons of 15 minutes [4]. Reviews say interventions need "sufficient" practice; a figure of at least 20 lessons, twice a week, is reported second-hand [7] (unverified).

8. **Target the few glyphs that cause most errors.** In children, 4 to 8 letters caused just over half of all illegibilities, and q, z, u, a and j alone caused 54% of illegible letters [5] [4] [moderate]. Individualised instruction had an effect size of 0.69 on legibility [1]. A personalised tablet app helped only learners who started at a middle level [26]. The app's misread log is the right driver.

9. **Make confusable glyphs different on purpose, and practise them side by side.** Recognisers confuse letters whose upper and lower case share a shape (c, k, o, p, s, u, v, w, x, z and others) so often that a standard dataset merges them into one class [39]. Math recognisers confuse fraction line, minus and overline [40]. Adopt one distinguishing feature per pair (crossed z, crossed 7, open 4) and drill the pair together.

10. **Legibility first, then speed, and check one did not cost the other.** In adults with Parkinson's disease, training for larger writing improved size but worsened fluency [29]. A mixed style (some letters joined, some not) was fastest in older students, and mostly-joined mixed writing was rated most legible [6] [moderate]. Do not force full cursive; train speed only once a glyph is stable.

### What the named methods contribute

| Method | Useful idea | Evidence |
|---|---|---|
| Graham and Harris (supplemental handwriting program) | Letters in units by shared formation, frequency and ease; confusable letters (u/n, b/d) in different units; arrows then memory; circle your best letter; timed copying | RCTs in first grade [3] [4] |
| Berninger | Numbered arrows plus writing from memory with growing delay | RCT [2] |
| Handwriting Without Tears | Letter groups by start stroke: "Magic c" (c a d g, sometimes o q), "Diver" (p r n m h b); b and d taught in different groups | Program material [36]; little independent evidence |
| Size Matters | Size and placement relative to guide lines as the main target | One classroom trial, 40 sessions, benefits reported [35]; developer-linked |
| Getty-Dubay italic | Families of similar shape and width; one slant; letters join without changing form | Program material [37]; no outcome study found |
| Palmer method | Ovals and push-pull drills with whole-arm movement before letters | Historical [38]; no outcome evidence; motor-only drills did not transfer [1] |

---

## 2. The progressive drill program

### Drill types

| Drill | What the learner does | Scaffold |
|---|---|---|
| **Trace** | Writes over an animated model with numbered arrows | Highest; use 1 or 2 times per new form only |
| **Copy** | Model visible beside the writing box | High |
| **Memory** | Sees the model, it disappears, writes after a delay (0, 2, then 5 seconds, with a distractor later) | Medium; the core drill [2] |
| **Dictation** | Hears or reads the name ("lowercase q", "seven", "times sign") and writes it | Low |
| **Pair** | Writes both members of a confusable pair to dictation in random order ("z, 2, 2, z") | Low; targets distinctiveness |
| **Timed fluency** | Copies a short sentence or expression for 60 to 90 seconds as fast as possible while staying legible [4] | None |
| **In context** | The glyph inside real words, numbers and expressions | None |

### Glyph states

Every glyph (a, A, 7, ×, and so on) has a state: **New, Practising, Steady, Fluent**. Each level moves glyphs through these states. The legibility score L (0 to 1) is defined in section 4.

Default mastery rules (starting values, tune with data):

- **New to Practising:** 3 correct traces or copies.
- **Practising to Steady:** L ≥ 0.9 over the last 10 memory or dictation attempts, in mixed (interleaved) sets, on 2 different days.
- **Steady to Fluent:** L stays ≥ 0.9 in timed fluency and in real answers, with no learner misread flag for 14 days.
- **Back to Practising:** 2 misreads of that glyph in real answers within 7 days. The display says "needs practice", never a lower score.

### Feedback rules for all levels

- Show feedback after the attempt or after a set, not while the pen is moving. The only exception is the Trace drill, where the animated path is the model.
- New glyph: feedback after every attempt. Practising: after every 3 to 5 attempts, as a summary. Steady: only when an attempt falls outside the band (misread, or size or slant outside tolerance). Fluent: end-of-session summary only.
- Feedback names one feature on the page, with a picture: "close the top of the a", "the d stem should reach the top line". Never "good job 73%".
- Show the recogniser's reading ("Read as: z") as knowledge of results. Show stroke overlays (direction, order, size against guide lines) as knowledge of performance, only when the reading is wrong or the learner taps "Why?".
- Let the learner ask for feedback ("Show me how I did") on extra attempts, and pick the order of drills within a session [19] [20].
- Ask the learner to circle their best attempt in a set. This is self-evaluation, used in Graham's program [4].

### Level 0: Baseline and house style (once, about 5 minutes)

- **Goal:** Find which glyphs fail, and fix the learner's personal forms for confusable glyphs.
- **Drills:** Dictation of all lowercase, uppercase, digits and math symbols in random order. 90-second sentence copy for speed [4]. A short expression set ("2x - 5 = 17", "3/4 × 12").
- **House style:** The learner picks one form for each confusable glyph from the table in Level 6 (for example crossed or plain 7). Suggest the most distinctive form; respect the learner's choice where both forms are distinct.
- **Guide lines:** Set x-height, cap height and baseline once. Suggested x-height: about 0.6 of cap height (a design choice; constancy matters more than the exact value). Choose one slant, upright to 10° right. Italic methods use about 5° to 10° (unverified).
- **Measured:** L per glyph, misreads, letters per minute, size and slant spread.
- **Output:** A priority list for Levels 2 to 8. Glyphs already at L ≥ 0.9 start as Steady and only get review.

### Level 1: Warm-up strokes (every session, 20 to 40 seconds)

- **Goal:** Settle size and slant on the glass before writing. Not a level to master.
- **Drills:** A row each of: downstrokes at the chosen slant, c-curves (counterclockwise), arches (as in n), ovals, zigzags (as in v w). Then 3 to 5 of today's target glyphs.
- **Measured:** Slant spread and height spread of the strokes.
- **Feedback:** One line at the end ("slant steady", "ovals running large").
- **Evidence:** Weak. Warm-up drills come from Palmer and italic traditions [38]. Motor-only drills do not improve handwriting on their own [1], so keep this short and move straight to letters.

### Level 2: Lowercase families

- **Goal:** Each lowercase letter is legible, consistent in size and slant, and distinct from its confusable partners.
- **Families** (grouped by shared first stroke, with confusable letters split across families, following [4] and [36]):

| Order | Family | Shared stroke | Kept apart from |
|---|---|---|---|
| 1 | l i t f j | Straight down | 1, I, + |
| 2 | c o a e s | c-curve (counterclockwise) | d, g, q (taught later, contrasted with a) |
| 3 | n m h r | Down, then arch | u (family 5) |
| 4 | d g q | c-curve plus stem | a (family 2), b p (family 6) |
| 5 | u y | Down, round, up (under-curve) | n, v |
| 6 | b p k | Stem first, then bowl or arm | d, q |
| 7 | v w x z | Diagonals | u, 2, × |

  The default order follows ease and frequency, as in [4]. Move a family forward if it holds a glyph from the misread log.
- **Drills per new family:** Trace 1 to 2, Copy 3, Memory 5 (with growing delay), then mixed review with letters from earlier families. Once a confusable partner is Practising, add Pair drills.
- **Measured:** L per glyph; stroke direction and count against the model; height against x-height; slant; closure (a, d, g, o, q closed at the top).
- **Mastery:** Each glyph reaches Steady.
- **Note on stroke order:** The recogniser sees only the image. Stroke order matters only because a consistent order gives consistent shapes. Do not force a model order on an adult whose form is already legible and consistent.

### Level 3: Uppercase

- **Goal:** Capitals are clearly taller than lowercase, and distinct from digits.
- **Families:** Straight (E F H I L T), diagonal (A K M N V W X Y Z), curve (C G O Q S), stem and bowl (B D P R), hooks (J U).
- **Key risk:** 15 letters (C I J K L M O P S U V W X Y Z) look the same in both cases apart from size [39]. Drill these as case pairs: "c C c c C" to dictation. The cap must reach the cap line, and the lowercase must stay at x-height.
- **Distinct forms:** Capital I with top and bottom bars; capital Z crossed like z; capital S with clear curves (not a 5); capital O round and wide (not a 0).
- **Measured:** Height ratio cap/x-height and its spread; case reading by the recogniser in a word ("Sam", "sam").
- **Mastery:** Each capital Steady, and each case pair read correctly in 9 of 10 mixed attempts.

### Level 4: Digits

- **Goal:** Digits are fast, distinct from letters, and consistent in height (digit height = cap height).
- **Families:** 0 6 9 (round), 1 4 7 (straight), 2 3 5 8 (curves with corners).
- **Distinct forms:** See Level 6. Most important: 1 vs 7, 2 vs z, 4 vs 9, 5 vs s, 0 vs o, 6 vs b, 9 vs g and q.
- **Drills:** Single digits, then multi-digit numbers, decimals and negative numbers to dictation ("minus 3.07").
- **Measured:** L per digit in isolation and inside numbers; height against cap line; decimal point position and size.
- **Mastery:** Each digit Steady; multi-digit numbers read exactly in 19 of 20 attempts.

### Level 5: Math symbols

- **Goal:** Operators and layout that a recogniser parses without guessing.
- **Symbols and forms** (conventions, not from a study):
  - **+**: equal arms, centred at half x-height, smaller than t, no curl at the foot.
  - **− (minus)**: short, centred at half x-height, with a space each side. About the width of a digit.
  - **×**: two straight diagonals, small, centred at half x-height. Or use the dot (·) if the course allows it.
  - **÷, =, <, >**: = is two equal, parallel lines, close together.
  - **Fraction bar**: clearly wider than both numerator and denominator, with numerator and denominator well above and below it. Recognisers confuse fraction lines with minus signs and overlines [40].
  - **Exponents**: about half size and raised by half the x-height, so "x²" does not read as "x2".
  - **Brackets, slash, √**: brackets taller than digits; a slash for fractions slanted and longer than a 1; the radical's tick clearly separate from a 1 or v.
- **Drills:** Copy, then dictation, of single symbols, then symbol-number pairs ("-3", "2×5", "x²").
- **Measured:** Symbol reading; position relative to the mid-line; fraction bar width ratio; exponent size ratio.
- **Mastery:** Each symbol Steady; symbol-number pairs exact in 19 of 20.

### Level 6: Confusable pairs (runs alongside Levels 2 to 5)

- **Goal:** Each pair the recogniser confuses has one written feature that separates it.
- **Drills:** Pair drills with random order; minimal-pair strings ("2z2", "s5s", "1l7", "0o0"); words and numbers that contain both members ("zone 2", "5 sums").
- **Measured:** Pair accuracy (both members read correctly), and the margin between the right reading and the partner when the recogniser gives alternatives.
- **Mastery:** 18 of 20 correct in random pair drills on 2 different days, then no misread of the pair in real answers for 14 days.
- **Feedback:** Show the two forms side by side with the distinguishing feature highlighted.

| Pair | Distinguishing feature to adopt | Source |
|---|---|---|
| 2 / z / Z | 2: curved top, flat base, no loop. z and Z: short bar through the middle | Crossed z is a European convention [41] (unverified) |
| 1 / 7 | 1: plain stroke or small flag, no top bar. 7: flat top bar plus a short crossbar | Crossed 7 is common in Europe [41] |
| 1 / l / I / \| | l: tall with a small right-turned tail at the base. I: bars top and bottom. 1: digit height with a flag | [41]; convention |
| 4 / 9 / y | Open-top 4 (two strokes, top left open). 9 closed and round, sits on the baseline | Open 4 [41] |
| 5 / s / S | 5: flat top flag drawn as a separate stroke, angular join. s: all curves, x-height | Convention |
| 0 / o / O | 0: narrow oval at digit height. o: round, at x-height. Slash 0 only if misreads persist (it clashes with ∅) | [41] |
| 6 / b | 6: curved top. b: straight vertical stem | Convention |
| 9 / g / q | 9 sits on the baseline. g has a left hook below it. q has a straight descender with a right flick | Convention; q is among the least legible letters [5] |
| u / v | u: rounded base and a stem on the right. v: sharp point, no stem | u among least legible [5] |
| a / d / u / o | a: top closed and stem at x-height. d: stem rises to ascender height | a among least legible [5] |
| n / h / r | h: ascender full height. n: arch returns to the baseline. r: short arch | Convention |
| c / e | e: clear horizontal bar | Convention |
| x / × | Variable x written as two back-to-back arcs ")(". Times sign: two straight diagonals, small and centred | Common math-teaching advice (unverified) |
| t / + | t: tall stem with a curved foot, bar near the top of the x-height. +: centred, equal arms | Convention |
| − / - / fraction bar / overline | Minus: mid-line, digit width, spaces around. Fraction bar: wider than numerator and denominator. Hyphen: only between letters | Fraction line vs minus vs overline confusion [40] |
| case pairs (c/C, s/S, x/X, and others) | Keep x-height clearly below cap height | Merged classes in EMNIST [39] |

### Level 7: Joins, words and spacing

- **Goal:** Legible words at a natural pace, with even spacing.
- **Drills:** Copy, then dictation, of words that hold today's target letters. Use English vocabulary from the learner's own lessons. Then short sentences. Joins are optional: a mixed style is fine [6].
- **Measured:** Word reading accuracy; gap between letters relative to x-height and its spread; gap between words (should be clearly larger, about the width of an "o"; a design choice); baseline drift; slant spread across the word.
- **Mastery:** 95% of words read exactly over 40 words on 2 days, with word gaps always larger than letter gaps.

### Level 8: Math expressions

- **Goal:** Whole answers that the recogniser transcribes exactly.
- **Drills:** Dictation of expressions at the learner's level: "2x + 5 = 17", "-3.5 × 4", "x² - 7x + 12", "3/4 of 12". Then expressions inside real exercise formats.
- **Measured:** Exact match of the transcription; structure errors (fraction parts, exponents, signs); which symbol failed.
- **Mastery:** 19 of 20 expressions exact, on 2 days.

### Level 9: Speed and fluency

- **Goal:** Faster writing with no loss of legibility.
- **Drills:** Timed copy of a sentence for 90 seconds [4]; the alphabet in order as fast as possible, scored on the first 15 seconds (the "alphabet task" from Berninger and Graham's research; timing unverified); timed expression copy.
- **Measured:** Letters or symbols per minute; L under time pressure; fluency from stroke data (velocity peaks per stroke, pen-lift time) [27] [28].
- **Mastery:** Speed rises against the learner's own baseline while L stays ≥ 0.9. No fixed speed target: adult norms exist (DASH 17+, ages 17 to 25 [34]) but are paper-based.
- **Feedback:** Show speed and legibility together, so speed never "wins" alone. If L drops below 0.85 at the new speed, the next set slows down.

---

## 3. Personalisation and scheduling

### Inputs

1. **Misread log:** the learner tapped "That's not what I wrote". Record the intended glyph, the reading, the answer context and the time. This is the strongest signal.
2. **Recogniser readings:** per-glyph reading, confidence and, when available, the runner-up reading. The runner-up gives the confusion pair.
3. **Stroke metrics** from PencilKit: each `PKStrokePoint` carries location, time offset, force, azimuth, altitude and size [43].
4. **Usage frequency:** how often each glyph appears in the learner's real answers. In math, x, 2, =, − and the digits appear constantly.

These signals feed handwriting state only. A misread flag must never change subject mastery (`SkillState`), as the repo rules require.

### Picking today's targets

Priority for each glyph = recent misreads (weighted, decaying over about 14 days) + (1 − L) + size or slant spread + usage frequency + review due. Pick 2 to 4 target glyphs and the 1 confusion pair with the highest score. Always drill both members of a pair. Each session also mixes in 2 or 3 Steady glyphs due for review, so practice stays interleaved.

### Session formats

- **Warm-up before practice (default, 2 minutes).** 20 to 30 seconds of strokes (Level 1), then about 90 seconds of mixed Memory, Dictation and Pair drills on today's targets (roughly 30 to 50 glyphs), then one in-context item. Feedback as a single summary at the end. It runs before English or math practice and can be skipped.
- **Focused session (optional, 5 to 8 minutes, at most once a day).** For a new family or level. Stop early on fatigue signs: speed falls and L falls over 2 sets in a row.
- **No marathon sessions.** Spacing beats massing [21]. Several short sessions a week over several weeks is the target; the evidence suggests at least 20 sessions before expecting stable change [7] (unverified).

### Spacing

Review intervals per glyph after it becomes Steady: 1, 2, 4, 7, 14, 30 days. A misread in a real answer resets the glyph to a 1-day interval. This is a standard expanding schedule, not one tested on handwriting.

### Interleaving with real work

- Real answers are the transfer test. After a drill on z, track z in the next real answers. Lower misreads in real work is the outcome that counts.
- When a real answer contains a glyph that is in training, the app can show its form as a small hint above the writing area before the learner writes (a model, not a correction). Remove the hint once the glyph is Steady, so it does not become a crutch [14].

---

## 4. Measurement plan

### Per-glyph legibility score L

For each attempt, compute a score s:

- **s = 1:** the recogniser reads the intended glyph with high confidence, and the runner-up (if given) is not its confusion partner.
- **s = 0.5:** read correctly but with low confidence, or the runner-up is the confusion partner with a close score.
- **s = 0:** misread.
- A learner misread flag in a real answer counts as s = 0 and is weighted double.

L = exponentially weighted average of s over the last 20 attempts (recent attempts weigh more). Compute L separately for isolated drills and for real answers; report the lower of the two.

**Recogniser notes:**

- **Apple Vision** (`VNRecognizeTextRequest`) gives a confidence from 0 to 1 per recognised string [42]. A developer reports that the values cluster at 0.5 and 1.0, so treat them as coarse [42] (unverified). Another reports trouble recognising single hand-drawn letters [42] (unverified). Run Vision on short strings, or put the glyph inside a fixed frame string, and use `boundingBox(for:)` on character ranges [42].
- **Claude** gives no calibrated per-glyph confidence. Ask it for the reading of each glyph plus its top alternative, and treat any stated confidence as a rough guide. Read twice and compare when the result matters.
- **Use both.** Drill grading on-device with Vision is cheap. Sample a share of drills to Claude, since Claude grades the real answers. A glyph is only Steady if both read it correctly.

### Stroke-level metrics

| Metric | How | Used for |
|---|---|---|
| Stroke count and order | Match strokes to the model template | Diagnosing a bad form; not a goal in itself |
| Stroke direction | Start-to-end vector; curve direction (c-curves counterclockwise) | Explaining a misread (for example a clockwise o that closes like a 6) |
| Size | Glyph height ÷ x-height (or cap height); spread across attempts | Consistency; case pairs |
| Slant | Angle of the main downstrokes; spread across a word | Consistency |
| Closure | Gap at the join of a, d, g, o, q, 6, 9 | The commonest cause of a/u, a/d, 9/4 errors |
| Spacing | Letter gap and word gap ÷ x-height | Words, expressions |
| Baseline | Bottom of each glyph against the guide line | Drift; exponent and fraction layout |
| Fluency | Velocity peaks per stroke, pen-up time, jerk | Level 9; automaticity in adults shows as fewer velocity peaks [28] |
| Speed | Glyphs per minute | Level 9 |
| Pressure and tilt | Record only | Fatigue signs; tablet studies use them for diagnosis [27], but they are not a training target |

Human legibility scales score the same features: form, alignment, size and spacing (Minnesota Handwriting Assessment [32]); letter and word legibility, speed, spacing, size and alignment (ETCH [33]); global legibility, reading effort, layout and letter formation (Handwriting Legibility Scale [30]). These scales are for children and paper. The app uses the same features with a recogniser as the reader.

### Showing progress without discouraging

- **Glyph map:** every glyph as a tile with its state (New, Practising, Steady, Fluent). No numbers on tiles.
- **Counts only rise:** "41 Steady or Fluent". A slipping glyph keeps its place in the count and gets a "needs practice" badge, and the review queue picks it up.
- **Before and after:** the learner's first and latest version of a glyph or sentence side by side. This shows change better than any score.
- **Real-work misreads per week:** a falling line is good news. Label it "misreads in your answers" so a fall reads as progress.
- **Session summary in words:** "z is now crossed every time. Next: 4 vs 9."
- Never show a per-attempt percentage, a ranking, or a score that can fall.

---

## 5. Risks and limits

- **Over-fitting to one recogniser.** A form one model accepts may fail another or a human reader. Mitigation: prefer forms that people also read easily (closure, distinct features, constant size); require both Vision and Claude to agree before Steady; re-test Steady glyphs on the other recogniser now and then.
- **The recogniser may be the problem.** Some "That's not what I wrote" flags will be recogniser errors on clear writing. Fix the recogniser side too: tell it the expected answer type (digits only, an algebraic expression, an English word), and use Vision's language and custom-word settings. This may remove more misreads than drills, at lower cost to the learner.
- **Adult habits are entrenched.** Automatic forms return under time pressure. Change only the forms that fail, one distinguishing feature at a time, and test under speed (Level 9) and in real answers. Direct evidence on retraining adult handwriting is thin; most studies are on children [1] [7] or on adults with Parkinson's disease [29].
- **Speed-legibility trade-off.** Training one can hurt the other [29]. Always measure both together.
- **Fatigue and boredom.** Short sessions, stop rules, and real-word content. Drills must not crowd out the English and math the app exists for.
- **The tablet surface differs from paper.** Glass has low friction; adults and children all wrote faster, with less control, on a tablet [28]. Gains on the iPad may not carry over fully to paper, and the reverse. A matte screen protector may help (unverified).
- **Grip.** Do not train grip. Grip type did not affect speed or legibility in 120 grade 4 children [31]. Brief advice is enough: a comfortable grip, forearm resting on the screen, the iPad tilted slightly, and palm rejection on.
- **Contested motor-learning effects.** Contextual interference [10] [11], external focus [17] and self-control [18] all have critics who say the published effects are inflated. The program uses them because they cost nothing, not because the gains are certain.
- **Feedback during writing.** Real-time correction on a tablet is tempting. It improves performance during practice and harms retention [12]. Concurrent feedback was tested in a preschool tablet study [24]; I could not read its full results (unverified). Real-time sound feedback on pen movement (sonification) is under study [25]; wait for retention evidence before using it.

---

## 6. Sources

1. Santangelo, T. and Graham, S. (2016). A comprehensive meta-analysis of handwriting instruction. *Educational Psychology Review* 28, 225-265. https://doi.org/10.1007/s10648-015-9335-1
2. Berninger, V. et al. (1997). Treatment of handwriting problems in beginning writers: Transfer from handwriting to composition. *Journal of Educational Psychology* 89(4), 652-666. https://doi.org/10.1037/0022-0663.89.4.652 (summary: https://www.washington.edu/news/1998/01/30/in-spite-of-computers-handwriting-instruction-is-important-because-of-carry-over-to-composition/)
3. Graham, S., Harris, K. and Fink, B. (2000). Is handwriting causally related to learning to write? *Journal of Educational Psychology* 92(4), 620-633. https://doi.org/10.1037/0022-0663.92.4.620
4. Graham, S. (2009-2010). Want to improve children's writing? Don't neglect their handwriting. *American Educator*, Winter, 20-27. https://www.aft.org/sites/default/files/graham.pdf
5. Graham, S., Weintraub, N. and Berninger, V. (2001). Which manuscript letters do primary grade children write legibly? *Journal of Educational Psychology* 93(3), 488-497. https://cris.huji.ac.il/en/publications/which-manuscript-letters-do-primary-grade-children-write-legibly/
6. Graham, S., Berninger, V. and Weintraub, N. (1998). The relationship between handwriting style and speed and legibility. *Journal of Educational Research* 91(5), 290-297. https://cris.huji.ac.il/en/publications/the-relationship-between-handwriting-style-and-speed-and-legibili/
7. Hoy, M., Egan, M. and Feder, K. (2011). A systematic review of interventions to improve handwriting. *Canadian Journal of Occupational Therapy* 78(1), 13-25. https://doi.org/10.2182/cjot.2011.78.1.3 (secondary summaries: https://pmc.ncbi.nlm.nih.gov/articles/PMC5915229 ; dosage figure: https://zhaw.ch/storage/gesundheit/institute-zentren/ier/weiterbildung/schreibschwierigkeiten-2014-zhaw.pdf)
8. Shea, J. and Morgan, R. (1979). Contextual interference effects on the acquisition, retention, and transfer of a motor skill. *Journal of Experimental Psychology: Human Learning and Memory* 5(2), 179-187. https://www.gwern.net/doc/psychology/spaced-repetition/1979-shea.pdf
9. Ste-Marie, D. et al. (2004). High levels of contextual interference enhance handwriting skill acquisition. *Journal of Motor Behavior* 36(1), 115-126. https://doi.org/10.3200/JMBR.36.1.115-126
10. Ammar, A. et al. (2023). The myth of contextual interference learning benefit in sports practice: A systematic review and meta-analysis. *Educational Research Review*. https://www.sciencedirect.com/science/article/pii/S1747938X23000301
11. Czyż, S. et al. (2024). High contextual interference improves retention in motor learning: systematic review and meta-analysis. *Scientific Reports*. https://pmc.ncbi.nlm.nih.gov/articles/PMC11237090/
12. Schmidt, R. and Wulf, G. (1997). Continuous concurrent feedback degrades skill learning. *Human Factors* 39(4), 509-525. https://doi.org/10.1518/001872097778667979
13. Winstein, C. and Schmidt, R. (1990). Reduced frequency of knowledge of results enhances motor skill learning. *Journal of Experimental Psychology: Learning, Memory, and Cognition* 16(4), 677-691. https://doi.org/10.1037/0278-7393.16.4.677
14. Salmoni, A., Schmidt, R. and Walter, C. (1984). Knowledge of results and motor learning: A review and critical reappraisal. *Psychological Bulletin* 95(3), 355-386. https://doi.org/10.1037/0033-2909.95.3.355
15. Lee, T. and Carnahan, H. (1990). Bandwidth knowledge of results and motor learning: More than just a relative frequency effect. *Quarterly Journal of Experimental Psychology* 42A, 777-789. https://experts.mcmaster.ca/display/publication1313886
16. Chua, L. et al. (2021). Superiority of external attentional focus for motor performance and learning: Systematic reviews and meta-analyses. *Psychological Bulletin* 147(6), 618-645. https://doi.org/10.1037/bul0000335
17. McKay, B. et al. (2024). Reporting bias, not external focus: A robust Bayesian meta-analysis and systematic review of the external focus of attention literature. *Psychological Bulletin* 150(11), 1347-1362. Preprint: https://raw.github.com/cartermaclab/carterlab-papers/main/2024_mckay-etal_reporting-bias-not-external-focus-a-robust-bayesian-meta-analysis-and-systematic-review-of-the-external-focus-of-attention.pdf
18. McKay, B. et al. (2022). Meta-analytic findings of the self-controlled motor learning literature: Underpowered, biased, and lacking evidential value. *Meta-Psychology* 6. https://conferences.lnu.se/index.php/metapsychology/article/view/2803
19. Chiviacowsky, S. and Wulf, G. (2002). Self-controlled feedback: Does it enhance learning because performers get feedback when they need it? *Research Quarterly for Exercise and Sport* 73(4). Described in: https://www.frontiersin.org/articles/10.3389/fpsyg.2012.00458/full
20. Wulf, G. and Lewthwaite, R. (2016). Optimizing performance through intrinsic motivation and attention for learning: The OPTIMAL theory of motor learning. *Psychonomic Bulletin and Review* 23(5), 1382-1414. https://pubmed.ncbi.nlm.nih.gov/26833314/
21. Donovan, J. and Radosevich, D. (1999). A meta-analytic review of the distribution of practice effect. *Journal of Applied Psychology* 84(5), 795-805. https://www.gwern.net/docs/spaced-repetition/1999-donovan.pdf ; Lee, T. and Genovese, E. (1988). Distribution of practice in motor skill acquisition. *Research Quarterly for Exercise and Sport* 59(4). https://www.gwern.net/doc/psychology/spaced-repetition/1988-lee.pdf
22. Li, J. and James, K. (2016). Handwriting generates variable visual input to facilitate symbol learning. *Journal of Experimental Psychology: General* 145(3), 298-313. https://pmc.ncbi.nlm.nih.gov/articles/PMC4755885
23. Acha, J., Ibaibarriaga, G. and Perea, M. (2025). Handwriting and letter learning in prereaders (copying, tracing, typing). *Journal of Experimental Child Psychology*. https://www.uv.es/mperea/HandwritingJECP.pdf
24. Patchan, M. and Puranik, C. (2016). Using tablet computers to teach preschool children to write letters: Exploring the impact of extrinsic and intrinsic feedback. *Computers and Education* 102, 128-137. https://doi.org/10.1016/j.compedu.2016.07.007
25. Danna, J. and Velay, J.-L. (2015). Basic and supplementary sensory feedback in handwriting. *Frontiers in Psychology* 6, 169. https://pmc.ncbi.nlm.nih.gov/articles/PMC4335466
26. Bonneton-Botté, N. et al. (2020). Can tablet apps support the learning of handwriting? An investigation of learning outcomes in kindergarten classroom. *Computers and Education* 151, 103831. https://hal.archives-ouvertes.fr/hal-02480182
27. Asselborn, T. et al. (2018). Automated human-level diagnosis of dysgraphia using a consumer tablet. *npj Digital Medicine* 1, 42. https://pmc.ncbi.nlm.nih.gov/articles/PMC6550155
28. Gerth, S. et al. (2016). Is handwriting performance affected by the writing surface? Comparing preschoolers', second graders', and adults' writing performance on a tablet vs. paper. *Frontiers in Psychology* 7, 1308. https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2016.01308/full
29. Nackaerts, E. et al. (2017). Handwriting training in Parkinson's disease: A trade-off between size, speed and fluency. *PLoS ONE* 12(12), e0190223. https://doi.org/10.1371/journal.pone.0190223
30. Barnett, A., Prunty, M. and Rosenblum, S. (2018). Development of the Handwriting Legibility Scale (HLS). *Research in Developmental Disabilities* 72, 240-247. https://doi.org/10.1016/j.ridd.2017.11.013 (scale: https://www.brookes.ac.uk/phpd/research/resources/handwriting-legibility-scale)
31. Schwellnus, H. et al. (2012). Effect of pencil grasp on the speed and legibility of handwriting in children. *American Journal of Occupational Therapy* 66(6), 718-726. https://experts.mcmaster.ca/display/publication911178
32. Minnesota Handwriting Assessment (Reisman). Overview: https://www.txautism.net/evaluations/minnesota-handwriting-assessment
33. Evaluation Tool of Children's Handwriting (ETCH, Amundson). Overview: https://www.sralab.org/rehabilitation-measures/evaluation-tool-childrens-handwriting
34. Barnett, A. et al. (2011). Handwriting difficulties and their assessment in young adults with DCD: Extension of the DASH for 17- to 25-year-olds. *Journal of Adult Development*. https://uhra.herts.ac.uk/handle/2299/6860
35. Pfeiffer, B. et al. (2015). Effectiveness of the Size Matters Handwriting Program. *OTJR* 35(2), 110-119. https://eld.bl.uk/catalog/100060352711_0x000001
36. Learning Without Tears. Print letter group posters (Handwriting Without Tears). https://legacyd7.lwtears.com/sites/default/files/Print_Letter_Group_Posters_10162018.pdf
37. Getty-Dubay Italic. https://en.wikipedia.org/wiki/Getty-Dubay_Italic ; publisher: https://handwritingsuccess.com/
38. Palmer, A. N. The Palmer Method of Business Writing (1901 onward). https://gutenberg.org/cache/epub/66476/pg66476-images.html ; history: https://www.hagley.org/librarynews/muscular-movement-masses-palmer-method-business-writing
39. Cohen, G. et al. (2017). EMNIST: an extension of MNIST to handwritten letters. arXiv:1702.05373. https://arxiv.org/abs/1702.05373
40. Mahdavi, M. et al. (2019). LPGA: Line-of-sight parsing with graph-based attention for math formula recognition. ICDAR 2019. https://www.cs.rit.edu/~rlaz/files/Mahdavi_ICDAR_2019.pdf (typeset formulas; reports fraction line, minus and overline confusions)
41. Regional handwriting variation. Wikipedia (thinly cited). https://en.wikipedia.org/wiki/Regional_handwriting_variation
42. Apple. VNRecognizedText confidence: https://developer.apple.com/documentation/vision/vnrecognizedtext/confidence ; VNRecognizedText: https://developer.apple.com/documentation/vision/vnrecognizedtext ; forum, confidence values at 0.5 and 1.0: https://developer.apple.com/forums/thread/695693 ; forum, single letters: https://developer.apple.com/forums/thread/842742
43. Apple. PencilKit PKStrokePoint. https://developer.apple.com/documentation/pencilkit/pkstrokepoint

