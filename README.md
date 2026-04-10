# SCP Technical Architect Practical Exam

Welcome. This is a timed, hands-on exercise designed to surface how you think about **systems and integration architecture** on the Salesforce platform. It is intentionally not a coding drill — finishing every piece is not the goal.

## Scenario: Provider Onboarding & Verification

SCP Health is building a new Provider Onboarding workflow. A credentialing clerk submits a clinician's identifying details through a guided intake. The system must:

1. **Intake.** Capture the clinician's name, NPI, primary state license number, license state, and specialty.
2. **NPI validation (sync).** Validate the NPI against NPPES (the federal provider registry). Some NPIs will be invalid; some calls will fail transiently.
3. **Primary source verification (async).** Submit the record to a Primary Source Verification (PSV) service that takes minutes to hours to complete. PSV returns a job handle immediately and eventually produces a PASS/FAIL result.
4. **Fan-out (event).** When verification passes, mark the Provider record `Verified` and publish a `Provider_Onboarded__e` platform event so downstream systems can react.

```
  Clerk
   |
   v
+---------+   sync    +---------------+
|  Intake |---------->| NPPES lookup  |
+---------+           +---------------+
   |
   v
+----------------+   submit    +-----------+
|  Provider__c   |------------>|    PSV    |
|  (Pending)     |             +-----------+
+----------------+                  |
   ^                                | ??? <-- this is the interesting
   |                                v          architectural question
   |                           (PASS/FAIL)
   |                                |
   |               +----------------+
   v               v
+----------------+    publish    +---------------------+
|  Provider__c   |-------------->| Provider_Onboarded__e|
|  (Verified)    |               +---------------------+
+----------------+
```

## Part 1: Code Review Warm-Up (~10 min)

Before you start the design exercise, review three artifacts in the `review/` directory. Each one contains at least one anti-pattern or bug. For each artifact, be ready to:

- **Name the issue(s)** — what's wrong?
- **Explain the risk** — what breaks at scale, in production, or under load?
- **Describe the fix** — what would you change and why?

You don't need to write any code for this part — just read and prepare to discuss during the walkthrough.

| # | Artifact | Location | What it does |
|---|----------|----------|-------------|
| 1 | **ContactTrigger** | `review/trigger/ContactTrigger.trigger` | An Apex trigger on Contact that maintains a `Contact_Count__c` rollup on Account. |
| 2 | **Account_Stamp_Region flow** | `review/flow/Account_Stamp_Region.flow-meta.xml` | A record-triggered flow on Account that stamps a `Region__c` field based on `BillingState`. It maps CA/OR/WA → "West", NY/NJ → "East", everything else → "Other". |
| 3 | **accountContactList / accountContactRow LWCs** | `review/lwc/` | A parent LWC that lists Contacts for an Account. Each Contact row has a "Mark Primary" button. Clicking it should set that Contact's name as the primary, displayed at the top of the list. The button click does nothing. |

---

## Part 2: Provider Onboarding — Design & Build

## Your deliverables — in 1 hour, including the walkthrough

| Time | Activity |
|------|----------|
| 0–5 min | Read this brief, open the org |
| 5–15 min | **Code review** — skim the 3 artifacts in `review/`, note the issues |
| 15–25 min | **Architecture diagram + decision bullets** for the Provider Onboarding scenario |
| 25–40 min | **Implement one vertical slice** of your choice in the scratch org |
| 40–60 min | Walk the interviewer through code review findings, your design, and answer probes |

1. **Architecture diagram.** Any medium — whiteboard, Excalidraw, Miro, Lucidchart, draw.io, ASCII in a markdown file, a napkin in front of the webcam. We care about the thinking, not the tool.
2. **Decision log.** Short bullets explaining your choices. Focus on: which integration patterns you picked and why, how you handle errors/retries, how you handle idempotency, what goes on the platform event payload, and how you reason about PHI/security.
3. **One implemented vertical slice.** Pick whichever slice of the flow you want to demonstrate in the org. Examples:
   - The NPPES sync call wrapped in an Integration Procedure
   - The OmniScript intake form
   - The async callback handler (REST resource, scheduled poller, event subscriber — your call)
   - The Provider_Onboarded__e publisher
   - The state-machine logic on Provider__c

   **Pseudocode is acceptable** for any piece you'd rather talk through than build. If OmniStudio isn't your primary tool, it is fine to implement your slice in Apex + Flow and pseudocode the OmniStudio parts.

