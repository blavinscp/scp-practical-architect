# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Purpose

This repo is the **SCP Technical Architect Practical Exam** — a timed, hands-on Salesforce integration-architecture exercise for candidates. Unlike the developer practical exam (`scp-practical-dev`), this one is **not** a bug-hunt. The candidate is given a scenario (Provider Onboarding & Verification), a minimally-scaffolded scratch org, and one hour (including the interviewer walkthrough) to:

1. Design an integration architecture for a 3-leg flow (sync NPPES validation → async PSV verification → platform event fan-out)
2. Implement ONE vertical slice of their choice in the org
3. Walk the interviewer through the design and field probing questions

Reference solution, scoring rubric, test-data cheat sheet, and probing questions bank all live in `ARCHITECT_INTERVIEWER_NOTES.md` (**gitignored** — see below). **Do not leak that file's contents into README, commits, or responses visible to a candidate.** When asked to "fix" or "solve" the exam, treat it as implementing against the interviewer notes unless the user says otherwise.

## Commands

```bash
# Scratch org setup (creates org, installs OmniStudio managed pkg, deploys source, assigns permset, smoke-tests mocks, opens browser)
./scripts/setup.sh [alias]              # default alias: architect-exam
                                        # ~8-12 min — OmniStudio managed pkg install is slow

# Teardown
./scripts/teardown.sh [alias]           # default alias: architect-exam

# Smoke-test the mock services manually
sf apex run --file scripts/apex/smoke-mocks.apex

# Deploy / retrieve source
sf project deploy start
sf project retrieve start

# Format
npm run prettier
npm run prettier:verify
```

## Architecture notes

- **SFDX source format**, API 66.0, single package directory (`force-app/`). Scratch-org definition is `config/project-scratch-def.json` (mirrors the dev-exam feature list).
- **OmniStudio managed package** must be installed — the package ID is pinned in `scripts/setup.sh` as `OMNISTUDIO_PKG_ID`. If the install fails, refresh the pinned ID from a known-good reference org (e.g. `corehc-dev`) via `sf package installed list --target-org corehc-dev`.
- **Scaffolding is intentionally minimal.** The candidate gets `Provider__c` + fields, the `Architect_Exam` permset, and two mock Apex services (`MockNppesService`, `MockPsvService`). They build all orchestration themselves: OmniScripts, Integration Procedures, DataRaptors, Flows, triggers, platform events. Do NOT add pre-built OmniStudio artifacts or flows — that removes signal from the exam.
- **Mock services have hidden test data.** `MockNppesService.lookup(npi)` returns NOT_FOUND for NPIs ending `0000` and throws `CalloutException` for NPIs ending `9999`. These patterns are documented **only** in `ARCHITECT_INTERVIEWER_NOTES.md` — do not mention them in `README.md` or any candidate-facing output.
- **Pseudocode is acceptable for candidates.** The README allows the candidate's implementation slice to be pseudocode for OmniStudio pieces if they're more comfortable in Apex/Flow. This is a deliberate decision to broaden the candidate pool — do not "fix" the README to require OmniStudio.

## Gitignore divergence from dev-exam repo

The dev-exam repo (`scp-practical-dev`) leaves `INTERVIEWER_NOTES.md` **commented out** in its `.gitignore` (line 49 — file is untracked but not ignored). **This repo diverges intentionally**: `ARCHITECT_INTERVIEWER_NOTES.md` is an **active** gitignore entry so it can never be accidentally committed. Do not "normalize" this divergence by commenting out the entry or removing it to match the dev-exam repo.

## Working in this repo

- When editing scaffolding, default to preserving the exact shapes the mocks and rubric expect. The mock Apex signatures (`MockNppesService.lookup(String)`, `MockPsvService.submit(Id)`, `MockPsvService.simulateCallback(String, Boolean, String)`) are load-bearing — the rubric assumes candidates build against them.
- If you're asked to add an exam artifact (OmniScript, flow, etc.) as "already done" for the candidate, push back — minimal scaffolding is a deliberate design choice.
- If the OmniStudio package ID goes stale and you need to refresh it, only update `OMNISTUDIO_PKG_ID` in `scripts/setup.sh` — do not change any other setup step.
