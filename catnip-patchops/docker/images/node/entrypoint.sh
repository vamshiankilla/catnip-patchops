#!/bin/bash
set -e

echo "=== Catnip Games Managed Node: $(hostname) ==="
echo "    Role: ${NODE_ROLE:-unknown}  Env: ${NODE_ENV:-unknown}"

# Ensure SSH host keys exist
ssh-keygen -A 2>/dev/null || true

# Start SSH daemon in foreground-safe way
/usr/sbin/sshd -D &
SSH_PID=$!
echo "[+] sshd started (PID $SSH_PID)"

# Start node_exporter if binary exists
if command -v node_exporter &>/dev/null; then
    node_exporter \
        --web.listen-address=":9100" \
        --collector.textfile.directory=/var/lib/node_exporter/textfile_collector \
        &
    echo "[+] node_exporter started on :9100"
else
    echo "[!] node_exporter binary not found — metrics unavailable"
    echo "    Fix: docker cp node_exporter <container>:/usr/local/bin/"
fi

echo "[+] Node $(hostname) ready. SSH on :22, metrics on :9100"

# Keep container alive
wait $SSH_PID
