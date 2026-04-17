#!/bin/bash
# generate_keys.sh — Generate SSH keys for the lab environment
# Run this ONCE before docker-compose up

KEYS_DIR="$(dirname "$0")/docker/ssh_keys"
mkdir -p "$KEYS_DIR"

if [ ! -f "$KEYS_DIR/id_rsa" ]; then
  echo "[+] Generating SSH keypair..."
  ssh-keygen -t rsa -b 4096 -f "$KEYS_DIR/id_rsa" -N "" -C "catnip-patchops-control"
  echo "[+] Keypair created: $KEYS_DIR/id_rsa"
else
  echo "[!] SSH keypair already exists. Skipping."
fi

cp "$KEYS_DIR/id_rsa.pub" "$KEYS_DIR/authorized_keys"
chmod 600 "$KEYS_DIR/id_rsa"
chmod 644 "$KEYS_DIR/authorized_keys"

echo "[+] authorized_keys written for managed nodes."
echo ""
echo "Ready! Now run:"
echo "  cd docker && docker-compose up -d"
