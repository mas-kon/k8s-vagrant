#!/bin/bash
set -euo pipefail

# Clean SSH known_hosts for all VMs

HOSTS=(
  "192.168.218.10"
  "192.168.218.141"
  "192.168.218.142"
  "192.168.218.143"
  "192.168.218.144"
  "192.168.218.145"
  "infra"
  "infra.local.lan"
  "cp1"
  "cp1.local.lan"
  "cp2"
  "cp2.local.lan"
  "cp3"
  "cp3.local.lan"
  "w1"
  "w1.local.lan"
  "w2"
  "w2.local.lan"
)

echo "Cleaning SSH known_hosts..."
for host in "${HOSTS[@]}"; do
  echo -n "  $host ... "
  ssh-keygen -R "$host" 2>/dev/null && echo "✓" || echo "✗ (not found)"
done

echo ""
echo "Done. SSH known_hosts cleaned."
