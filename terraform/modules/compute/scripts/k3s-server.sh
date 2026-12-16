#!/bin/bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y curl unzip ca-certificates openssl

curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip
unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install
if ! snap list amazon-ssm-agent >/dev/null 2>&1; then
  snap install amazon-ssm-agent --classic
fi

snap start --enable amazon-ssm-agent

curl -fsSL https://get.k3s.io -o /tmp/install-k3s.sh

install -d -m 700 /etc/rancher/k3s

umask 077

openssl rand -hex 32 > /etc/rancher/k3s/agent-token

chmod 600 /etc/rancher/k3s/agent-token

INSTALL_K3S_VERSION="v1.36.7+k3s1" \
INSTALL_K3S_EXEC="server --write-kubeconfig-mode=600 --disable=traefik --disable=servicelb --secrets-encryption --agent-token-file=/etc/rancher/k3s/agent-token" \
sh /tmp/install-k3s.sh

systemctl enable k3s
systemctl is-active k3s

aws secretsmanager put-secret-value \
  --region "${aws_region}" \
  --secret-id "${k3s_token_secret_name}" \
  --secret-string file:///var/lib/rancher/k3s/server/agent-token \
  --no-cli-pager > /dev/null

k3s kubectl get nodes
mkdir -p /etc/systemd/system/k3s.service.d

cat > /etc/systemd/system/k3s.service.d/logging.conf <<EOF
[Service]
StandardOutput=append:/var/log/k3s.log
StandardError=append:/var/log/k3s.log
EOF

systemctl daemon-reload
systemctl restart k3s

install -d -m 700 /opt/language-exchange

cat > /opt/language-exchange/setup-logging.sh <<'LOGGING_SCRIPT'
${logging_script}
LOGGING_SCRIPT

chmod 700 /opt/language-exchange/setup-logging.sh

bash /opt/language-exchange/setup-logging.sh \
  "${aws_region}" "${resource_prefix}" "k3s-server"