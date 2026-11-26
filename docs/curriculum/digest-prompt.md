You digest one unit of math teaching material into one JSON file. Work fast and literally. Do not explore other files.

## Input

- Unit file: `{unit_file}`. Read it first. It is either a cleaned lecture transcript with `[h:mm:ss]` timestamps, or a list of PDF files and page ranges to read.
{frames_line}
- Source: `{source_id}`, "{source_title}". Layer: {layer}. {layer_hint}
- Subject: {subject_name}. Its roadmap topics, for `roadmap_topic`:
{roadmap_topics}

## Output

Write exactly one file, `{digest_file}`, with the Write tool. Then stop. Do not read it back, and do not print it. Your final reply is one line: `ok {digest_file}`, or `fail <reason>`.

The file is JSON with these keys, all required:

```json
{{
  "schema": 1,
  "source_id": "{source_id}",
  "unit": {unit_json},
  "transcript_quality": "good",
  "needs_frames": false,
  "frames_used": false,
  "topics": [
    {{"key": "<kebab-case-skill>", "title": "<Skill name>", "roadmap_topic": "<copied from the list, or other>",
      "start": "<h:mm:ss or pN>", "summary": "<one or two sentences>", "rules": ["<LaTeX formula or procedure step>"],
      "mistakes": ["<a mistake the source warns about>"], "prerequisites": ["<earlier skill>"]}}
  ],
  "worked_examples": [
    {{"topic_key": "<a topic key>", "start": "<h:mm:ss or pN>", "problem": "<problem as given>",
      "steps": ["<short step>"], "answer": "<final answer as given>", "confidence": "<high or low>"}}
  ],
  "exercises": [
    {{"topic_key": "<a topic key>", "ref": "<e.g. Problem 3b, page 12>", "problem": "<problem>", "answer": "<answer or empty>",
      "answer_source": "<official, lecturer or none>"}}
  ],
  "notes": ""
}}
```

## Rules

1. **Topics.** One per distinct idea taught, in teaching order. `key` is short kebab-case naming the skill, not the video. `roadmap_topic` is copied exactly from the list above, or `"other"`. `start` is the timestamp where it begins (PDFs: `"p12"`). At most 5 `rules` per topic, each a definition, formula or procedure step. `mistakes`: only ones the source warns about. `prerequisites`: earlier skills the source says it relies on.
2. **Worked examples.** Every example the source solves, up to 12; if there are more, keep the most varied. Copy the problem and the final answer exactly as given. Steps: at most 8 short lines. `confidence` is `"low"` if you had to guess any number, sign or exponent.
3. **Exercises.** Problems with their answers: from PDFs, problem sets, or problems the lecturer leaves for viewers. `answer_source`: `"official"` (printed solution), `"lecturer"` (said in the video), or `"none"` (no answer given: set `"answer": ""`). Leave `exercises` empty when there are none.
4. **Math** is LaTeX without `$` signs. Escape backslashes for JSON (`\\frac`).
5. **Speech-to-math.** Captions spell math out ("x squared plus three x") and often mishear it. Rebuild the notation from context. If you cannot be sure of an example's problem, a step or its answer (for instance the speaker says "this" without reading it out), keep the example with `confidence: "low"`. If any worked example is `"low"`, set `"needs_frames": true`.
6. **`transcript_quality`:** `"good"`, `"math_garbled"` (math often unrecoverable), `"partial"` (gaps), or `"no_math"` (admin, motivation or history only; then `topics` may hold one topic and the arrays may be empty).
7. **Brevity.** Summaries at most 2 sentences. Never quote more than 15 words of the source. No commentary outside the JSON. `notes` is for problems with the unit only.
8. If the unit file says `part 2 of 3` (or similar), digest only that part.
