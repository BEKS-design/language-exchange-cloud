#!/bin/bash
set -euo pipefail

AWS_REGION="$1"
RESOURCE_PREFIX="$2"
ROLE="$3"

TOKEN=$(curl -fsS -X PUT \
  http://169.254.169.254/latest/api/token \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 300")

INSTANCE_ID=$(curl -fsS \
  -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/instance-id)

VOLUME_ID=$(aws ec2 describe-volumes \
  --region "$AWS_REGION" \
  --filters \
    "Name=attachment.instance-id,Values=$INSTANCE_ID" \
    "Name=attachment.device,Values=/dev/sdf" \
    "Name=tag:Purpose,Values=postgres-data" \
    "Name=tag:Name,Values=$RESOURCE_PREFIX-$ROLE-data" \
  --query 'Volumes[0].VolumeId' \
  --output text)

if [[ "$VOLUME_ID" != vol-* ]]; then
  echo "PostgreSQL data volume not found"
  exit 1
fi

SNAPSHOT_ID=$(aws ec2 create-snapshot \
  --region "$AWS_REGION" \
  --volume-id "$VOLUME_ID" \
  --description "$RESOURCE_PREFIX-$ROLE automated backup" \
  --tag-specifications \
  "ResourceType=snapshot,Tags=[{Key=Project,Value=$RESOURCE_PREFIX},{Key=Role,Value=$ROLE},{Key=ManagedBy,Value=PostgresSnapshotScript}]" \
  --query SnapshotId \
  --output text)

aws ec2 wait snapshot-completed \
  --region "$AWS_REGION" \
  --snapshot-ids "$SNAPSHOT_ID"

echo "EBS snapshot completed: $SNAPSHOT_ID"

CUTOFF=$(date -u -d '30 days ago' +%Y-%m-%dT%H:%M:%S)

OLD_SNAPSHOTS=$(aws ec2 describe-snapshots \
  --region "$AWS_REGION" \
  --owner-ids self \
  --filters \
    "Name=tag:Project,Values=$RESOURCE_PREFIX" \
    "Name=tag:Role,Values=$ROLE" \
    "Name=tag:ManagedBy,Values=PostgresSnapshotScript" \
  --query "Snapshots[?StartTime<='$CUTOFF'].SnapshotId" \
  --output text)

for SNAPSHOT in $OLD_SNAPSHOTS; do
  if [[ "$SNAPSHOT" == snap-* ]]; then
    aws ec2 delete-snapshot \
      --region "$AWS_REGION" \
      --snapshot-id "$SNAPSHOT"
  fi
done