#!/bin/bash
set -euo pipefail

AWS_REGION="${1:?AWS region is required}"
IMAGE="${2:?Docker image is required}"
POSTGRES_HOST="${3:?PostgreSQL host is required}"
POSTGRES_SECRET="${4:?PostgreSQL secret is required}"
APP_SECRET="${5:?Application secret is required}"
BUCKET="${6:?S3 bucket is required}"

NAMESPACE="language-exchange"
DEPLOYMENT="language-exchange"
ECR_REGISTRY="${IMAGE%%/*}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
K8S_DIR="$SCRIPT_DIR/../k8s"

export AWS_REGION

echo "Preparing Kubernetes namespace"

k3s kubectl apply -f "$K8S_DIR/namespace.yaml"

echo "Configuring automatic ECR authentication"

bash "$SCRIPT_DIR/setup-ecr-refresh.sh" \
  "$AWS_REGION" "$ECR_REGISTRY"

echo "Retrieving application secrets"

python3 - "$POSTGRES_HOST" "$POSTGRES_SECRET" "$APP_SECRET" <<'PY' |
import sys
import os
import json
import subprocess
import base64

host, postgres_secret, app_secret = sys.argv[1:]

def get_secret(name):
    return subprocess.check_output([
        "aws", "secretsmanager", "get-secret-value",
        "--region", os.environ["AWS_REGION"],
        "--secret-id", name,
        "--query", "SecretString",
        "--output", "text"
    ], text=True).strip()

credentials = json.loads(get_secret(postgres_secret))
secret_key = get_secret(app_secret)

if len(secret_key) < 32:
    raise ValueError("Application secret is too short")

db_url = (
    "postgresql+psycopg://"
    + credentials["rw_username"]
    + ":${DB_PASSWORD}@"
    + host
    + ":5432/"
    + credentials["database"]
)

print(json.dumps({
    "apiVersion": "v1",
    "kind": "Secret",
    "metadata": {
        "name": "language-exchange-secrets",
        "namespace": "language-exchange"
    },
    "type": "Opaque",
    "data": {
        "SECRET_KEY": base64.b64encode(
            secret_key.encode()
        ).decode(),
        "DB_PASSWORD": base64.b64encode(
            credentials["rw_password"].encode()
        ).decode(),
        "DB_URL": base64.b64encode(
            db_url.encode()
        ).decode()
    }
}))
PY
k3s kubectl apply --server-side -f -

echo "Applying application configuration"

k3s kubectl apply -f "$K8S_DIR/configmap.yaml"

k3s kubectl -n "$NAMESPACE" patch configmap \
  language-exchange-config \
  --type merge \
  -p "$(python3 -c 'import json,sys; print(json.dumps({"data":{"BUCKET":sys.argv[1]}}))' "$BUCKET")"

k3s kubectl apply -f "$K8S_DIR/service.yaml"

EXISTING_DEPLOYMENT=false

if k3s kubectl -n "$NAMESPACE" get deployment \
  "$DEPLOYMENT" > /dev/null 2>&1; then
  EXISTING_DEPLOYMENT=true
fi

echo "Deploying Docker image"

k3s kubectl set image \
  -f "$K8S_DIR/deployment.yaml" \
  language-exchange="$IMAGE" \
  --local -o yaml |
  k3s kubectl apply -f -

k3s kubectl apply -f "$K8S_DIR/hpa.yaml"

echo "Checking deployment status"

if k3s kubectl -n "$NAMESPACE" rollout status \
  deployment/"$DEPLOYMENT" --timeout=300s; then

  echo "Deployment completed successfully"

else

  echo "Deployment failed"

  if [ "$EXISTING_DEPLOYMENT" = true ]; then
    bash "$SCRIPT_DIR/rollback.sh"
  else
    echo "First deployment: no previous revision available"
  fi

  exit 1
fi

k3s kubectl -n "$NAMESPACE" get pods
k3s kubectl -n "$NAMESPACE" get services
k3s kubectl -n "$NAMESPACE" get hpa