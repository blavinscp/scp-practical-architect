# Plan: SCP Technical Architect Practical Exam (new repo)

## Context

SCP Health is hiring a Salesforce Technical Architect. The existing developer practical exam at `/Users/brian_lavin/projects/scp-practical-dev` tests Apex/Flow/LWC bug-fixing and isn't the right instrument for an architect. We need a parallel exercise that exposes **systems and integration design** thinking, with enough hands-on to probe implementation fluency.

**Goal:** stand up a new, self-contained repo at `/Users/brian_lavin/projects/scp-practical-architect` that provisions a scratch org (OmniStudio managed pkg installed), ships minimal scaffolding (data model + mock external services), and gives the candidate a scenario where they must design an integration architecture and implement one vertical slice of it within a **1-hour session that includes the interviewer walkthrough**.

Key constraints already decided with the user:
- Completely separate repo (not a second pkg dir in dev-exam repo)
- Minimal scaffolding — no OmniStudio artifacts pre-built; candidate builds all orchestration
- OmniStudio hands-on assumed, **but pseudocode fallback explicitly allowed** in README (broadens candidate pool; slice can be Apex+Flow instead of IPs/OmniScript)
- `ARCHITECT_INTERVIEWER_NOTES.md` is **explicitly gitignored** (diverges from dev-exam convention, which leaves its notes file untracked)
- 1 hour is **total** — includes the walkthrough — so hands-on is ~40 min

---

## Scenario: Provider Onboarding & Verification

A new clinician (or credentialing clerk) submits credentials via a guided intake. The system must:

1. **Intake** — Capture full name, NPI, primary state license #, specialty, primary practice location (OmniScript or equivalent).
2. **Sync leg** — Validate NPI via a mocked NPPES lookup (in-org Apex `MockNppesService`). Some NPIs fail; some throw.
3. **Async leg** — Submit to a mocked Primary Source Verification service (`MockPsvService.submit`) that returns a job ID immediately. The real service would return PASS/FAIL later. Candidate decides how Salesforce receives the async result (inbound REST callback, scheduled poller, platform event from a listener, etc.).
4. **Fan-out** — On PASS, transition the `Provider__c` to `Verified` and publish a **`Provider_Onboarded__e`** platform event (candidate must design and create this event).

Candidate produces, within the hour:
- Architecture diagram (any medium — whiteboard, Excalidraw, ASCII)
- Short decision log (bullet list, not a full doc)
- **One vertical slice** implemented in the scratch org (their choice: the sync NPPES integration, the OmniScript, the callback handler, the platform event publisher). Pseudocode is acceptable for pieces the candidate can't build in OmniStudio.
- Verbal walkthrough + probe answers (in the same session)

### Time budget (1 hour total)
- **0–5 min** — Read the brief, open the org
- **5–20 min** — Design (diagram + decision bullets)
- **20–40 min** — Implement one slice
- **40–60 min** — Walkthrough + probes with interviewer

---

## Repo layout

New repo at `/Users/brian_lavin/projects/scp-practical-architect`:

```
scp-practical-architect/
├── .forceignore                       # copy from dev exam
├── .gitignore                         # adds ARCHITECT_INTERVIEWER_NOTES.md explicitly
├── .prettierrc, .prettierignore       # copy from dev exam
├── sfdx-project.json                  # name: scp-practical-architect, API 66.0, single pkg dir force-app
├── package.json                       # minimal: prettier + prettier-plugin-apex + @prettier/plugin-xml only
├── CLAUDE.md                          # short — scenario purpose, "do not leak interviewer notes", diverge-from-dev-repo note
├── README.md                          # candidate-facing brief
├── ARCHITECT_INTERVIEWER_NOTES.md     # rubric + probes — gitignored
├── config/
│   └── project-scratch-def.json       # mirror dev exam feature list
├── scripts/
│   ├── setup.sh                       # create + install pkg + deploy + permset + smoke + open
│   ├── teardown.sh                    # sf org delete scratch
│   └── apex/
│       ├── smoke-mocks.apex           # interviewer sanity check run during setup
│       └── simulate-psv-callback.apex # helper the candidate may invoke during their demo
└── force-app/main/default/
    ├── objects/Provider__c/...
    ├── classes/
    │   ├── MockNppesService.cls (+ -meta.xml)
    │   ├── MockPsvService.cls (+ -meta.xml)
    │   ├── NppesResponse.cls          # DTO
    │   ├── PsvSubmitResult.cls        # DTO
    │   └── PsvCallbackPayload.cls     # DTO
    └── permissionsets/
        └── Architect_Exam.permissionset-meta.xml
```

