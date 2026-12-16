#!/bin/bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y curl unzip ca-certificates

curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip
unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install
if ! snap list amazon-ssm-agent >/dev/null 2>&1; then
  snap install amazon-ssm-agent --classic
fi

snap start --enable amazon-ssm-agent

TOKEN=""

for attempt in $(seq 1 60); do
  if TOKEN=$(aws secretsmanager get-secret-value \
    --region "${aws_region}" \
    --secret-id "${k3s_token_secret_name}" \
    --query SecretString \
    --output text 2>/dev/null); then
    if [ -n "$TOKEN" ] && [ "$TOKEN" != "None" ]; then
      break
    fi
  fi

  sleep 15
done

if [ -z "$TOKEN" ] || [ "$TOKEN" = "None" ]; then
  echo "Failed to retrieve k3s agent token"
  exit 1
fi

curl -fsSL https://get.k3s.io -o /tmp/install-k3s.sh

INSTALL_K3S_VERSION="v1.36.7+k3s1" \
K3S_URL="https://${k3s_server_ip}:6443" \
K3S_TOKEN="$TOKEN" \
INSTALL_K3S_EXEC="agent --node-label workload=application" \
sh /tmp/install-k3s.sh

unset TOKEN

systemctl enable k3s-agent
systemctl is-active k3s-agent
mkdir -p /etc/systemd/system/k3s-agent.service.d

cat > /etc/systemd/system/k3s-agent.service.d/logging.conf <<EOF
[Service]
StandardOutput=append:/var/log/k3s.log
StandardError=append:/var/log/k3s.log
EOF

systemctl daemon-reload
systemctl restart k3s-agent

install -d -m 700 /opt/language-exchange

cat > /opt/language-exchange/setup-logging.sh <<'LOGGING_SCRIPT'
${logging_script}
LOGGING_SCRIPT

chmod 700 /opt/language-exchange/setup-logging.sh

bash /opt/language-exchange/setup-logging.sh \
  "${aws_region}" "${resource_prefix}" "k3s-agent"