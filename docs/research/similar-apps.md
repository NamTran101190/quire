# Similar apps: functionality and UX notes

Research date: November 2026. Sources are linked inline. "Unverified" marks a claim I could only find in one secondary source, a competitor's page, or not at all.

## 1. Top takeaways for our app

1. **Grade each line, not only the final answer.** Mathspace marks every handwritten step and points to the step where the reasoning broke. Goodnotes built its math assistant because students could not find where a small error started. This is our core feature, and only these two apps do it with a pen. (Mathspace, Goodnotes)
2. **Show what the recogniser read before you grade it.** Apple Math Notes marks unreadable math with red dotted lines and ambiguous characters with blue ones. Goodnotes lets you check the parsed lines and fix them in LaTeX. MyScript shows a live preview in grey. A grade built on a misread "4" for "9" destroys trust. (Apple, Goodnotes, MyScript)
3. **Let the learner keep the mistake on the page.** In Goodnotes' user tests, some students left the wrong line and wrote the fix on the next line instead of erasing. The canvas should allow that, and the grader should read the last attempt. (Goodnotes)
4. **Hold back help before an attempt; offer it after a miss.** Khanmigo's first version waited for students to ask, and a two-year study found most never did. Khan now gives only a hint before an attempt and pops up help after a wrong answer. (Khanmigo)
5. **Use a hint ladder, and give less credit for help.** ALEKS gives double credit only when you answer two in a row without opening the explanation. Goodnotes moves from a light cue to a hint, then to step-by-step help. (ALEKS, Goodnotes)
6. **Aim for about 80% predicted success.** Duolingo's Birdbrain picks exercises by predicted success and calls 79% "just right" and 45% discouraging. This matches our 70-85% target. (Duolingo)
7. **Let reviews of hard skills count as reviews of their prerequisites.** Math Academy's FIRe gives partial review credit down the skill graph, so a learner doing two-step equations is also reviewing one-step ones. This cuts review load, and our skill graph already has the edges. (Math Academy)
8. **Do not punish errors near mastery.** IXL takes 3-8 points for a miss above 90 and adds only 1-2 for a hit, and that drop is its most common complaint. ALEKS learners also hate losing "learned" topics. Show a fall in mastery as "needs review", not as lost score. (IXL, ALEKS)
9. **Separate "learned" from "retained".** ALEKS shows topics as learned (practised) and mastered (proved later on a check). Khan only grants "Mastered" through mixed review. This maps well to BKT mastery plus a spaced-retention check. (ALEKS, Khan Academy)
10. **Streaks need slack.** Duolingo's own tests found that Streak Freezes and a weekend pass raised return rates, and that learners who binge are more likely to quit. Its 2025 switch from hearts to energy, which limits practice, drew heavy complaints. Our app should reward steady pacing and never rate-limit practice. (Duolingo)
11. **Ground generated content in the source, and cite it.** NotebookLM's "Explain" links each quiz answer to the source passage. StudyFetch reviewers say output quality depends on clean input. Show which page each skill and exercise came from, and flag pages that failed to extract. (NotebookLM, StudyFetch, Notability)
12. **For language, practise on the learner's own text.** LingQ turns imported text into a reader with word states (new, learning, known). Clozemaster builds cloze sentences around the rarest of the common words. Both fit "dump material, get exercises". (LingQ, Clozemaster)

## 2. Comparison table