**Scratch def:** copy the dev exam's `features` list verbatim (`HealthCloudUser`, `OmnistudioDesigner`, `OmnistudioRuntime`, `DocGenDesigner`, `BusinessRulesEngine`, etc.) — that combo is proven to deploy. No extra settings required for the managed pkg install.

**package.json:** strip to `prettier`, `prettier-plugin-apex`, `@prettier/plugin-xml`. **Do NOT** copy husky, lint-staged, eslint, sfdx-lwc-jest — architect exam has no LWC, and day-one tooling bloat slows the first `./scripts/setup.sh`.

**.gitignore divergence:** the dev repo leaves `INTERVIEWER_NOTES.md` commented out (line 49 — untracked, not ignored). The new repo must add `ARCHITECT_INTERVIEWER_NOTES.md` as an **active, uncommented** gitignore entry. Document the divergence in `CLAUDE.md` so a future Claude/engineer doesn't "fix" it to match the dev repo.

---

## Pre-built metadata inventory

### `Provider__c` custom object
| Field | Type | Notes |
|---|---|---|
| `Name` | Auto Number `PRV-{00000}` | Not Text — no naming bikeshed |
| `NPI__c` | Text(10), External ID, Unique | Architect touch |
| `License_Number__c` | Text(40) | |
| `License_State__c` | Picklist | 5 hardcoded US states to avoid scope creep |
| `Specialty__c` | Picklist | 4 values (e.g. Family Medicine, Emergency, Hospitalist, Cardiology) |
| `Status__c` | Picklist | `Draft`, `Intake_Complete`, `Verification_Pending`, `Verified`, `Rejected` — the `Verification_Pending` slot is critical; without it the candidate can't model the async gap |
| `Verification_Job_Id__c` | Text(64), External ID | Deliberate idempotency hint — callback handlers upsert by this |
| `Verified_At__c` | DateTime | |
| `Verification_Failure_Reason__c` | LongTextArea(1000) | Somewhere to land the error path without inventing fields |

### Permission set `Architect_Exam`
- CRED on `Provider__c` + all fields
- Apex class access: `MockNppesService`, `MockPsvService` (and DTOs)
- No tabs, no VF, no app — candidate uses Object Manager / URL direct

### Apex classes
- **`NppesResponse`** (DTO): `isValid` (Boolean), `fullName` (String), `primarySpecialty` (String), `enumeration` (String), `errorCode` (String)
- **`PsvSubmitResult`** (DTO): `jobId` (String), `submittedAt` (Datetime)
- **`PsvCallbackPayload`** (DTO): `jobId` (String), `status` (String: `PASS`/`FAIL`), `reason` (String), `completedAt` (Datetime)
- **`MockNppesService`** (`public with sharing`):
  - `lookup(String npi)` → `NppesResponse`
  - NPI ending `0000` → `{isValid:false, errorCode:'NOT_FOUND'}`
  - NPI ending `9999` → throws `CalloutException('Simulated transient failure')`
  - otherwise → canned PASS data
  - Test NPIs documented **only** in interviewer notes
- **`MockPsvService`** (`public with sharing`):
  - `submit(Id providerId)` → `PsvSubmitResult` — generates `jobId` like `PSV-<ULID>`, stamps `submittedAt = now()`
  - `simulateCallback(String jobId, Boolean pass, String reason)` → the hook candidates wire their callback handler to. Decouples "did they build a callback handler" from "did they build a scheduled poller."

**Explicitly NOT pre-built:** `Provider_Onboarded__e` platform event, any OmniScript/IP/DataRaptor, any Flow, any trigger, any Named Credential, any Remote Site Setting. The README tells the candidate all I/O is in-org simulated — no external endpoints.

---

