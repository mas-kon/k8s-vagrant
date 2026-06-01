#!/bin/bash
set -euo pipefail

# Create snapshots of all cluster VMs with timestamp

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
SNAPSHOT_NAME="snapshot_${TIMESTAMP}"
DESCRIPTION="Auto-created snapshot at $(date '+%Y-%m-%d %H:%M:%S')"

VMS=("k8s-vagrant_infra" "k8s-vagrant_cp1" "k8s-vagrant_cp2" "k8s-vagrant_cp3" "k8s-vagrant_w1" "k8s-vagrant_w2")

echo "Creating snapshots: $SNAPSHOT_NAME"
echo "Description: $DESCRIPTION"
echo ""

# Check if all VMs exist
for vm in "${VMS[@]}"; do
    if ! virsh dominfo "$vm" &>/dev/null; then
        echo "ERROR: VM '$vm' not found. Run 'bash start.sh' first."
        exit 1
    fi
done

# Create snapshot for each VM
failed=0
for vm in "${VMS[@]}"; do
    echo -n "Snapshotting $vm ... "
    if virsh snapshot-create-as "$vm" "$SNAPSHOT_NAME" "$DESCRIPTION" &>/dev/null; then
        echo "✓"
    else
        echo "✗ (FAILED)"
        ((failed++))
    fi
done

echo ""
if [[ $failed -eq 0 ]]; then
    echo "All snapshots created successfully: $SNAPSHOT_NAME"
    echo ""
    echo "To restore later, run:"
    echo "  bash restore.sh $SNAPSHOT_NAME"
else
    echo "WARNING: $failed VM(s) failed to snapshot."
    exit 1
fi
