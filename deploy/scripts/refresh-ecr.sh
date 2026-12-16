#!/bin/bash
set -euo pipefail

AWS_REGION="${1:?AWS region is required}"
ECR_REGISTRY="${2:?ECR registry is required}"
NAMESPACE="language-exchange"

aws ecr get-login-password --region "$AWS_REGION" |
  python3 -c '
import sys
import json
import base64

registry = sys.argv[1]
password = sys.stdin.read().strip()
auth = base64.b64encode(("AWS:" + password).encode()).decode()

config = json.dumps({
    "auths": {
        registry: {"auth": auth}
    }
})

print(json.dumps({
    "apiVersion": "v1",
    "kind": "Secret",
    "metadata": {
        "name": "ecr-registry",
        "namespace": "language-exchange"
    },
    "type": "kubernetes.io/dockerconfigjson",
    "data": {
        ".dockerconfigjson": base64.b64encode(config.encode()).decode()
    }
}))
' "$ECR_REGISTRY" |
  k3s kubectl apply --server-side -f -

echo "ECR authentication updated successfully"