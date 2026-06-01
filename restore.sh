#!/bin/bash
set -euo pipefail

# Restore cluster VMs from snapshot

if [[ $# -eq 0 ]]; then
    echo "Usage: bash restore.sh <snapshot-name>"
    echo ""
    echo "List available snapshots:"
    virsh snapshot-list k8s-vagrant_infra 2>/dev/null || echo "  (no VMs running)"
    exit 1
fi

SNAPSHOT_NAME="$1"
VMS=("k8s-vagrant_infra" "k8s-vagrant_cp1" "k8s-vagrant_cp2" "k8s-vagrant_cp3" "k8s-vagrant_w1" "k8s-vagrant_w2")

echo "Restoring from snapshot: $SNAPSHOT_NAME"
echo ""

# Check if all VMs exist
for vm in "${VMS[@]}"; do
    if ! virsh dominfo "$vm" &>/dev/null; then
        echo "ERROR: VM '$vm' not found. Run 'bash start.sh' first."
        exit 1
    fi
done

# Stop all VMs first
echo "Stopping all VMs..."
for vm in "${VMS[@]}"; do
    virsh destroy "$vm" 2>/dev/null || true
done

sleep 2

# Restore from snapshot for each VM
echo ""
echo "Restoring snapshots..."
failed=0
for vm in "${VMS[@]}"; do
    echo -n "Restoring $vm ... "
    if virsh snapshot-revert "$vm" "$SNAPSHOT_NAME" 2>/dev/null; then
        echo "✓"
    else
        echo "✗ (FAILED)"
        ((failed++))
    fi
done

echo ""
if [[ $failed -eq 0 ]]; then
    echo "All VMs restored successfully from: $SNAPSHOT_NAME"
    echo ""
    echo "Starting VMs..."
    for vm in "${VMS[@]}"; do
        virsh start "$vm"
    done
    echo ""
    echo "Waiting for VMs to boot..."
    sleep 10
    echo "Ready!"
else
    echo "WARNING: $failed VM(s) failed to restore."
    exit 1
fi