## Setup script design

### Step 0 — pin the OmniStudio package ID (one-time, authoring task)

Run this against the reference org before writing `setup.sh`:
```
sf package installed list --target-org corehc-dev --json \
  | jq -r '.result[] | select(.SubscriberPackageName|test("Omni";"i"))'
```
Copy the `SubscriberPackageVersionId` (starts `04t...`). Pin it as the `OMNISTUDIO_PKG_ID` constant at the top of `scripts/setup.sh`.

### `scripts/setup.sh` flow
```
#!/usr/bin/env bash
set -euo pipefail

OMNISTUDIO_PKG_ID="04t..."          # pinned; refresh via: sf package installed list --target-org corehc-dev
ALIAS="${1:-architect-exam}"
DURATION="${2:-7}"
```

1. **Preflight** — `sf --version`, `jq --version` (optional), echo banner with est. time ("~8-12 min — OmniStudio managed package install is slow").
2. **Create scratch** — `sf org create scratch --definition-file config/project-scratch-def.json --alias "$ALIAS" --duration-days "$DURATION" --set-default --wait 10`.
3. **Install OmniStudio** — `sf package install --package "$OMNISTUDIO_PKG_ID" --target-org "$ALIAS" --wait 20 --publish-wait 20 --no-prompt --security-type AllUsers`. Wrap in `if ! ...; then` with a loud error: "If this failed, the pinned OmniStudio package ID may be stale. Re-run `sf package installed list --target-org corehc-dev` to get the current ID and update `OMNISTUDIO_PKG_ID` in this script."
4. **Deploy source** — `sf project deploy start --target-org "$ALIAS"`.
5. **Assign permset** — `sf org assign permset --name Architect_Exam --target-org "$ALIAS"` (idempotent — second run returns "already assigned").
6. **Smoke test** — `sf apex run --file scripts/apex/smoke-mocks.apex --target-org "$ALIAS"`. Smoke script asserts PASS / NOT_FOUND / CalloutException paths on `MockNppesService` and a round-trip on `MockPsvService.submit` + `simulateCallback`. Any `System.assert` failure aborts the setup with a non-zero exit.
7. **Generate password & open** — `sf org generate password`, `sf org display user`, `sf org open`.
8. **Final echo** — "Open README.md. Your scratch org alias is $ALIAS. Time budget: 1 hour including walkthrough."

Error handling: every step uses `|| { echo "STEP X FAILED: <hint>"; exit 1; }`. The install step's hint specifically points to the package ID refresh command.

---

## Candidate README outline (`README.md`)

