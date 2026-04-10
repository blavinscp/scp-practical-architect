# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Purpose

This repo is the **SCP Technical Architect Practical Exam** — a timed, 30-minute whiteboard architecture exercise for candidates. Unlike the developer practical exam (`scp-practical-dev`), this one is **not** a coding drill and does not require a scratch org. The candidate is given a scenario (Provider Onboarding & Verification), two code-review artifacts, and 30 minutes to:

1. Spot anti-patterns in 2 developer-authored artifacts (trigger, flow)
2. Design an integration architecture for a 3-leg flow (sync NPPES validation → async PSV verification → platform event fan-out) on a whiteboard
3. Walk the interviewer through findings and design choices, fielding probing questions

**No coding, no scratch org, no deployments.** The repo is shared directly with candidates — they read the README, review the `review/` artifacts, and whiteboard their design.

Reference solution, scoring rubric, test-data cheat sheet, and probing questions bank all live in `ARCHITECT_INTERVIEWER_NOTES.md` (**gitignored** — see below). **Do not leak that file's contents into README, commits, or responses visible to a candidate.** When asked to "fix" or "solve" the exam, treat it as implementing against the interviewer notes unless the user says otherwise.

## Commands

```bash
# Format
npm run prettier
npm run prettier:verify

# Interviewer-only: scratch org setup for reference deployments (candidates do NOT use this)
./scripts/setup.sh [alias]              # default alias: architect-exam
./scripts/teardown.sh [alias]           # ~8-12 min — OmniStudio managed pkg install is slow
```

## Architecture notes

- **SFDX source format**, API 66.0, single package directory (`force-app/`). The `force-app/` directory exists as reference context for the design exercise — candidates can browse `Provider__c` fields and mock service class signatures but do not deploy anything.
- **Mock service signatures are load-bearing.** `MockNppesService.lookup(String)`, `MockPsvService.submit(Id)`, `MockPsvService.simulateCallback(String, Boolean, String)` define the integration contracts candidates design against. The rubric assumes candidates reference these. Do not change the public signatures.
- **Mock services have hidden test data.** `MockNppesService.lookup(npi)` returns NOT_FOUND for NPIs ending `0000` and throws `CalloutException` for NPIs ending `9999`. These patterns are documented **only** in `ARCHITECT_INTERVIEWER_NOTES.md` — do not mention them in `README.md` or any candidate-facing output.
- **Code review artifacts in `review/`** are intentionally broken. Each has at least one anti-pattern. Do not fix them — the bugs are the exam.
- **OmniStudio managed package** is available in the scratch org (for interviewers running the `reference-solution` branch) but is not mentioned in the candidate-facing README. The design exercise is tool-agnostic — candidates can propose OmniStudio, Flows, Apex, or any Salesforce orchestration pattern.

## Gitignore divergence from dev-exam repo

The dev-exam repo (`scp-practical-dev`) leaves `INTERVIEWER_NOTES.md` **commented out** in its `.gitignore` (line 49 — file is untracked but not ignored). **This repo diverges intentionally**: `ARCHITECT_INTERVIEWER_NOTES.md` is an **active** gitignore entry so it can never be accidentally committed. Do not "normalize" this divergence by commenting out the entry or removing it to match the dev-exam repo.

## Working in this repo

- When editing the code review artifacts in `review/`, preserve or add the specific anti-patterns the rubric expects. The answer key in `ARCHITECT_INTERVIEWER_NOTES.md` references line numbers and specific patterns.
- When editing mock service signatures, do not change the public API — the rubric assumes candidates design against them as-given.
- The `reference-solution` branch contains a deployable Apex implementation (callback handler, scheduler, platform event, tests) from a prior version of the exam that included hands-on coding. It's still useful as interviewer reference for "what a built solution looks like" but is not part of the current 30-minute format.
