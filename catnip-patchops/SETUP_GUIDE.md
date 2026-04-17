# SETUP GUIDE — Catnip Games PatchOps
### Team 06 | Complete Step-by-Step Instructions

---

## ⚠️ HONEST ANSWER: Was the Old Dashboard Connected to Prometheus?

**No — the original dashboard used hardcoded static data.**
It looked real but was not querying Prometheus at all.

**The new `dashboard.html` is fully connected.** It calls these live Prometheus API endpoints:
- `GET /api/v1/query` — CPU, memory, disk, up/down per node
- `GET /api/v1/targets` — scrape target health
- `GET /api/v1/alerts` — firing alerts
- `GET /api/v1/rules` — all alert rule states
- `GET /api/v1/status/buildinfo` — Prometheus version
- `GET /-/healthy` — connection health check

All charts, tables, and KPI numbers update from real data every 30 seconds.
The Patch Metrics page reads `patchops_*` custom metrics written by Ansible.

---

## PREREQUISITES

Install these on your machine before starting:

```
Docker Desktop (or Docker Engine + docker-compose)
Git
A terminal (Bash/Zsh on Mac/Linux, Git Bash on Windows)
```

Check Docker is working:
```bash
docker --version        # Docker version 24.x or higher
docker-compose --version
```

---

## STEP 1 — Get the Project Files

Unzip the downloaded `catnip-patchops.zip`:
```bash
unzip catnip-patchops.zip
cd catnip-patchops
ls
# You should see: ansible/  docker/  prometheus/  scripts/  README.md
```

---

## STEP 2 — Generate SSH Keys (Run Once)

Ansible needs SSH keys to connect to the managed nodes.

```bash
chmod +x scripts/generate_keys.sh
./scripts/generate_keys.sh
```

This creates:
```
docker/ssh_keys/id_rsa          ← private key (control node uses this)
docker/ssh_keys/id_rsa.pub
docker/ssh_keys/authorized_keys ← put on all managed nodes
```

---

## STEP 3 — Build and Start All Containers

```bash
cd docker
docker-compose up -d --build
```

This builds and starts **8 containers**:

| Container | IP | Role | Ports |
|---|---|---|---|
| control | 172.20.0.10 | Ansible control node | — |
| node01 | 172.20.0.21 | Game Server 1 | 9101→9100 |
| node02 | 172.20.0.22 | Game Server 2 | 9102→9100 |
| node03 | 172.20.0.23 | Matchmaking | 9103→9100 |
| node04 | 172.20.0.24 | Auth Server | 9104→9100 |
| node05 | 172.20.0.25 | Dev Env | 9105→9100 |
| prometheus | 172.20.0.30 | Metrics collection | **9090**→9090 |
| alertmanager | 172.20.0.31 | Alert routing | **9093**→9093 |
| grafana | 172.20.0.40 | Dashboards | **3000**→3000 |

Wait about 30 seconds after running this command.

### Verify Everything is Running
```bash
docker-compose ps
```
All containers should show status `Up`. If any show `Exit`, check logs:
```bash
docker logs <container_name>
```

---

## STEP 4 — Test Connectivity

```bash
docker exec -it control bash
```

You are now inside the Ansible control node. Test that all 5 managed nodes are reachable:

```bash
cd /opt/ansible
ansible all -i inventory/hosts.ini -m ping
```

Expected output:
```
gameserver01 | SUCCESS => {"ping": "pong"}
gameserver02 | SUCCESS => {"ping": "pong"}
matchmaking01 | SUCCESS => {"ping": "pong"}
authserver01  | SUCCESS => {"ping": "pong"}
devenv01      | SUCCESS => {"ping": "pong"}
```

If you see `UNREACHABLE`, the SSH keys may not be set up. Re-run Step 2.

---

## STEP 5 — Run the Full Test Playbook

Still inside the control container:

```bash
ansible-playbook -i inventory/hosts.ini playbooks/test_environment.yml
```

This tests:
- SSH connectivity to all 5 nodes
- Python available on all nodes
- Directories created correctly
- Root access confirmed
- apt dry-run works
- Prometheus is reachable

---

## STEP 6 — Set Up Monitoring (Install node_exporter)

```bash
ansible-playbook -i inventory/hosts.ini playbooks/setup_monitoring.yml
```

This installs node_exporter on all 5 nodes and creates the initial
`patchops_*` metric files in `/var/lib/node_exporter/textfile_collector/`.

Verify node_exporter is working — from OUTSIDE Docker (on your host):
```bash
curl http://localhost:9101/metrics | grep node_cpu
# Should return CPU metrics from gameserver01
```

---

## STEP 7 — Open Prometheus and Check Targets

Open your browser:

```
http://localhost:9090/targets
```

You should see all 5 nodes listed as **UP** under their job groups:
- game_servers (node01, node02)
- matchmaking (node03)
- auth_servers (node04)
- dev_environments (node05)

If nodes show as **DOWN**, it means node_exporter isn't running inside the containers.
The Docker node image tries to start node_exporter automatically — but it requires
the binary to be downloaded (see Troubleshooting below).

---

## STEP 8 — Run the Patch Management Playbook

Back inside the control container:

```bash
docker exec -it control bash
cd /opt/ansible

# Option A: Dry run first (recommended — no actual changes)
ansible-playbook -i inventory/hosts.ini playbooks/patch_management.yml --check

# Option B: Run for real (patches all nodes)
ansible-playbook -i inventory/hosts.ini playbooks/patch_management.yml

# Option C: Patch production only
ansible-playbook -i inventory/hosts.ini playbooks/patch_management.yml --limit production

# Option D: Patch dev only
ansible-playbook -i inventory/hosts.ini playbooks/patch_management.yml --limit dev_environments
```

