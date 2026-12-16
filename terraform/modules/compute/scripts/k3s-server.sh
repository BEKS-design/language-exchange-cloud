#!/bin/bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y curl unzip ca-certificates

curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip
unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install

curl -fsSL https://get.k3s.io -o /tmp/install-k3s.sh

INSTALL_K3S_EXEC="server --write-kubeconfig-mode=600 --disable=traefik --disable=servicelb" \
sh /tmp/install-k3s.sh

systemctl enable k3s
systemctl is-active k3s

aws secretsmanager put-secret-value \
  --region "${aws_region}" \
  --secret-id "${k3s_token_secret_name}" \
  --secret-string file:///var/lib/rancher/k3s/server/agent-token \
  --no-cli-pager > /dev/null

k3s kubectl get nodes