| App | Platform | Content source | Adaptivity | Handwriting | Feedback style |
|---|---|---|---|---|---|
| Apple Math Notes | iPadOS 18+ (Notes, Calculator) | User writes it | None | Core: write `=` to solve, result in your handwriting | Instant answer, red/blue dotted marks for recognition issues |
| Goodnotes (Math Assist, AI for Math) | iPad, Mac, others | User notes, PDFs, exam-prep packs | Light (exam-prep dashboard) | Core: on-device recognition, LaTeX edit | Spellcheck-style cue, hints, step-by-step, "Teach Me" |
| Notability (Learn) | iPad, Mac | User notes, PDFs, audio | None found | Note-taking (math solving on roadmap) | Generated quizzes and flashcards |
| Mathspace | iPad, web | Publisher curriculum | Adaptive practice | Core: write each step, each line marked | Per-step marks, hints, videos |
| MyScript Calculator / Notes | iPad, others | User writes it | None | Core: gestures, live preview | Instant result or on demand |
| Mathpix | Apps + API | Images, PDFs, ink strokes | None | Ink-to-LaTeX API with live updates | Recognition only |
| Skritter | iOS, Android, web | Textbook and user lists | SRS with chosen retention | Core: stroke-by-stroke grading | Instant per stroke |
| Khanmigo / Khan Academy | Web, apps | Khan curriculum | Mastery levels, mastery challenges | None | Socratic chat, hints |
| Photomath | Phone, tablet | Camera scan | None | Reads handwritten photos | Full solution, animated steps |
| Microsoft Math Solver | Retired July 2025 | Camera, ink | None | Had ink input | Steps |
| Gauth | Phone, tablet | Camera scan | None | Reads photos | AI solution, paid human tutors |
| Brilliant | iOS, Android, web | Own courses | Picks next practice problem, spacing, interleaving | None | Interactive lessons, no hints in practice sets |
| ALEKS | Web, iPad app | Publisher curriculum | Knowledge space theory, knowledge checks | None (typed answer editor) | Immediate, "Explain" page, points bar |
| Squirrel AI | Web, tablets, centres | Own curriculum | Nano-level knowledge graph, knowledge tracing | Not found | Error-cause diagnosis |
| IXL | Web, apps | Own curriculum | SmartScore per skill | None | Explanation after each miss |
| Math Academy | Web | Own curriculum | Knowledge graph, diagnostic, FIRe spaced repetition | None | Immediate, worked solutions |
| Duolingo | iOS, Android, web | Own courses | Birdbrain + half-life regression | None for Latin scripts | Instant, "Explain My Answer" |
| Speak | iOS, Android, web | Own courses | Personalised review from mistakes | None (speech) | Correction cards after each spoken turn |
| ELSA Speak | iOS, Android | Own courses | Skill scores | None (speech) | Colour per phoneme |
| Busuu | iOS, Android, web | Own CEFR courses | Smart review, study plan | None | Instant + delayed human feedback |
| Clozemaster | iOS, Android, web | Tatoeba sentences, user collections | Fixed-interval SRS | None | Instant right/wrong |
| LingQ | iOS, Android, web | Any imported text, audio, video | Word-state tracking | None | Dictionary popups, word reviews |
| Anki (FSRS) | All | User-made cards | FSRS per card | Optional scratchpad | Self-graded |
| NotebookLM | Web, apps | User sources | None (quiz difficulty chosen) | None | Cited explanations, Socratic "Learning Guide" |
| Quizlet (Learn) | All | User or shared sets, uploads | Learn mode rounds | None | Instant |
| StudyFetch | Web, apps | Uploads, lecture recordings | Not documented | None | Grounded AI tutor |
| Knowt | Web, apps | Uploads, Quizlet import | Learn mode, SRS mode | None | Instant |
| Google Learn Your Way | Web (Labs experiment) | Textbook PDF | Re-levels text, quizzes route back | None | Section quizzes with feedback |

## 3. Per-app notes

### Handwriting and Pencil-first

