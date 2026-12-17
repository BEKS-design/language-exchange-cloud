#!/bin/bash
set -euo pipefail

DEVICE=""

for attempt in $(seq 1 60); do
  for candidate in /dev/sdf /dev/xvdf /dev/nvme*n1; do
    [ -b "$candidate" ] || continue

    if [ "$candidate" = "/dev/sdf" ] || [ "$candidate" = "/dev/xvdf" ]; then
      DEVICE="$candidate"
      break
    fi

    if command -v ebsnvme-id >/dev/null 2>&1; then
      if ebsnvme-id "$candidate" 2>/dev/null | grep -Eq '(^|/)sdf$'; then
        DEVICE="$candidate"
        break
      fi
    elif command -v nvme >/dev/null 2>&1; then
      if nvme id-ctrl -V "$candidate" 2>/dev/null | grep -E '^[[:space:]]*0000:[[:space:]]+(2f 64 65 76 2f )?73 64 66 (20|00)' >/dev/null; then
        DEVICE="$candidate"
        break
      fi
    fi
  done

  [ -n "$DEVICE" ] && break
  sleep 5
done

if [ -z "$DEVICE" ]; then
  echo "PostgreSQL data disk not found"
  exit 1
fi

if [ -n "$(lsblk -nr -o MOUNTPOINTS "$DEVICE" | tr -d '[:space:]')" ]; then
  echo "Selected disk is already mounted"
  exit 1
fi

FS_TYPE=$(blkid -s TYPE -o value "$DEVICE" || true)

if [ -z "$FS_TYPE" ]; then
  if [ -n "$(wipefs -n "$DEVICE")" ] || [ "$(lsblk -nr -o NAME "$DEVICE" | wc -l)" -ne 1 ]; then
    echo "Unexpected disk layout"
    exit 1
  fi

  mkfs.ext4 "$DEVICE"
elif [ "$FS_TYPE" != "ext4" ]; then
  echo "Unexpected filesystem"
  exit 1
fi

UUID=$(blkid -s UUID -o value "$DEVICE")

mkdir -p /var/lib/postgresql

if ! grep -q "UUID=$UUID " /etc/fstab; then
  echo "UUID=$UUID /var/lib/postgresql ext4 defaults 0 2" >> /etc/fstab
fi

mount /var/lib/postgresql

mountpoint -q /var/lib/postgresql

echo "PostgreSQL data disk mounted successfully"