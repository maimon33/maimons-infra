# Infrastructure Service Management

Critical service management scripts for maimons-infra. These scripts manage the core infrastructure services that keep the platform running.

## Services Managed

### 1. **Cloudflared Tunnel** (`cloudflared.service`)
- **Purpose:** Cloudflare Zero Trust Tunnel for secure access to applications
- **Status:** Enabled, Restart=always
- **Restart Policy:** Automatic restart on failure/reboot
- **Config:** `/etc/cloudflared/config.yml`

### 2. **Alloy Agent** (`alloy.service`)
- **Purpose:** Grafana Alloy for metrics and logs collection → Grafana Cloud
- **Status:** Enabled, Restart=always
- **Restart Policy:** Automatic restart on failure/reboot
- **Config:** `/etc/alloy/config.alloy`
- **Env:** `/etc/systemd/system/alloy.service.d/env.conf` (credentials)

### 3. **Docker Daemon** (`docker.service`)
- **Purpose:** Container runtime for application services
- **Status:** Enabled, Restart=always
- **Restart Policy:** Automatic restart on failure/reboot
- **Application Containers:**
  - `mosar` (always restart)
  - `platform-kubeman` (unless-stopped)
  - `platform-dmarcer` (unless-stopped)
  - `platform-notes` (unless-stopped)

## Quick Start

### Show Current Status
```bash
./scripts/services status
```

Shows real-time status of all services with memory, CPU, and container info.

### Detailed Health Check
```bash
./scripts/services health
```

Comprehensive diagnostics including:
- Service status and systemd config
- Recent logs (last 5 lines per service)
- Alloy metrics/logs queue sizes
- Boot configuration verification

### Start All Services
```bash
./scripts/services up
```

Starts Docker → Cloudflared → Alloy → Containers (in sequence).

### Stop All Services
```bash
./scripts/services down
```

Gracefully stops services: Containers → Alloy → Cloudflared → Docker.

### Restart Services
```bash
# Restart all services
./scripts/services restart all

# Restart specific service
./scripts/services restart cloudflared
./scripts/services restart alloy
./scripts/services restart docker
```

## Boot Behavior

After server reboot, services start automatically in this order:

1. **Docker** starts first (manages containers)
2. **Cloudflared** starts and establishes tunnel
3. **Alloy** starts and begins collecting metrics/logs
4. **Application Containers** start with their configured restart policies

**Verification after reboot:**
```bash
./scripts/services health
```

## Auto-Restart Configuration

| Service | Restart Policy | Timeout | Notes |
|---------|----------------|---------|-------|
| cloudflared | always | (none) | Restarts immediately on any exit |
| alloy | always | (none) | Restarts immediately on any exit |
| docker | always | (none) | Restarts immediately on any exit |
| mosar | always | - | Always restarts |
| kubeman | unless-stopped | - | Restarts unless explicitly stopped |
| dmarcer | unless-stopped | - | Restarts unless explicitly stopped |
| notes | unless-stopped | - | Restarts unless explicitly stopped |

## Monitoring

### Check Metrics Collection
```bash
# View Alloy metrics queue
du -sh /var/lib/alloy/data/prometheus.remote_write.metrics_service

# View Alloy logs queue
du -sh /var/lib/alloy/data/loki.source.docker.logs_integrations_docker
```

### Check Tunnel Status
```bash
sudo systemctl status cloudflared.service
journalctl -u cloudflared.service -f
```

### View Service Logs
```bash
# Cloudflared
journalctl -u cloudflared.service -n 50

# Alloy
journalctl -u alloy.service -n 50

# Docker
journalctl -u docker.service -n 50
```

## Manual Control

If you need to manually control services (not recommended, use scripts instead):

```bash
# Start/stop individual services
sudo systemctl start cloudflared.service
sudo systemctl stop cloudflared.service
sudo systemctl restart cloudflared.service

# Check if service is enabled for boot
sudo systemctl is-enabled cloudflared.service

# Enable service to start on boot
sudo systemctl enable cloudflared.service

# Disable service from starting on boot
sudo systemctl disable cloudflared.service
```

## Troubleshooting

### Service Won't Start
1. Check status: `./scripts/services health`
2. View logs: `journalctl -u <service> -n 30`
3. Check systemd config: `systemctl show <service>`

### Services Not Restarting on Reboot
1. Verify enabled: `systemctl is-enabled <service>`
2. Check restart policy: `systemctl show <service> -p Restart`
3. Re-enable if needed: `sudo systemctl enable <service>`

### Docker Containers Not Starting
1. Check Docker is running: `docker ps`
2. Check container restart policies: `docker inspect <container> --format='{{.HostConfig.RestartPolicy}}'`
3. Check compose file: See deployment scripts in `platform/` directories

## File Locations

- **Scripts:** `/home/ec2-user/maimons-infra/scripts/services*`
- **Cloudflared Config:** `/etc/cloudflared/config.yml` (+ local fallback)
- **Alloy Config:** `/etc/alloy/config.alloy` (pulled from Grafana Cloud)
- **Alloy Env:** `/etc/systemd/system/alloy.service.d/env.conf`
- **Systemd Overrides:** `/etc/systemd/system/*/alloy.service.d/`

## Related Documentation

- [Alloy Integration](../platform/alloy/)
- [Cloudflare Tunnel Setup](../modules/cloudflare-tunnel/)
- [Application Deployment](../platform/)

---

**Last Updated:** 2026-09-03  
**Critical Services:** Cloudflared, Alloy, Docker
