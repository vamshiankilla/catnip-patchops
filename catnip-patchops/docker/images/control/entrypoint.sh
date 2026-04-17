#!/bin/bash
# Control node entrypoint
# Generates SSH keypair if not present, then pushes pubkey to all managed nodes
set -e

echo "=== Catnip Games PatchOps Control Node ==="
mkdir -p /root/.ssh
chmod 700 /root/.ssh

#  Generate SSH keypair if missing 
if [ ! -f /root/.ssh/id_rsa ]; then
  echo "[+] Generating SSH keypair..."
  ssh-keygen -t rsa -b 4096 -f /root/.ssh/id_rsa -N "" -C "patchops-control" -q
  echo "[+] Keypair created."
else
  echo "[+] SSH keypair already exists."
fi
chmod 600 /root/.ssh/id_rsa
chmod 644 /root/.ssh/id_rsa.pub

#  Disable strict host key checking 
cat > /root/.ssh/config << 'SSHCFG'
Host *
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
    LogLevel ERROR
SSHCFG
chmod 600 /root/.ssh/config

#  Push pubkey to all managed nodes (password auth bootstrap) 
NODES="172.20.0.21 172.20.0.22 172.20.0.23 172.20.0.24 172.20.0.25"
PASS="catnip2024"

echo "[+] Waiting for managed nodes to start SSH..."
sleep 8

for NODE in $NODES; do
  echo "[+] Copying pubkey → $NODE"
  sshpass -p "$PASS" ssh-copy-id \
    -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null \
    -i /root/.ssh/id_rsa.pub \
    root@$NODE 2>/dev/null && echo "    ✓ $NODE" || echo "    ✗ $NODE (will retry via ansible)"
done

echo ""
echo "========================================="
echo " Control node ready!"
echo " Run playbooks from /opt/ansible:"
echo "   ansible all -m ping"
echo "   ansible-playbook playbooks/test_environment.yml"
echo "   ansible-playbook playbooks/setup_monitoring.yml"
echo "   ansible-playbook playbooks/patch_management.yml"
echo "========================================="

exec "$@"
