#!/bin/bash
set -euo pipefail

NAMESPACE="language-exchange"
DEPLOYMENT="language-exchange"

echo "Starting application rollback"

k3s kubectl -n "$NAMESPACE" rollout undo \
  deployment/"$DEPLOYMENT"

k3s kubectl -n "$NAMESPACE" rollout status \
  deployment/"$DEPLOYMENT" \
  --timeout=300s

echo "Rollback completed successfully"