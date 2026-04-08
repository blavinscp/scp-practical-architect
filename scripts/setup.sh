#!/usr/bin/env bash
# Spin up a fresh scratch org for the Technical Architect practical exam.
#
# The exam depends on the OmniStudio managed package. The install is slow
# (~8-12 min) and version-sensitive, so we pin the package version here
# and refresh it when it goes stale.
#
# Refresh recipe:
#   sf package installed list --target-org corehc-dev --json \
#     | jq -r '.result[] | select(.SubscriberPackageName=="OmniStudio") | .SubscriberPackageVersionId'
# Paste the 04t... id into OMNISTUDIO_PKG_ID below.

set -euo pipefail

# OmniStudio Spring 2026 (260.10.0.1) — pulled from corehc-dev on 2026-04-08.
OMNISTUDIO_PKG_ID="04tg80000001xvhAAA"

ALIAS="${1:-architect-exam}"
DURATION="${2:-7}"

# ----- preflight -----
if ! command -v sf >/dev/null 2>&1; then
  echo "ERROR: Salesforce CLI ('sf') is not on your PATH." >&2
  exit 1
fi
if [[ ! -f config/project-scratch-def.json ]]; then
  echo "ERROR: run this script from the repo root (config/project-scratch-def.json not found)." >&2
  exit 1
fi
if ! sf config get target-dev-hub --json 2>/dev/null | grep -q '"value":' || \
   sf config get target-dev-hub --json 2>/dev/null | grep -q '"value": null'; then
  cat <<HINT >&2
ERROR: no default dev hub configured for this project.

Set one (replace 'corehc-prod' with your dev hub alias if different):

  sf config set target-dev-hub=corehc-prod

Then re-run this script. The config lives in .sf/config.json (gitignored).
HINT
  exit 1
fi

cat <<BANNER
========================================================
  SCP Technical Architect Exam — scratch org setup
  alias:    $ALIAS
  duration: $DURATION days
  expect:   ~8-12 minutes (OmniStudio managed pkg install is slow)
========================================================
BANNER

# ----- 1. create scratch -----
echo
echo "[1/7] Creating scratch org..."
sf org create scratch \
  --definition-file config/project-scratch-def.json \
  --alias "$ALIAS" \
  --duration-days "$DURATION" \
  --set-default \
  --wait 10 \
  || { echo "STEP 1 FAILED: could not create scratch org. Check your default devhub (sf config list)." >&2; exit 1; }

# ----- 2. install OmniStudio managed package -----
echo
echo "[2/7] Installing OmniStudio managed package $OMNISTUDIO_PKG_ID (go get coffee — this is the slow step)..."
if ! sf package install \
  --package "$OMNISTUDIO_PKG_ID" \
  --target-org "$ALIAS" \
  --wait 20 \
  --publish-wait 20 \
  --no-prompt \
  --security-type AllUsers; then
  cat <<HINT >&2

STEP 2 FAILED: OmniStudio managed package install did not complete.

The pinned OMNISTUDIO_PKG_ID may be stale. Refresh it with:

  sf package installed list --target-org corehc-dev --json \\
    | jq -r '.result[] | select(.SubscriberPackageName=="OmniStudio") | .SubscriberPackageVersionId'

...then update OMNISTUDIO_PKG_ID at the top of scripts/setup.sh and re-run.
HINT
  exit 1
fi

# ----- 3. deploy source (two passes) -----
#
# OmniStudio's OmniDataTransform metadata cannot be bundled with unrelated
# components in the same deploy request — it fails with an opaque
# "unexpected error" regardless of retries or warm-up time. Deploying it
# in isolation works reliably. So we split the deploy into two passes:
#
#   3a) everything EXCEPT omniDataTransforms
#   3b) omniDataTransforms alone
#
# If you add a new top-level source folder under force-app/main/default,
# add it to the first pass below or it will be silently skipped.
echo
echo "[3a/7] Deploying base metadata (apex, objects, permsets, tabs, layouts)..."
sf project deploy start \
  --source-dir force-app/main/default/classes \
  --source-dir force-app/main/default/objects \
  --source-dir force-app/main/default/permissionsets \
  --source-dir force-app/main/default/tabs \
  --source-dir force-app/main/default/layouts \
  --target-org "$ALIAS" \
  || { echo "STEP 3a FAILED: base source deploy failed. Check the deploy report above." >&2; exit 1; }

echo
echo "[3b/7] Deploying OmniStudio Data Mappers in isolation..."
sf project deploy start \
  --source-dir force-app/main/default/omniDataTransforms \
  --target-org "$ALIAS" \
  || { echo "STEP 3b FAILED: Data Mapper deploy failed. OmniDataTransform deploys are fragile — if this persists, try running the command manually a moment later." >&2; exit 1; }

# ----- 4. assign permset -----
echo
echo "[4/7] Assigning Architect_Exam permission set..."
sf org assign permset --name Architect_Exam --target-org "$ALIAS" \
  || { echo "STEP 4 FAILED: could not assign Architect_Exam permset." >&2; exit 1; }
sf org assign permset --name OmniStudioAdmin --target-org "$ALIAS" \
  || { echo "STEP 4 FAILED: could not assign OmniStudioAdmin permset." >&2; exit 1; }

# ----- 5. smoke test the mock services -----
echo
echo "[5/7] Smoke-testing mock services..."
sf apex run --file scripts/apex/smoke-mocks.apex --target-org "$ALIAS" \
  || { echo "STEP 5 FAILED: smoke test failed — mocks may not be behaving as the rubric expects. DO NOT hand this org to a candidate until this passes." >&2; exit 1; }

# ----- 6. activate starter Data Mappers -----
# OmniDataTransform.IsActive is not honored on deploy and the Designer does
# not expose an Activate button for candidate-authored DRs in this package
# version, so we flip the flag via DML. Idempotent.
echo
echo "[6/7] Activating starter Data Mappers..."
sf apex run --file scripts/apex/activate-datamappers.apex --target-org "$ALIAS" \
  || { echo "STEP 6 FAILED: could not activate starter Data Mappers. Check that DRExtractProviderById and DRLoadProvider deployed cleanly." >&2; exit 1; }

# ----- 7. credentials + open -----
echo
echo "[7/7] Generating password and opening org..."
sf org generate password --target-org "$ALIAS" >/dev/null 2>&1 || true
sf org display user --target-org "$ALIAS"
sf org open --target-org "$ALIAS"

cat <<DONE

========================================================
  Done. Open README.md in this repo for the candidate brief.
  Scratch org alias: $ALIAS
  Time budget: 1 hour TOTAL — includes the interviewer walkthrough.
========================================================
DONE
