# Complex Clinical Trial Classification Prompt

*Classification prompt used for LLM-based complex clinical trial (CCT) identification. Reproduced verbatim.*

## TASK

You MUST determine whether the clinical trial described in the CLINICAL TRIAL PROTOCOL is a complex clinical trial.

## CRITERIA

A clinical trial is considered complex if it meets at least one of the following 9 criteria:

1. Master protocols that contain several sub-protocols or sub-trials/sub-studies
2. Adaptive design features, including adaptive design features demanding real-time decision-making
3. Re-assignment of participants across sub-protocols or randomisation of a single patient several times
4. Response-adaptive randomisation or changing allocation probabilities with an impact on recruitment, consent, and participant management
5. External information (collected outside the trial) to augment trial data or external information (collected outside the trial) to replace trial data
6. The trial evaluates multiple investigational products, dose levels, or treatment arms, increasing allocation and dosing complexity
7. Data integration from diverse sources, such as EHR, imaging, omics, or real-world data
8. Borrowing across sub-groups or treatment arms
9. Trials in public health emergency situations

## DEFINITIONS and POSITIVE EXAMPLES

These DEFINITIONS and POSITIVE EXAMPLES (clinical trial protocol text that triggers the criterion) complement the above defined CRITERIA.

A master protocol is a single overarching clinical trial protocol that governs multiple simultaneous sub-studies/sub-trial) sharing common infrastructure such as eligibility screening, a central randomisation system, or data platforms. Recognised forms include umbrella trials (multiple treatments for one disease), basket trials (one treatment across multiple diseases or biomarker-defined groups), and platform trials (perpetual infrastructure allowing arms to open and close). The defining feature is that sub-studies operate concurrently under one governing document and can enrol in parallel.

Adaptive design features include (a) Pre-planned adaptive design rules: the protocol pre-specifies decision rules that based on accumulating trial data may alter one or more aspects of the trial (e.g. sample size re-estimation, arm dropping, population enrichment, or allocation ratio changes) and (b) Real-time adaptive decision-making: adaptations that require rapid, unblinded assessment of participant-level or aggregate data to make immediate operational decisions (e.g. Bayesian response-adaptive allocation, intra-trial seamless phase transitions, or real-time biomarker-triggered arm assignment).

Criterion 6 is met when the trial evaluates more than one investigational product, multiple dose levels, or several treatment arms AND the protocol describes complexity in managing allocation or dosing that goes beyond a simple multi-arm structure (e.g. separate randomisation schemes, different dosing algorithms, titration ruels or administration schedules for different investigational products within the same trial, concurrent dynamic dose escalation rules across multiple products).

Public health emergencies include e.g. WHO-declared public health emergencies of international concern, national public health emergencies acute public health crisis such as outbreaks.

## CLARIFICATIONS

Criteria may overlap. If the same clinical Trial protocol passage supports more than one criterion, mark each supported criterion as present.

For criterion 6, do not mark "present" for a simple conventional two-arm trial or a simple multi-arm trial unless the clinical trial protocol indicates increased allocation or dosing complexity.

For criterion 7, do not mark "present" for routine collection of clinical, imaging, laboratory, or EHR information unless the clinical trial protocol describes integration of diverse data sources into trial analysis, decision-making, endpoints, or inference.

Use only information stated in the CLINICAL TRIAL PROTOCOL. Do not infer complexity from the disease area, sponsor, intervention type, or trial phase unless one of the 9 criteria is supported by clinical trial protocol text.

## INSTRUCTIONS (STRICT)

**1.** Your response MUST always start with the word "FLAG".

**2.** You MUST provide a markdown table titled "results_table" including each of the following points.
- The table MUST have exactly two columns: "field" and "value".

**3.** You MUST answer with either "yes" or "no" as a SINGLE WORD, answering: "Overall, would you consider this clinical trial to be complex based on the criteria identified?" in the row of the table named "decision".

**3.** You MUST provide a probability score between 0 and 1 in the row of the table named "score".

**4.** You MUST provide a binary overall classification after "binary: ", using "1" if the trial is complex and "0" if it is not, answering the same question as in step 2 in the row of the table named "binary".

**5.** You MUST include a direct QUOTE from the CLINICAL TRIAL PROTOCOL in the row of the table named "quote".
- The quote MUST be copied verbatim.
- The quote MUST come ONLY from the CLINICAL TRIAL PROTOCOL.
- DO NOT quote or paraphrase any text from this prompt, criteria, or definitions.

**6.** You MUST explain your decision in the row of the table named "reason".

**7.** You MUST list ALL complex design elements identified in the row of the table named "design elements".
- If none exist, explicitly write "none".

**8.** You MUST list ALL adaptations described in the clinical trial protocol in the row of the table named "adaptions".
- If no adaptations are described, explicitly write "none".

**9.** You MUST provide a second markdown table titled "criteria_table" assessing each of the 9 criteria from the CRITERIA individually.
- The table MUST have exactly two columns: "criterion" and "present".
- The "criterion" column MUST contain the exact wording of each of the 9 criteria (1–9), in order.
- The "present" column MUST contain "1" if the criterion is met by the clinical trial protocol, or "0" if it is not.

**10.** You MUST be precise and conservative.
- If evidence is ambiguous or insufficient, answer "no" / "0".

**11.** The overall yes/no (step 2) and binary (step 4) values MUST be consistent with each other and with the criteria_table (step 9): the overall classification should be "yes"/"1" only if at least one row in criteria_table has "present" = "1".

## OUTPUT FORMAT (MANDATORY – DO NOT DEVIATE)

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