## What's already built for you

The scratch org ships with the minimum scaffolding so you can focus on architecture:

- **`Provider__c`** custom object with these fields:
  - `Name` (auto-number `PRV-{00000}`)
  - `NPI__c` (Text, unique External ID)
  - `License_Number__c` (Text)
  - `License_State__c` (restricted picklist, 5 states)
  - `Specialty__c` (restricted picklist, 4 values)
  - `Status__c` (restricted picklist: `Draft`, `Intake_Complete`, `Verification_Pending`, `Verified`, `Rejected`)
  - `Verification_Job_Id__c` (Text, External ID)
  - `Verified_At__c` (DateTime)
  - `Verification_Failure_Reason__c` (Long Text Area)
- **`Architect_Exam`** permission set — granted to your scratch-org user at setup time
- **`MockNppesService`** Apex class with `lookup(String npi) -> NppesResponse`
- **`MockPsvService`** Apex class with:
  - `submit(Id providerId) -> PsvSubmitResult`
  - `simulateCallback(String jobId, Boolean pass, String reason) -> PsvCallbackPayload` — use this to drive the async side of the flow during your demo
- DTOs: `NppesResponse`, `PsvSubmitResult`, `PsvCallbackPayload`
- **OmniStudio** managed package installed and available

**Not built — your job:** the platform event `Provider_Onboarded__e`, any OmniScript, any Integration Procedure, any DataRaptor, any Flow, any trigger, any Apex beyond the mocks.

Some NPIs behave differently than others. Part of your design work is figuring out **what could go wrong** at each step — the mocks are there to exercise your error paths, not just the happy path.

## What's off-limits

- Don't edit the public signatures of `MockNppesService` or `MockPsvService`. Your design must consume them as-given.
- Don't modify the shape of `Provider__c` or its fields. If you feel something is missing, say so in your decision log — that's valid design feedback, not a reason to reshape the data model.
- Don't install additional managed packages.
- No external endpoints. All I/O is simulated via in-org Apex — you do not need Named Credentials, Remote Site Settings, or a public Site.

## How to run

```bash
./scripts/setup.sh                  # creates scratch org, installs OmniStudio, deploys, opens browser (~8-12 min)
```

After setup, `sf org open` will relaunch the org in your browser. The alias is shown in setup output (default: `architect-exam`).

## How to demo your slice

Once your implementation is running:

- **Inspect Provider records:** SOQL in Developer Console or `sf data query --query "SELECT Id, Name, Status__c, Verification_Job_Id__c FROM Provider__c"`
- **Drive the async side:** open `scripts/apex/simulate-psv-callback.apex`, paste the `jobId` from a `Provider__c.Verification_Job_Id__c`, set `pass=true` or `false`, and run it with `sf apex run --file scripts/apex/simulate-psv-callback.apex`
- **OmniStudio Designer:** App Launcher → "OmniStudio"
- **Platform events:** Setup → Platform Events (if you built one)

## What the interviewer will probe

Be ready to discuss, for each architectural decision you made:

- **Integration patterns.** Why sync vs async vs event-driven at each step? What's your fallback when upstream is slow or unreachable?
- **Error handling & retry.** What happens when NPPES is down? When PSV takes two days? When a callback never arrives?
- **Idempotency.** What if the same NPI is submitted twice in the same minute? What if a PSV callback arrives three times?
- **Data modeling.** Does the state machine capture every transition? What breaks if someone resubmits during verification?
- **Event design.** What's on the `Provider_Onboarded__e` payload and why only those fields? How do consumers handle replay?
- **PHI / security.** Which fields are sensitive? Where does sensitive data end up in logs? How do you prove field-level access at audit time?
- **Observability.** At 3am, how does on-call know this pipeline is broken? What would you measure?
- **OmniStudio choices** (if you used it). IP vs Flow? Where does the DataRaptor sit? How do you version an OmniScript?

You won't be asked to finish anything you didn't get to — just to explain how you'd finish it.

Good luck.