#### Apple Math Notes (iPadOS 18+)
- **Core:** Write math with Apple Pencil in Calculator or Notes. When you write `=`, the answer appears in a copy of your own handwriting ([Apple newsroom](https://www.apple.com/newsroom/2024/06/ipados-18-introduces-powerful-intelligence-features-and-apps-for-apple-pencil)). Edit any number and the result updates at once. Hover a number to get a slider that changes it live ([Mashable](https://mashable.com/article/ipados-18-math-notes)). Graphs and variables are supported.
- **Recognition display:** Tapping `=` shows what Math Notes understood. Red dotted lines mark unrecognised or unsolvable math. Blue dotted lines mark ambiguous characters, which you tap to clarify ([Apple Support](https://support.apple.com/guide/iphone/solve-math-with-math-notes-iph46efa613a/ios)).
- **Rules:** It reads top-left to bottom-right. You must declare a variable before use. Variable names must use Latin letters. Results can appear automatically or as suggestions (same source).
- **Handwriting system:** iPadOS 18 also straightens and refines handwriting, and fixes spelling in your own writing style ([Six Colors](https://sixcolors.com/post/2024/09/ipados-18-review-ish-math-notes-calculator-and-weird-tab-bars)).
- **Weaknesses:** A hands-on video shows repeated "unknown symbol" errors on letters such as `a` and `x` ([YouTube test](https://www.youtube.com/watch?v=WWROY2pJqxk)). Calculus support is limited (unverified, [ComputerCity](https://computercity.com/phones/iphone/apple-math-notes)). It is a calculator, not a tutor: no steps, no checking of your working.
- **For us:** The red/blue dotted-line pattern is the best recognition-feedback design we found. Answers drawn in the learner's own handwriting look good, but that API is not public as far as I know (unverified).

#### Goodnotes (Math Assist, AI for Math, AI Math Assistance)
- **Math Assist:** Turn it on under Pen settings. Write an equation with `=`, and it glows blue once recognised. Tap the glow to choose a solving strategy, and the answer appears in handwriting. You can stop at any step and ask it to do the next one ([Goodnotes help](https://support.goodnotes.com/hc/en-us/articles/10779567357199-How-to-use-Math-Assist)). If it cannot solve the problem in one go, it suggests the next step. A "related lines" menu lets you check the recognised input, for example to catch a 4 read as a 9 ([Goodnotes video](https://www.youtube.com/watch?v=6JVgXg99M7s)).
- **AI for Math:** Lasso a problem, then choose Solve, Teach Me, or Guided Practice. Each detected equation has an edit icon to fix it in LaTeX before you continue. Solve gives expandable steps and a hidden answer. Teach Me asks you to pick a method, gives a hint, and asks you a question ([Goodnotes help](https://support.goodnotes.com/hc/en-us/articles/13683534670223-Goodnotes-AI-for-Math)).
- **Design rationale** ([Goodnotes design blog](https://www.goodnotes.com/blog/how-its-made-ai-math-assistance)):
  - Works "similarly to spellcheck, but for math", reacting to what is on the page in real time.
  - Feedback is kept unobtrusive, "enough to trigger self-reflection and self-correction". More help (hints, explanations, step-by-step) is there for learners who need it. The team named desirable difficulty and the zone of proximal development as goals.
  - In tests, some students kept the mistake and wrote the correction on the next line. The flow was designed to allow this.
  - Recognition runs on device.
  - Interactive Exam Prep adds a dashboard of study time and performance by topic.
- **Weaknesses:** The feature is labelled experimental. User forum requests ask for automatic detection and correction of errors in working ([Goodnotes feedback forum](https://feedback.goodnotes.com/forums/191274-customer-suggestions-for-goodnotes-apple/filters/top?category_id=523187)), which suggests this is not yet complete.
- **For us:** The closest model for our answer canvas and the source of the "keep the mistake" finding.

#### Notability (Learn)
- **Core:** Learn turns a note, PDF, or recording into a summary, quizzes, flashcards, and fill-in-the-blanks. It uses Claude and Gemini, and pairs smaller models with careful prompts to stay fast and cheap ([Notability blog](https://blog.notability.com/post/inside-notability-learn)).
- **Limits:** Content must be 250 to about 20,000 words. A quiz uses one note only. Image-only PDFs may need OCR first ([Notability help](https://support.gingerlabs.com/en-us/articles/16300046-notability-learn)).
- **Roadmap:** A study timer, study goals, and math problem solving with handwriting recognition (blog above).
- **For us:** Set minimum and maximum material sizes and tell the learner when a scanned PDF has no text.

#### Mathspace
- **Core:** Learners write each step with a finger or stylus. Mathspace recognises the handwriting and marks each step, which pinpoints the step with the misconception ([App Store](https://itunes.apple.com/us/app/mathspace-for-students/id1445097311?l=en-US), [SchoolsPLP summary](https://schoolsplp.helpscoutdocs.com/article/135-mathspace)). Hints and videos are available ([mathspace.co](https://mathspace.co)).
- **Weaknesses:** App Store rating is 3.9. Reviews say the writing pad misreads numbers and that the app expects one method, which differs from what the teacher taught (App Store link above).
- **For us:** Our grader must accept any valid method, not one canonical path. An LLM grader helps here, but needs a rule: judge each step for validity, not for matching a reference.

#### MyScript Calculator and MyScript Notes (formerly Nebo)
- **Calculator:** Results appear as you write. "?" works as an unknown. You can choose automatic solving or solving on demand. Scratch out, strike through, or cross out to erase, and write over a symbol to replace it ([MyScript](https://www.myscript.com/calculator)).
- **Notes:** Gestures erase, split, and join words. A grey preview in the top-left shows the live reading of your handwriting ([Paperlike review](https://paperlike.com/blogs/paperlikers-insights/myscript-notes-app-review)). Math blocks solve multi-line work and export LaTeX ([MyScript Notes](https://www.myscript.com/notes)).
- **User praise:** One App Store reviewer liked that it does not convert at once but waits for a double tap, which is "less distracting" ([App Store](https://apps.apple.com/us/app/myscript-notes-ai-handwriting/id1119601770)).
- **For us:** Scratch-out to erase and a quiet, optional recognition preview. Grade on an explicit Check, not while the learner is still writing.

#### Mathpix
- **Core:** Image, PDF, and digital-ink OCR to LaTeX. The ink API (`v3/strokes`) can return live rendering as you draw, and supports scribbling out to erase ([Mathpix digital ink](https://mathpix.com/digital-ink)).
- **Weaknesses:** Very good on typeset math, "passable" on handwriting per a user quote on [mathpix.com](https://mathpix.com). A competitor's test shows misreads on a messy handwritten page (competitor source, treat as unverified: [handwritingocr.com](https://www.handwritingocr.com/mathpix-alternative)).
- **For us:** A fallback if Claude's vision misreads math, and a good tool for ingesting printed textbook PDFs.

#### Skritter
- **Core:** Handwriting flashcards for Chinese and Japanese. Each stroke is graded as you write, and the app corrects you the moment you go wrong ([CLI](https://studycli.org/learn-chinese-online/what-is-skritter)). After a correct stroke it draws a clean version; "raw squigs" mode shows your own strokes instead, which is closer to paper ([Hacking Chinese](https://www.hackingchinese.com/skritter-chinese-review-boosting-your-character-learning)).
- **Adaptivity:** Spaced repetition with a retention rate you choose, and adjustable recognition strictness ([lahlahbanana](https://lahlahbanana.com/2022/02/01/skritter-app-to-learn-chinese-characters-and-tingxie)). After a card, you grade how well you knew it.
- **For us:** Less relevant for English, but the strictness setting and the "show my raw writing vs clean version" toggle carry over.

### Math tutoring and solving

#### Khanmigo and Khan Academy mastery
- **Core:** A Socratic AI tutor that will not give the answer and instead asks guiding questions ([Khan Academy video](https://www.khanacademy.org/college-careers-more/khanmigo-for-students/x5443352261243283:introducing-khanmigo/x5443352261243283:getting-started-with-khanmigo/v/khanmigo-for-students-what-is-khanmigo-and-how-does-it-work)).
- **Evidence:** A University of Toronto study followed students in 18 Tennessee schools from 2024 to 2026. Most tried to get answers, and when Khanmigo refused, they mostly stopped using it. Khan Academy helped, but Khanmigo added nothing measurable ([Hechinger Report](https://hechingerreport.org/proof-points-khanmigo-math-ai-tutor), [NBER draft](https://www.nber.org/papers/w35620)).
- **Changes since:** Khanmigo now sits inside exercises. Before an attempt it gives little more than a hint. After a wrong answer it pops up on its own. Khan plans to let a bot-assisted redo count toward the five-in-a-row needed to move on (Hechinger, above).
- **Mastery model:** Skills move through Attempted, Familiar, Proficient, Mastered, and can move down. Only Proficient and Mastered count toward course mastery percentage ([Khan help](https://support.khanacademy.org/hc/en-us/articles/115002552631-What-are-Course-and-Unit-Mastery)). Mastered is reached only on a unit test, course challenge, or mastery challenge ([Khan for Educators](https://www.youtube.com/watch?v=-1hECZc0Ssc)). Mastery Challenges are 6 questions over 3 skills, chosen by time since last review and level, one per 12 hours ([Khan help](https://support.khanacademy.org/hc/en-us/articles/360037127892-What-are-Mastery-Challenges-in-course-mastery)). After any activity, a summary shows which skills went up or down.
- **For us:** Push help after errors instead of waiting to be asked. A post-session "skills up / skills down" summary is cheap and clear.

#### Photomath
- **Core:** Scan a printed or handwritten problem and get a step-by-step solution, often with several methods. Plus adds animated steps and textbook solutions ([App Store](https://apps.apple.com/us/app/photomath/id919087726), [photomath.com](https://photomath.com)).
- **Weaknesses:** Ads on the free tier and misreads of handwriting ([Nibble review](https://nibble-app.com/blog/photomath-app)). It solves problems but does not build a practice habit (same source).
- **For us:** Animated single-step expansion is a good worked-example format. The answer-first flow is what we must avoid during practice.

#### Microsoft Math Solver
- Retired as a standalone app on July 7, 2025. Microsoft points users to the web version and to Math Assistant in OneNote ([Microsoft Q&A](https://learn.microsoft.com/en-us/answers/questions/4749595/please-bring-back-math-solver), [@MicrosoftMath](https://x.com/MicrosoftMath)). It had ink input, steps, graphs, and practice quizzes ([Wikipedia](https://en.wikipedia.org/wiki/Microsoft_Math_Solver)). No longer a live reference.

#### Gauth
- **Core:** ByteDance's scan-and-solve app for many subjects, with AI steps, "how" and "why" tips, and paid live human tutors ([gauthmath.com](https://www.gauthmath.com), [Dupple](https://dupple.com/reviews/gauth-ai)).
- **Weaknesses:** Inconsistent accuracy on multi-step problems ([Brave Parenting](https://braveparenting.net/brave-parenting-guide-to-gauth-ai-study-companion)), billing and cancellation complaints (Dupple), and risk of dependence on answers ([Nibble](https://nibble-app.com/blog/gauth-app)).
- **For us:** A reminder to verify Claude's own solutions (for example by computing the answer twice or checking with a CAS step) before grading against them.

#### Brilliant
- **Core:** Short interactive lessons that let learners try a problem before the procedure is taught. Each lesson has practice sets that "feel like low-stakes quizzes". In practice sets the hints and visual aids are removed ([Brilliant about](https://brilliant.org/about)).
- **Adaptivity:** Brilliant "predicts the optimal next problem", tests spacing in weak areas, and mixes problems from several concepts so the learner must pick the method (same source).
- **Motivation:** Streaks, with a "streak charge" that forgives a missed day ([App Store reviews](https://apps.apple.com/us/app/913335252?platform=iphone&see-all=reviews)).
- **User requests:** One App Store reviewer asks for a stylus note pad and for generated exercises to practise any concept on demand (same link). Both are things our app does.
- **For us:** Two modes: a lesson with scaffolding, and practice with scaffolding removed. Interleave skills in practice.

#### ALEKS (knowledge space theory)
- **Initial Knowledge Check:** About 20-30 adaptive, open-response questions. No right/wrong feedback during the check. An "I don't know" button exists. The result is the set of topics known, not known, and ready to learn ([McGraw Hill](https://www.mheducation.com/prek-12/support/knowledge/what-is-a-knowledge-check.html)).
- **Progress view:** The ALEKS Pie. Each slice is a course area, split into mastered (dark), learned (light), and remaining (grey) ([ALEKS guide](https://www.aleks.com/highered/math/New_IM_HE_Math_Quick_Start_Guide.pdf)).
- **Learning Mode scoring:** A topic is learned at 5 points. +1 for a correct answer, -1 for a wrong one, never below zero. Two correct in a row without opening the explanation earns double credit, with messages such as "2 in a row! Double credit!" ([ALEKS FAQ](https://www.mheducation.com/prek-12/support/knowledge/aleks-frequently-asked-questions-faq-for-students.html), [ALEKS student guide](https://www.aleks.com/manual/pdf/student-account-independent-use.pdf)).
- **Feedback flow:** A wrong answer shows the problem again with feedback on the error and the old answer still in the editor to fix. "Explain" opens a worked example. After too many misses, the system may go straight to the explanation ([ALEKS instructor manual](https://www.aleks.com/manual/pdf/educators-mpacc.pdf)). If a learner cannot learn a topic after repeated attempts, ALEKS offers another one (FAQ above).
- **Retention:** Progress Knowledge Checks appear after some hours of study. Topics lost there return to the learning path as "Needs More Practice" ([ALEKS student guide](https://www.aleks.com/highered/math/New_ALEKS_Student_Module_Reference_Guide.pdf), [Knowledge Checks overview](https://www.aleks.com/resources/ALEKS_Knowledge_Checks_Overview_for_Students.pdf)).
- **Complaints:** Rigid answer formats, losing topics after a check, and dense explanations ([summary video](https://www.youtube.com/watch?v=GCWLqk1nhyo&vl=en)).
- **For us:** The "ready to learn" frontier fits our skill graph. Copy the visible points bar and the rule that explanation use lowers credit. Avoid the feeling of losing progress.

#### Squirrel AI
- **Core:** Splits subjects into very fine knowledge points (over 10,000 for middle school math) linked in a graph. Starts with a diagnostic test. The system, not the student, chooses the order ([Wikipedia](https://en.wikipedia.org/wiki/Squirrel_AI)). When a student errs, it looks for the missing prerequisite ([Squirrel AI](https://squirrelai.com/technology)).
- **Progress view:** Reports show knowledge points turning red to green ([Squirrel AI](https://squirrelai.com/how-it-works)).
- **Criticism:** Experts quoted by MIT Technology Review say it is adaptive but not personal: it ignores what learners want and does not teach them to manage their own learning ([MIT Technology Review](https://www.technologyreview.com/2019/08/02/131198/china-squirrel-has-started-a-grand-experiment-in-ai-education-it-could-reshape-how-the)).
- **For us:** Prerequisite tracing after an error is worth copying. As a single adult learner, the owner should also be able to override the plan.

#### IXL (SmartScore)
- **Core:** A 0-100 score per skill, not percent correct. 80 is proficient. From 90 (the Challenge Zone) a correct answer adds 1-2 points and a wrong one costs 3-8. Reaching 100 can take up to 10 correct in a row ([IXL SmartScore guide](https://www.ixl.com/materials/SmartScore_Guide.pdf)).
- **Feedback:** After a miss, IXL shows how to solve that question (same source).
- **Complaints:** One miss at 99 can drop the score to the high 80s, which learners feel as punishment ([Boddle](https://www.boddlelearning.com/article/ixl-punishes-wrong-answers)).
- **For us:** A clear example of a score that feels unfair. BKT can already handle this. The display should not swing wildly.

#### Math Academy (added: closest fit for an adult with a knowledge graph)
- **Core:** A full math knowledge graph, an adaptive diagnostic, and a student model that places answers on the graph to build a knowledge profile ([Math Academy](https://www.mathacademy.com/how-our-ai-works)).
- **FIRe (Fractional Implicit Repetition):** A review of an advanced topic gives partial review credit to the simpler topics it uses, so fewer explicit reviews are needed ([Justin Skycak](https://justinmath.com/individualized-spaced-repetition-in-hierarchical-knowledge-structures)). Memory decays exponentially; the interval is set by when memory falls to half ([Frank Hecker](https://frankhecker.com/2025/02/14/math-academy-part-7)).
- **Other mechanics:** Prerequisites from earlier courses are mixed into the queue when needed. Periodic quizzes mix several lessons ([Andy Matuschak's notes](https://notes.andymatuschak.org/z4WGXpWwYbbBjrnDQRao6pE)). After a long break, learners retake the diagnostic to reset the frontier (Skycak, above).
- **For us:** FIRe is the most direct upgrade to our "BKT + spaced review" design. Re-diagnosis after a break is a clean answer to "what if I stop for a month".

### Language

#### Duolingo
- **Birdbrain:** Predicts the chance a learner gets a given exercise right, from both learner ability and exercise difficulty ([Duolingo blog](https://blog.duolingo.com/learning-how-to-help-you-learn-introducing-birdbrain)). V1 worked like chess ratings; V2 is an LSTM that compresses each learner's history into 40 numbers and updates after every exercise ([IEEE Spectrum](https://spectrum.ieee.org/duolingo)). It ran in "shadow mode" first, logging predictions without using them (same source).
- **Difficulty target:** A 45% chance "is going to feel very hard", and 79% is "just the right level of challenge" ([Duolingo video](https://www.youtube.com/watch?v=-CckdFDptt4)). The Session Generator uses these predictions to choose and order exercises in a lesson.
- **Word strength:** Half-life regression models the half-life of each word in memory and schedules practice ([Settles and Meeder 2016](https://research.duolingo.com/papers/settles.acl16.pdf), [code and data](https://github.com/duolingo/halflife-regression)).
- **Home screen:** In 2022 the skill tree became a single winding path of short thematic units with guidebooks. The CEO's stated aim was less confusion. It reintroduces old content through spacing. Critics miss the freedom to pick topics ([CNET](https://www.cnet.com/tech/services-and-software/8-changes-duolingo-made-for-easier-language-learning-in-2022), [Duoplanet](https://duoplanet.com/duolingo-new-learning-path-review)). A Practice Hub collects mistake review.
- **Feedback:** Instant right/wrong. "Explain My Answer" explains why an answer was right or wrong, tailored to what is hard for speakers of the learner's own language. It became free on January 1, 2026 ([Duolingo blog](https://blog.duolingo.com/explain-my-answer-now-free)).
- **Motivation:** Streaks. Allowing two Streak Freezes raised daily active learners by 0.38%. A Weekend Amulet made learners 4% more likely to return a week later. Learners who binge are more likely to quit ([Duolingo blog](https://blog.duolingo.com/how-streaks-keep-duolingo-learners-committed-to-their-language-goals), [Duolingo blog](https://blog.duolingo.com/how-duolingo-streak-builds-habit)). Duolingo says learners who reach a 7-day streak are 3.6x more likely to finish their course ([Duolingo on LinkedIn](https://www.linkedin.com/posts/duolingo_what-is-the-purpose-of-the-duolingo-streak-activity-7451978212991197185-wifM)).
- **Weaknesses:** In 2025 hearts (lost on mistakes) became energy (spent on every exercise) for free users, capping daily practice. Reaction was mostly negative ([Android Authority](https://www.androidauthority.com/quitting-duolingo-energy-system-3599842), [Class Central](https://www.classcentral.com/report/duolingo-breaks-hearts-for-energy)).
- **For us:** Copy the success-prediction target, the native-language-aware explanation, and the forgiving streak. Do not copy any limit on practice.

#### Speak
- **Core:** Learn, Practice, Apply. Short video lessons, then open AI conversation with real-time feedback on pronunciation and phrasing ([speak.com](https://www.speak.com)).
- **Feedback UI:** After a spoken turn, a card may show a grammar fix, a more natural phrasing, or a better word, and the conversation continues. Scores for pronunciation, fluency, vocabulary, grammar, and coherence update as you go ([Fluently review](https://getfluently.app/blog/speak-app-review), a competitor's site).
- **Adaptivity:** Premium Plus builds review lessons from your mistakes (speak.com).
- **Weaknesses:** No free plan; limited advanced content; light pronunciation depth ([LinkedIn review](https://www.linkedin.com/pulse/speak-app-review-can-ai-really-improve-fluency-emma-miller-agrre)).
- **For us:** The "correction card that does not stop the flow" fits written English answers too.

#### ELSA Speak (added: popular with Vietnamese learners of English)
- **Core:** Pronunciation drills with colour per sound: green correct, yellow close, red wrong. Tap a word for tips and to hear your audio next to the model ([ELSA blog](https://blog.elsaspeak.com/en/advantage-of-elsa-feedback)).
- **Evidence:** In a survey of Vietnamese EFL learners, 77.3% found it effective, but many reported accent bias in recognition of Vietnamese-accented English ([IJIRSS study](https://www.ijirss.com/index.php/ijirss/article/view/11309)).
- **For us:** Out of scope for v1, but a reference if speaking is added. Be careful with speech scoring for accented speech.

#### Busuu
- **Core:** CEFR-aligned courses (A1 to C1), lessons of about 5 minutes, three tabs: Learn, Community, Review ([Busuu review video](https://www.youtube.com/watch?v=BtQUUQ7Z6gU&vl=en-US), [icanlearn](https://www.icanlearn.com/busuu)).
- **Feedback:** Written and spoken answers go to native speakers in the community, who correct them. Feedback is not immediate ([Guide2Fluency](https://guide2fluency.com/languages/spanish/busuu-review)).
- **Plan:** A study plan built around a goal and a time frame ([CNN Underscored](https://www.cnn.com/2020/07/31/cnn-underscored/busuu-language-learning-app-stack-social-review)).
- **For us:** Busuu's goal-and-date plan is close to ours. Its human correction of free writing is what Claude grading can replace, instantly.

#### Clozemaster
- **Core:** Fill-in-the-blank sentences, mostly from Tatoeba. The blank is the least common word in the sentence that is still in the language's top 10,000 words ([Clozemaster FAQ](https://www.clozemaster.com/faq)).
- **Review:** Fixed intervals of 1, 10, 30, and 180 days (25%, 50%, 75%, 100% mastered). A wrong answer resets to 0% (FAQ). Users struggle with review pile-up and turn 100% sentences off ([Clozemaster forum](https://forum.clozemaster.com/t/the-goldilocks-level-for-reviews-per-10-sentences/49767)).
- **Weaknesses:** Busy, confusing dashboard; uneven sentence quality from open data ([Multilingual Mastery](https://multilingualmastery.com/clozemaster-review)).
- **For us:** The "rarest common word" rule is a good, simple way to choose cloze targets from imported text. A full reset on one miss is too harsh.

#### LingQ
- **Core:** Import any text, audio, or video and read it as a lesson ([Lingtuitive guide](https://lingtuitive.com/blog/how-to-read-books-with-lingq-guide)).
- **Word states:** Blue = new, yellow = learning (a "LingQ" you saved with a meaning), white = known. Turning a page marks the remaining blue words as known. A short review of the page's yellow words appears when you move on ([LingQ forum](https://forum.lingq.com/t/how-exactly-does-the-known-words-count-work/27254), [Steve Kaufmann video](https://www.youtube.com/watch?v=uLs7nC6gYP0)).
- **Progress:** A known-words count is the main metric.
- **Weaknesses:** The "turn the page = known" rule inflates counts and confuses users (forum threads above). Usability is often criticised (Multilingual Mastery, above).
- **For us:** The three-state colour scheme in a reader is a clear way to show vocabulary state on the learner's own material.

#### Anki (FSRS)
- **Core:** User-made flashcards, self-graded with Again, Hard, Good, Easy.
- **FSRS:** "Desired retention" is the key setting: the share of cards recalled when due. Default 90%. Above 90% the workload grows fast, and above 97% it can be overwhelming. A tool computes a recommended minimum ([Anki manual](https://docs.ankiweb.net/manual/deck-options)). Hard is a pass, not a fail; pressing Hard when you forgot breaks the model. Keep learning steps minimal (same source, [FSRS tutorial](https://github.com/open-spaced-repetition/fsrs4anki/blob/main/docs/tutorial.md)).
- **Weaknesses:** Steep setup, and review backlogs after breaks (commonly reported, unverified here).
- **For us:** Expose one number, desired retention, and nothing else. Because our app grades, the learner never has to self-rate, which removes the "Hard vs Again" misuse problem.

### Material-to-study

#### NotebookLM
- **Core:** Add sources (PDF, websites, YouTube, Markdown and more) to a notebook, then chat with them, or generate study guides, mind maps, audio overviews, flashcards, and quizzes ([Google blog](https://blog.google/innovation-and-ai/models-and-research/google-labs/notebooklm-student-features)). A notebook takes up to 50 sources (unverified, from a [video description](https://www.youtube.com/watch?v=MCT3wHjrQY0)).
- **Exercises:** Choose the number of cards and the difficulty. "Explain" gives a detailed answer with citations to the source ([CNET](https://www.cnet.com/tech/services-and-software/notebooklm-can-now-make-flashcards-and-quizzes-to-help-you-study), Google blog).
- **Learning Guide:** A chat mode that asks open-ended questions and breaks problems into steps instead of answering (Google blog).
- **Weaknesses:** No learner model, no scheduling, no handwriting. It generates material but does not plan practice.
- **For us:** Citations back to the source page are the trust feature to copy.

#### Quizlet (Learn mode, Q-Chat)
- **Learn:** Turns a flashcard set into adaptive rounds of multiple choice, true/false, and written questions, using past study to focus on hard items ([Quizlet](https://quizlet.com/features/learn)). It dates from 2017.
- **Q-Chat:** An AI tutor launched in 2023 and discontinued in June 2025 ([Quizlet blog](https://quizlet.com/blog/meet-q-chat)). No public reason was given ([Quizgecko](https://quizgecko.com/blog/best-q-chat-alternative)).
- **Weaknesses:** Learn rounds are limited on lower tiers ([Nibble](https://nibble-app.com/blog/is-quizlet-worth-it)).
- **For us:** Mixing recognition (multiple choice) with production (written) in one round is useful early in a skill.

#### StudyFetch
- **Core:** Upload slides, PDFs, videos, or record a lecture. It builds notes, flashcards, quizzes, and practice tests, and an AI tutor (Spark.E) answers from your files ([Dupple](https://dupple.com/reviews/study-fetch), [studyfetch.com](https://www.studyfetch.com)).
- **Weaknesses:** Output depends on clean, text-forward input ([Ask Maeve](https://www.ask-maeve.com/blog/study-fetch-reviews)); billing complaints; wrong answers from the tutor at times ([review video](https://www.youtube.com/watch?v=xWqffyPuY8Y)). A Trustpilot reviewer complained it wanted 800 questions for a small quiz ([Trustpilot](https://www.trustpilot.com/review/studyfetch.com)).
- **For us:** Size the exercise volume to the goal date, not to the size of the dump.

#### Knowt
- **Core:** Free AI flashcards from PDFs, slides, video, and audio, with Learn, practice test, match, and spaced repetition modes; Quizlet import ([knowt.com](https://knowt.com), [Taskade](https://www.taskade.com/blog/ai-flashcard-makers)).
- **Weakness:** A competitor says its Learn mode does not feed the spaced-repetition schedule (competitor claim, unverified: [FlashcardBuddy](https://flashcardbuddy.com/knowt-alternative)).
- **For us:** Every practice mode should update the same learner model.

#### Google Learn Your Way
- **Core:** A Google Labs experiment. Choose a grade level and interests, upload a textbook PDF, and get re-levelled text with examples swapped for your interests, plus section quizzes, narrated slides, audio lessons, and mind maps ([Google Research](https://research.google/blog/learn-your-way-reimagining-textbooks-with-generative-ai), [Google blog](https://blog.google/products-and-platforms/products/education/learn-your-way)).
- **Feedback:** Quizzes send learners back to the content areas they struggled with (Google Research).
- **Evidence:** A 60-student study reported an 11-point gain on a retention test 3-5 days later (secondary source: [BinaryVerse](https://binaryverseai.com/ai-textbook-learn-your-way-study); not checked against the paper).
- **For us:** Re-levelling dumped material to the learner's level and swapping in personal examples is cheap with Claude and worth trying for English reading.

## 4. Implications for our app

**Onboarding from dumped material**
- After extraction, show the skill graph as an editable list before the plan exists: skill name, prerequisites, source page. Let the owner merge, rename, or delete. (NotebookLM citations, Squirrel AI graph)
- Report what failed: image-only pages, pages with no text, too little material. Set a minimum size, as Notability does (250 words).
- Run a short adaptive diagnostic over the extracted skills, with no right/wrong feedback during it and an "I don't know" button. ALEKS uses 20-30 questions. For one adult, start smaller and let BKT refine. (ALEKS, Math Academy)

**Answer canvas layout**
- Problem pinned at the top. Lined canvas below, one step per line. `PKCanvasView` with `drawingPolicy = .pencilOnly` so the palm and finger never draw, and fingers scroll ([PencilKit policies](https://tessl.io/registry/dpearson2699/swift-ios-skills/3.7.0/files/skills/pencilkit/SKILL.md)).
- Scratch-out to erase. Keep wrong lines visible. The learner may write the fix on the next line, and the grader reads the latest attempt. (MyScript, Goodnotes)
- Grade on an explicit Check button, not while writing. (MyScript on-demand mode)

**Recognition display**
- On Check, show the reading of each line in small type next to it. Mark unreadable lines in red and ambiguous symbols in blue. Tap to fix by rewriting or picking a character. Do not grade a line the learner has not confirmed when confidence is low. (Apple Math Notes, Goodnotes, MyScript)
- Never count a misread as a learner error in BKT.

**Feedback card**
- Immediate. Name the first wrong line and say what is wrong with it in one or two sentences. Then stop. (Mathspace, Goodnotes "spellcheck for math")
- Judge each step for validity, not for matching one reference method. (Mathspace complaint)
- For English, show a corrected or more natural version next to the learner's, and explain with the learner's native language in mind (Vietnamese speakers and articles, tense, plurals). (Speak, Duolingo Explain My Answer)
- Neutral tone. No "Oops". Short praise on a correct answer, longer only at milestones.

**Hint ladder**
- Before an attempt: one nudge only. (Khanmigo)
- After a wrong answer: offer help without being asked. Levels: (1) point to the wrong line, (2) a hint question, (3) the next correct step, (4) full worked solution. (Goodnotes, Khanmigo, ALEKS)
- Each level used lowers the BKT update for that answer. A correct redo after help counts, but less. (ALEKS double credit, Khan's planned redo credit)
- After several misses on one skill, switch to a worked example, then to a prerequisite skill. (ALEKS, Squirrel AI)

**Exercise selection and session length**
- Pick exercises with predicted success near 80%, within our 70-85% band. (Duolingo Birdbrain)
- Session of about 10-20 minutes: due reviews first, then new material, interleaved across skills; mixed quizzes without hints now and then. (Brilliant, Math Academy, Khan Mastery Challenges)
- Give partial review credit to prerequisites when a higher skill is practised. (Math Academy FIRe)
- After a long break, run a short re-check instead of piling up overdue reviews. (Math Academy, Clozemaster and Anki backlogs)

**Mastery display**
- Three visible states per skill: learning, learned (BKT above threshold), retained (passed a spaced check). (ALEKS, Khan)
- A small points-style bar in the exercise header that shows progress toward "learned". (ALEKS)
- When a review fails, mark the skill "needs review" and queue it. Do not show a falling score. (IXL and ALEKS complaints)

**Home screen**
- One primary action: "Today's session, about N minutes", split by subject. Below it, pace against the goal date (ahead, on track, behind) and a re-plan prompt when behind. (Busuu plan, our pacing model)
- The plan as a simple path of upcoming skills, with the option to jump to any open skill. (Duolingo path, minus its rigidity)
- Streak with built-in rest days. No hearts, energy, or other limits on practice. (Duolingo)

**Progress view**
- The skill graph as a map coloured by state, grouped by source chapter. (ALEKS pie, Squirrel AI red-to-green)
- After each session: skills that moved up or down. (Khan Academy)
- For English, a vocabulary count by state (new, learning, known) drawn from the learner's own material. (LingQ)

**Language-specific exercises**
- Cloze sentences from the dumped text, blanking the rarest common word. (Clozemaster)
- A reader view of the material with word-state colours and tap-to-save. (LingQ)
- Re-level a hard passage to the learner's level as an optional step. (Learn Your Way)
- Speaking and pronunciation: later, and be careful with accent bias. (Speak, ELSA)

**Things to avoid**
- Answer-first flows during practice. (Photomath, Gauth)
- One-method grading and strict answer formats. (Mathspace, ALEKS)
- Big score drops near mastery and full resets on one miss. (IXL, Clozemaster)
- Generating more exercises than the goal needs. (StudyFetch complaint)
- Practice modes that do not update the learner model. (Knowt, per competitor claim)