Sections (solution-free):
1. **Role & scenario** — 6 lines. SCP Health, Provider Onboarding. ASCII diagram of the as-designed flow with a `???` over the async-return arrow (that's the interesting design question).
2. **Your deliverables** — architecture diagram (any medium), decision log bullets, ONE vertical slice implemented in the org. **Pseudocode is acceptable** for pieces you don't want to build in OmniStudio — call this out explicitly.
3. **Time budget** — 5/15/20/20 breakdown (read → design → implement → walkthrough). Reinforce: this hour includes the walkthrough.
4. **What's already built** — enumerate: `Provider__c` + fields, `Architect_Exam` permset, `MockNppesService`, `MockPsvService` (with `submit` + `simulateCallback`). Explicitly: "no platform events, no OmniScripts, no flows, no triggers — all yours."
5. **What's off-limits** — don't edit the mock classes' public signatures; don't install additional managed packages; no external endpoints (everything is in-org Apex mocks); don't modify `Provider__c` field shapes.
6. **How to run** — `./scripts/setup.sh`, then `sf org open`. Alias shown in setup output.
7. **How to demo your slice** — where to drop SOQL, how to call `MockPsvService.simulateCallback(jobId, true, null)` from anonymous Apex, how to reach `Provider__c` via Object Manager.
8. **Probing areas** — tell the candidate what you'll ask about so they can prepare: retry/idempotency, PHI handling, ordering guarantees, observability, OmniStudio structuring choices (if they used it).

**Do NOT include:** solution hints, expected patterns, the fail-NPI values, or which slice is "best."

---

## Interviewer notes outline (`ARCHITECT_INTERVIEWER_NOTES.md`, gitignored)

1. **Scoring rubric** — 6 dimensions, 1–4 scale, weighted:
   - Integration pattern selection (sync vs async vs event-driven) — 25%
   - Error handling & idempotency (callback replays, NPPES retry, duplicate jobs) — 20%
   - Data modeling & state machine coherence — 15%
   - Event-driven/fan-out design (platform event shape, consumer contract) — 15%
   - PHI/security awareness (FLS, sharing, logging NPI, audit) — 15%
   - Hands-on fluency (did the slice actually work OR was the pseudocode credible) — 10%
2. **Reference architecture** — prose description of one valid solution path: OmniScript → DataRaptor/IP wrapping `MockNppesService` → IP submits to PSV → persists `Verification_Job_Id__c` → external system POSTs to public Site REST endpoint (or pub/sub from MuleSoft) → Apex callback handler upserts by `Verification_Job_Id__c` (idempotent!) → publishes `Provider_Onboarded__e`. Also call out 2–3 equally valid alternates (scheduled poller, CDC bridge, Flow-based orchestration).
3. **Probing questions bank** grouped by area:
   - *Integration:* Why not fire-and-forget? What if PSV never calls back? How do you tell a stuck job from a slow one?
   - *Idempotency:* Same NPI submitted twice within 10s — what happens? What if the callback arrives twice? Three times?
   - *Security/PHI:* Is NPI PHI? Specialty? Where does this data get logged? Who can read `Verification_Failure_Reason__c`? How do you prove field-level audit?
   - *Event design:* What's on the platform event payload and why only those fields? Replay semantics? What if a consumer is down for an hour?
   - *Ops:* How would on-call know this is broken at 3 am? What's your SLO?
   - *OmniStudio:* Why IP vs Flow here? Where does the DataRaptor sit? How do you version an OmniScript? (Only probe if the candidate chose OmniStudio for their slice.)
4. **Common pitfalls to listen for:**
   - Treats async leg as "just call back synchronously"
   - No idempotency key (misses the `Verification_Job_Id__c` External ID hint)
   - Publishes platform event inside the callback transaction without considering rollback
   - Logs full NPI in `System.debug`
   - Builds OmniScript as a monolith with embedded Apex
   - Forgets the `Verification_Pending` state entirely
5. **Mock test data cheat sheet** — NPI patterns (`*0000` → NOT_FOUND, `*9999` → CalloutException, else → PASS), PSV job ID format, how to invoke `simulateCallback`.
6. **Walkthrough script** — interviewer's ~20-min protocol: "Walk me through your diagram" → "Show me your slice running" → "What didn't you get to and how would you finish it?" → "What would break in production first?"

---

## Verification (end-to-end proof the exam works)

Run these after first successful `./scripts/setup.sh architect-exam`:

1. **Managed pkg installed** — `sf package installed list --target-org architect-exam` shows an OmniStudio row matching the pinned version.
2. **Source deployed** — `sf project deploy report --target-org architect-exam` shows Succeeded; `Provider__c` appears in CustomObject metadata list.
3. **Permset assignable** — re-running `sf org assign permset --name Architect_Exam --target-org architect-exam` returns "already assigned" (idempotent check).
4. **Provider__c visible** — in-org Setup → Object Manager → Provider → confirm all fields present with correct types and `Status__c` has all 5 values including `Verification_Pending`.
5. **OmniStudio accessible** — App Launcher → "OmniStudio" → OmniScript Designer loads without "Check OmniStudio Managed Package" error banner.
6. **Mocks callable** — the setup script already ran `scripts/apex/smoke-mocks.apex`, which asserted: `lookup('1234567890')` → PASS; `lookup('1230000000')` → `isValid=false`; `lookup('1239999999')` → caught `CalloutException`; `submit(providerId)` → non-null `jobId`; `simulateCallback(jobId, true, null)` completes without error.
7. **Platform event absence** — `sf org list metadata --metadata-type CustomObject --target-org architect-exam | grep -i '__e$'` returns nothing (confirming `Provider_Onboarded__e` is candidate's to build).
8. **Fresh-machine test** — clone the new repo to a second worktree (or a teammate's laptop) and run `./scripts/setup.sh` from zero. This is the only real end-to-end proof.

---

## Build sequence (order matters — de-risk the unknown first)

1. **Repo skeleton** — `mkdir`, `git init`, drop in `sfdx-project.json`, `.gitignore` (with `ARCHITECT_INTERVIEWER_NOTES.md` explicitly ignored), `.forceignore`, `.prettierrc`, stripped `package.json`, stub `CLAUDE.md`.
2. **Scratch def** — `config/project-scratch-def.json` mirroring dev exam features.
3. **Pin OmniStudio package ID** — run `sf package installed list --target-org corehc-dev --json | jq ...`, capture `04t...`, leave as a TODO comment in `setup.sh`.
4. **setup.sh v1 — scratch create + pkg install only** — validate end-to-end that a scratch org can be spun up with the OmniStudio managed pkg installed. **This is the highest-risk step** (install takes 8-12 min, version drift possible). De-risk it BEFORE writing any force-app metadata. If this fails, nothing else matters.
5. **`Provider__c` object + fields** — deploy to the validated scratch, confirm in UI.
6. **DTO Apex classes** — `NppesResponse`, `PsvSubmitResult`, `PsvCallbackPayload`.
7. **Mock Apex classes** — `MockNppesService`, `MockPsvService`. Deploy + verify via anonymous Apex.
8. **Permission set** — `Architect_Exam` granting CRED on Provider__c + Apex class access.
9. **Smoke apex script** — `scripts/apex/smoke-mocks.apex` asserting all mock code paths.
10. **setup.sh v2 — full pipeline** — add deploy + permset + smoke + open steps, add error handling on every step.
11. **teardown.sh** — trivial wrapper around `sf org delete scratch`.
12. **README.md** (candidate-facing) — lock after final field list + mock behaviors, so solution-leaking details can't sneak in.
13. **ARCHITECT_INTERVIEWER_NOTES.md** — last. Add to `.gitignore` BEFORE creating the file.
14. **Fresh-machine verification pass** — run all 8 verification steps in a clean environment.

---

## Critical files

- `/Users/brian_lavin/projects/scp-practical-architect/sfdx-project.json`
- `/Users/brian_lavin/projects/scp-practical-architect/config/project-scratch-def.json`
- `/Users/brian_lavin/projects/scp-practical-architect/.gitignore` (must actively ignore `ARCHITECT_INTERVIEWER_NOTES.md`)
- `/Users/brian_lavin/projects/scp-practical-architect/scripts/setup.sh`
- `/Users/brian_lavin/projects/scp-practical-architect/scripts/apex/smoke-mocks.apex`
- `/Users/brian_lavin/projects/scp-practical-architect/force-app/main/default/objects/Provider__c/Provider__c.object-meta.xml` (plus field files)
- `/Users/brian_lavin/projects/scp-practical-architect/force-app/main/default/classes/MockNppesService.cls`
- `/Users/brian_lavin/projects/scp-practical-architect/force-app/main/default/classes/MockPsvService.cls`
- `/Users/brian_lavin/projects/scp-practical-architect/force-app/main/default/permissionsets/Architect_Exam.permissionset-meta.xml`
- `/Users/brian_lavin/projects/scp-practical-architect/README.md`
- `/Users/brian_lavin/projects/scp-practical-architect/ARCHITECT_INTERVIEWER_NOTES.md`
- `/Users/brian_lavin/projects/scp-practical-architect/CLAUDE.md`

## Reusable assets from the dev exam repo

Reference but do not import — copy only what applies:
- `/Users/brian_lavin/projects/scp-practical-dev/config/project-scratch-def.json` — feature list to mirror
- `/Users/brian_lavin/projects/scp-practical-dev/scripts/setup.sh` — basic scaffolding of scratch-create + deploy + permset + open (the new script adds pkg install + smoke + richer error handling)
- `/Users/brian_lavin/projects/scp-practical-dev/.forceignore`, `.prettierrc`, `.prettierignore` — copy verbatim
- `/Users/brian_lavin/projects/scp-practical-dev/sfdx-project.json` — shape to mirror, rename to `scp-practical-architect`