After the playbook runs, Ansible writes patch metrics to each node:
```
/var/lib/node_exporter/textfile_collector/patchops.prom
```

Prometheus picks these up within 15 seconds.

---

## STEP 9 — Open the Dashboard

### Option A: Open Directly in Browser (Recommended)
Open the file in your browser:
```
catnip-patchops/prometheus/dashboards/dashboard.html
```
- Double-click it in your file explorer, OR
- Drag it into Chrome/Firefox

The Prometheus URL is pre-set to `http://localhost:9090`.
If Prometheus is healthy, the dashboard will connect automatically and show live data.

### Option B: Serve via HTTP (avoids browser CORS restrictions)
```bash
cd catnip-patchops/prometheus/dashboards
python3 -m http.server 8080
# Then open: http://localhost:8080/dashboard.html
```

### Prometheus URL Setting
The dashboard has a **PROM:** input in the top header.
- Leave it as `http://localhost:9090` if opening on your host machine
- Change to `http://prometheus:9090` if opening from inside Docker

Your URL is saved to browser localStorage automatically.

---

## STEP 10 — Run a Rollback (Demo)

To demonstrate rollback capability:

```bash
docker exec -it control bash
cd /opt/ansible

# Rollback a single node (asks for confirmation)
ansible-playbook -i inventory/hosts.ini playbooks/rollback.yml \
  -e "target_host=gameserver01"

# Automated rollback (no pause)
ansible-playbook -i inventory/hosts.ini playbooks/rollback.yml \
  -e "target_host=gameserver01 auto_rollback=true"
```

---

## ACCESS URLS SUMMARY

| Service | URL | Login |
|---|---|---|
| **PatchOps Dashboard** | Open `dashboard.html` in browser | — |
| **Prometheus** | http://localhost:9090 | — |
| **Prometheus Targets** | http://localhost:9090/targets | — |
| **Prometheus Alerts** | http://localhost:9090/alerts | — |
| **Alertmanager** | http://localhost:9093 | — |
| **Grafana** | http://localhost:3000 | admin / catnip2024 |
| **node_exporter node01** | http://localhost:9101/metrics | — |
| **node_exporter node02** | http://localhost:9102/metrics | — |
| **node_exporter node03** | http://localhost:9103/metrics | — |
| **node_exporter node04** | http://localhost:9104/metrics | — |
| **node_exporter node05** | http://localhost:9105/metrics | — |

---

## TROUBLESHOOTING

### "Prometheus OFFLINE" in dashboard
1. Check Docker is running: `docker ps`
2. Check Prometheus container: `docker logs prometheus`
3. Visit http://localhost:9090 directly
4. Update the PROM: URL in the header to match

### node_exporter not found / nodes show DOWN in Prometheus
The Dockerfile tries to download node_exporter from GitHub during build.
If you're offline, download manually:

```bash
# Download node_exporter v1.7.0 binary
wget https://github.com/prometheus/node_exporter/releases/download/v1.7.0/node_exporter-1.7.0.linux-amd64.tar.gz
tar -xzf node_exporter-1.7.0.linux-amd64.tar.gz
# Copy binary into each node container
docker cp node_exporter-1.7.0.linux-amd64/node_exporter node01:/usr/local/bin/
docker cp node_exporter-1.7.0.linux-amd64/node_exporter node02:/usr/local/bin/
docker cp node_exporter-1.7.0.linux-amd64/node_exporter node03:/usr/local/bin/
docker cp node_exporter-1.7.0.linux-amd64/node_exporter node04:/usr/local/bin/
docker cp node_exporter-1.7.0.linux-amd64/node_exporter node05:/usr/local/bin/
# Restart containers
docker-compose restart node01 node02 node03 node04 node05
```

### "patchops_* metrics not found" in Patch Metrics page
Run the monitoring setup playbook first:
```bash
docker exec -it control bash
cd /opt/ansible
ansible-playbook -i inventory/hosts.ini playbooks/setup_monitoring.yml
ansible-playbook -i inventory/hosts.ini playbooks/patch_management.yml
```

### ansible ping shows UNREACHABLE
```bash
# Check SSH keys exist
ls docker/ssh_keys/
# Re-generate if missing
./scripts/generate_keys.sh
# Restart containers to pick up new keys
cd docker && docker-compose restart
```

### CORS error when opening dashboard HTML directly
```bash
cd catnip-patchops/prometheus/dashboards
python3 -m http.server 8080
# Open: http://localhost:8080/dashboard.html
```

### Stop everything
```bash
cd docker
docker-compose down          # stop containers, keep volumes
docker-compose down -v       # stop + delete all data volumes
```

---

## QUICK REFERENCE — All Commands

```bash
# First time setup
./scripts/generate_keys.sh
cd docker && docker-compose up -d --build

# Enter control node
docker exec -it control bash
cd /opt/ansible

# All playbooks
ansible-playbook -i inventory/hosts.ini playbooks/test_environment.yml
ansible-playbook -i inventory/hosts.ini playbooks/setup_monitoring.yml
ansible-playbook -i inventory/hosts.ini playbooks/patch_management.yml
ansible-playbook -i inventory/hosts.ini playbooks/patch_management.yml --check   # dry run
ansible-playbook -i inventory/hosts.ini playbooks/patch_management.yml --limit production
ansible-playbook -i inventory/hosts.ini playbooks/rollback.yml -e "target_host=node01"

# Check from host
curl http://localhost:9090/-/healthy
curl http://localhost:9101/metrics | grep patchops_
```
