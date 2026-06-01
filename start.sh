#!/bin/bash
set -euo pipefail

echo "Starting Kubernetes test lab..."
echo ""

# Step 1: Define and start the network
echo "[1/5] Setting up libvirt network k8s-net..."
if virsh net-info k8s-net > /dev/null 2>&1; then
    echo "  Network k8s-net already defined"
    if virsh net-info k8s-net | grep -q "active.*yes"; then
        echo "  Network is already running"
    else
        echo "  Starting network k8s-net..."
        virsh net-start k8s-net || true
    fi
else
    echo "  Defining network k8s-net..."
    virsh net-define k8s-net.xml
    echo "  Starting network k8s-net..."
    virsh net-start k8s-net || true
fi
echo "  ✓ Network ready"
echo ""

# Step 2: Bring up infra VM (DNS + NFS + Docker)
echo "[2/5] Starting infra VM..."
vagrant up infra
echo "  ✓ Infra VM is running"
echo ""

# Step 3: Wait for DNS to be ready
echo "[3/5] Waiting for DNS server on infra (192.168.218.10:53)..."
max_attempts=60
attempt=0
while ! nc -z -w 2 192.168.218.10 53 2>/dev/null; do
    attempt=$((attempt + 1))
    if [[ $attempt -gt $max_attempts ]]; then
        echo "  ✗ DNS server did not become ready after ${max_attempts} seconds"
        echo "  Check infra VM: vagrant ssh infra"
        echo "  Then run: systemctl status dnsmasq"
        exit 1
    fi
    echo -n "."
    sleep 1
done
echo ""
echo "  ✓ DNS server is ready"
echo ""

# Step 4: Bring up control-plane and worker nodes
echo "[4/5] Starting control-plane nodes (cp1, cp2, cp3)..."
vagrant up cp1 cp2 cp3
echo "  ✓ Control-plane nodes are running"
echo ""

echo "[5/5] Starting worker nodes (w1, w2)..."
vagrant up w1 w2
echo "  ✓ Worker nodes are running"
echo ""

echo "✓ All VMs are running!"
echo ""
echo "Test connectivity:"
echo "  vagrant ssh infra"
echo "  vagrant ssh cp1"
echo ""
echo "Stop all VMs:"
echo "  bash stop.sh"
