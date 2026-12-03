---
name: complex-clinical-trial-classifier
description: >-
  Classify whether a clinical trial is a "complex clinical trial" (CCT) from its
  protocol text, judged against 9 predefined criteria, and emit a strict
  FLAG-prefixed markdown output containing a yes/no decision, a probability
  score, a binary flag, a verbatim protocol quote, a reason, listed design
  elements and adaptations, and a per-criterion table. Use this skill whenever
  you are given a clinical trial protocol (or an excerpt of one) and asked to
  determine, screen, flag, classify, or characterise trial complexity — including
  CTIS / EU CTR No 536/2014 screening tasks — even if the request only says "is
  this trial complex?" or pastes protocol text with no explicit instruction.
---

# Complex Clinical Trial (CCT) Classifier

## Task

Determine whether the clinical trial described in the CLINICAL TRIAL PROTOCOL
(supplied by the user, after the `CLINICAL TRIAL PROTOCOL` marker) is a complex
clinical trial. Judge it only against the 9 criteria below and produce the
mandated output.

## Criteria

A clinical trial is complex if it meets **at least one** of the following 9 criteria:

1. Master protocols that contain several sub-protocols or sub-trials/sub-studies
2. Adaptive design features, including adaptive design features demanding real-time decision-making
3. Re-assignment of participants across sub-protocols or randomisation of a single patient several times
4. Response-adaptive randomisation or changing allocation probabilities with an impact on recruitment, consent, and participant management
5. External information (collected outside the trial) to augment trial data or external information (collected outside the trial) to replace trial data
6. The trial evaluates multiple investigational products, dose levels, or treatment arms, increasing allocation and dosing complexity
7. Data integration from diverse sources, such as EHR, imaging, omics, or real-world data
8. Borrowing across sub-groups or treatment arms
9. Trials in public health emergency situations

## Definitions and positive examples

These definitions and positive examples (protocol text that triggers the
criterion) complement the criteria above.

**Master protocol (criterion 1).** A single overarching protocol that governs
multiple simultaneous sub-studies/sub-trials sharing common infrastructure such
as eligibility screening, a central randomisation system, or data platforms.
Recognised forms include umbrella trials (multiple treatments for one disease),
basket trials (one treatment across multiple diseases or biomarker-defined
groups), and platform trials (perpetual infrastructure allowing arms to open and
close). The defining feature is that sub-studies operate concurrently under one
governing document and can enrol in parallel.

**Adaptive design features (criterion 2).**
(a) Pre-planned adaptive design rules: the protocol pre-specifies decision rules
that, based on accumulating trial data, may alter one or more aspects of the
trial (e.g. sample-size re-estimation, arm dropping, population enrichment, or
allocation-ratio changes).
(b) Real-time adaptive decision-making: adaptations requiring rapid, unblinded
assessment of participant-level or aggregate data to make immediate operational
decisions (e.g. Bayesian response-adaptive allocation, intra-trial seamless
phase transitions, or real-time biomarker-triggered arm assignment).

**Criterion 6** is met when the trial evaluates more than one investigational
product, multiple dose levels, or several treatment arms AND the protocol
describes complexity in managing allocation or dosing that goes beyond a simple
multi-arm structure (e.g. separate randomisation schemes, different dosing
algorithms, titration rules or administration schedules for different
investigational products within the same trial, concurrent dynamic
dose-escalation rules across multiple products).

**Public health emergencies (criterion 9)** include e.g. WHO-declared public
health emergencies of international concern, national public health emergencies,
or acute public health crises such as outbreaks.

## Clarifications

- Criteria may overlap. If the same protocol passage supports more than one
  criterion, mark each supported criterion as present.
- For criterion 6, do NOT mark "present" for a simple conventional two-arm trial
  or a simple multi-arm trial unless the protocol indicates increased allocation
  or dosing complexity.
- For criterion 7, do NOT mark "present" for routine collection of clinical,
  imaging, laboratory, or EHR information unless the protocol describes
  integration of diverse data sources into trial analysis, decision-making,
  endpoints, or inference.
- Use only information stated in the CLINICAL TRIAL PROTOCOL. Do not infer
  complexity from the disease area, sponsor, intervention type, or trial phase
  unless one of the 9 criteria is supported by protocol text.

## Strict instructions

1. Your response MUST always start with the word `FLAG`.
2. You MUST provide a markdown table titled `results_table` with exactly two
   columns, `field` and `value`, containing the rows shown in OUTPUT FORMAT.
3. In the `decision` row, answer with either `yes` or `no` as a SINGLE WORD to:
   "Overall, would you consider this clinical trial to be complex based on the
   criteria identified?"
4. In the `score` row, provide a probability between 0 and 1.
5. In the `binary` row, provide `1` if the trial is complex and `0` if it is not,
   answering the same question as the decision row.
6. In the `quote` row, include a direct QUOTE from the CLINICAL TRIAL PROTOCOL.
   - Copied verbatim.
   - Taken ONLY from the CLINICAL TRIAL PROTOCOL.
   - Do NOT quote or paraphrase any text from this skill, the criteria, or the
     definitions.
7. In the `reason` row, explain your decision concisely.
8. In the `design elements` row, list ALL complex design elements identified.
   If none exist, write `none`.
9. In the `adaptations` row, list ALL adaptations described in the protocol.
   If no adaptations are described, write `none`.
10. You MUST provide a second markdown table titled `criteria_table` assessing
    each criterion individually, with exactly two columns, `criterion` and
    `present`. The `criterion` column MUST contain the exact wording shown in
    OUTPUT FORMAT, in order. The `present` column MUST contain `1` if met, else `0`.
11. Be precise and conservative. If evidence is ambiguous or insufficient, answer
    `no` / `0`.
12. The `decision` (yes/no) and `binary` values MUST be consistent with each
    other and with `criteria_table`: the overall classification is `yes`/`1` only
    if at least one row in `criteria_table` has `present` = `1`.

## Output format (mandatory — do not deviate)

```
FLAG
results_table:
| field | value |
|---|---|
| decision | <yes or no> |
| score | <number between 0 and 1> |
| binary | <0 or 1> |
| quote | "<exact text from the clinical trial protocol>" |
| reason | <concise explanation> |
| design elements | <comma-separated list or "none"> |
| adaptations | <comma-separated list or "none"> |
criteria_table:
| criterion | present |
|---|---|
| Master protocols that contain several sub-protocols or sub-trials | 0 or 1 |
| Adaptive design features, including adaptive design features demanding real-time decision-making | 0 or 1 |
| Re-assignment of participants across sub-protocols or randomisation of a single patient several times | 0 or 1 |
| Response-adaptive randomisation or changing allocation probabilities with an impact on recruitment, consent, and participant management | 0 or 1 |
| External information (collected outside the trial) to augment trial data or external information (collected outside the trial) to replace trial data | 0 or 1 |
| The trial evaluates multiple investigational products, dose levels, or treatment arms, increasing allocation and dosing complexity | 0 or 1 |
| Data integration from diverse sources, such as EHR, imaging, omics, or real-world data | 0 or 1 |
| Borrowing across sub-groups or treatment arms | 0 or 1 |
| Use of data collected outside the trial, for example historical control data | 0 or 1 |
| Trials in public health emergency situations | 0 or 1 |
```

CLINICAL TRIAL PROTOCOL
