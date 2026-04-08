#!/usr/bin/env bash
# Delete the architect-exam scratch org.
set -euo pipefail

ALIAS="${1:-architect-exam}"

echo "Deleting scratch org: $ALIAS"
sf org delete scratch --target-org "$ALIAS" --no-prompt
