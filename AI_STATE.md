# AI_STATE.md

Shared context for AI tools working on this project.

## Project Purpose & Stack

**Purpose:** Shared infrastructure hosting multiple applications behind a Cloudflare Tunnel with Zero Trust access control, deployed on EC2 with Infrastructure as Code.

**Stack:**
- **IaC:** Terraform (AWS + Cloudflare)
- **Compute:** EC2 (t8i.small, 2 GB RAM + 2 GB swap file, swappiness 10, 50 GB root, eu-central-1)
- **Container:** Docker Compose
- **Networking:** Cloudflare Tunnel + DNS + Zero Trust Access
- **CI/CD:** GitHub Actions with OIDC role assumption
- **Secrets:** AWS Secrets Manager (KMS-encrypted)
- **Monitoring:** Grafana Cloud (Alloy agent for metrics + logs)

## Key File Map

| Path | Purpose |
|------|---------|
| `environments/prod/` | Canonical production Terraform root |
| `environments/prod/local.auto.tfvars` | Service definitions (hostname, port, access control) |
| `modules/cloudflare-tunnel/` | Cloudflare Tunnel & ingress rules |
| `modules/identity/` | GitHub OIDC provider + IAM roles |
| `platform/alloy/` | Grafana Alloy config & deployment for Grafana Cloud |
| `ADDING_SERVICES.md` | Guide for adding new apps |
| `scripts/infra` | Operator CLI run from laptop; runs commands on the EC2 host via SSM (`services`, `host`, `restart`, `exec`, `ssh`). Service registry is a hardcoded `case` table in the script |

## Active Conventions

### Service Definition
Services are defined in `local.auto.tfvars` under the `services` map. Each service creates:
- Cloudflare DNS CNAME record (proxied through edge)
- Cloudflare Zero Trust Access application (email-based auth)
- Tunnel ingress rule (hostname → http://127.0.0.1:port)

### Port Assignment
- Ports 3000-3999 are reserved for applications
- Port 20241 reserved for tunnel metrics
- All apps bind to 127.0.0.1 (localhost only, Cloudflare accesses via tunnel)

### Terraform State
- State stored in S3 with versioning + encryption
- State locking via DynamoDB
- Local backend file: `environments/prod/terraform.tfstate`
- NEVER commit state files to git

### GitHub Actions OIDC
- GitHub OIDC provider thumbprint: `227203b5317f3818cab5b5ce596132bf36748c0e`
- Trust policy requires subject: `repo:maimon33/maimons-infra:*`
- Workflow audience: `sts.amazonaws.com`
- Role: `maimons-infra-github-ssm` for deployment

### Cloudflare Configuration
- Zones: maimons.dev (6f74b16f5d9fbaa7ec6c57253dc321e8) + maimons.org (92a1c8a20c71677cd317fdb47533b46d)
- Tunnel: cloudflared on EC2 running as systemd service
- Tunnel config: `/etc/cloudflared/config.yml` (local file, remote API config as fallback)
- Session duration: 720 hours (30 days) for Cloudflare Access
- DNS records must be "proxied" (orange cloud) to route through Cloudflare edge

### Deployment Pattern
1. Push to main → GitHub Actions triggers
2. Action assumes OIDC role → uploads image to ECR
3. Action runs SSM command on EC2 → Docker pull & restart
4. Health checks verify deployment → rollback on failure

## Current Status

**Working:**
- ✅ Cloudflare Tunnel routing (mosar.maimons.org + app services)
- ✅ Cloudflare Zero Trust Access (email-based auth)
- ✅ GitHub OIDC role assumption
- ✅ Docker Compose deployments on EC2
- ✅ Terraform state management

**Recent Changes:**
- Removed local monitoring stack (Prometheus, Grafana, cAdvisor)
- Removed monitoring app service from Terraform
- Deployed Grafana Alloy agent to forward metrics/logs to Grafana Cloud

**Known Issues:**
- Terraform state lock sometimes sticks (use `-lock=false` for manual runs, only SSM/GitHub Actions should touch state)
- Cloudflare DNS records occasionally show as proxied=false after Terraform apply (update manually in CF dashboard if needed)

## Relevant Decisions

1. **Centralized service configuration** - All ingress rules and routing defined in maimons-infra Terraform, not distributed across repos. Keeps infrastructure as single source of truth.

2. **Local cloudflared config fallback** - Tunnel ingress rules defined in both Terraform API + local `/etc/cloudflared/config.yml` to survive remote API outages.

3. **Localhost-only binding** - Apps only accessible via Cloudflare tunnel (127.0.0.1), never exposed directly. Security group only allows Cloudflare IPs.

4. **Session-based access** - Cloudflare Access provides auth layer, no app-level auth required for simple services.

## Session Log

### 2026-10-11 — Added `scripts/infra` operator CLI
- **What:** Laptop-side CLI that runs commands on the EC2 host through SSM `send-command`; `infra ssh` uses `start-session`. Host-level commands delegate to the existing on-host `scripts/services`.
- **Registry:** Services are hardcoded in `scripts/infra` (`app_info`, `CORE_SERVICES`, `APP_SERVICES`). When adding an app, update both `local.auto.tfvars` and this script.
- **Host:** `i-0103a5cecf6618658` (`maimons-infra-host`, eu-central-1, running). Verified via AWS profile `maimon`. `platform/alloy/deploy.sh` still points at `i-0514c3cee4f0f8b26`, which does not exist in this account.
- **Open:** Live instance is `t3.medium`, but `local.auto.tfvars` declares `t3.large`. Not yet run end-to-end over SSM.

### 2026-09-03 — Migrated monitoring to Grafana Cloud with Alloy
- **Removed:** Local monitoring stack (Prometheus, Grafana, cAdvisor, docker-proxy)
- **Removed:** Monitoring app service from Terraform (monitor.maimons.dev)
- **Added:** Grafana Alloy deployment with Grafana Cloud integration
- **Files:** 
  - Deleted `platform/grafana/` and `platform/monitoring/`
  - Created `platform/alloy/.env` with Grafana Cloud credentials
  - Created `platform/alloy/deploy.sh` for instance deployment
- **Deployment:** Run `./platform/alloy/deploy.sh` to install Alloy agent on EC2
- **Config:** Alloy pulls configuration from Grafana Cloud Fleet Management (not from local file)

### 2026-08-20 — Fixed blocking findings on the iam-users branch
- **Critical:** `modules/iam-users` indexes `var.secret_arns` by service name, but `module.data.secret_arns` is keyed by logical secret name (`<service>/runtime`). Remapped at the module call in `environments/prod/main.tf`; added the missing `mosar/runtime` entry to `service_secret_names`. `terraform plan` now runs clean.
- **Hardening:** `mosar-deploy.json` — `ssm:SendCommand` scoped to instance + `AWS-RunShellScript` document (status actions stay `*`, invocation ARNs aren't knowable); S3 object reads narrowed to the `mosar/` prefix.
- **Rotation:** `aws_iam_access_key.service_key` now uses `create_before_destroy`; `docs/IAM_USER_POLICIES.md` rotation steps corrected (`terraform apply -replace`, `update-access-key --status Inactive` vs `delete-access-key`) and CI region fixed to `eu-central-1`.
- **Open:** `s3:ListBucket` is still bucket-wide (bucket ARN is required for the action); an `s3:prefix` condition would be needed to constrain listing too.

### 2026-08-12 — Fixed GitHub OIDC role assumption for deployments
- **Problem:** GitHub Actions workflow couldn't assume IAM role despite correct trust policy configuration
- **Root cause:** OIDC provider had invalid thumbprint (all F's) instead of GitHub's actual certificate thumbprint
- **Solution:** 
  - Added correct thumbprint `227203b5317f3818cab5b5ce596132bf36748c0e` to Terraform code
  - Updated workflow to explicitly set `audience: sts.amazonaws.com`
  - Modified trust policy to use `job_workflow_ref` condition for flexibility
  - Recreated OIDC provider with correct config
- **Outcome:** Workflow should now successfully assume role and deploy services
- **Follow-up:** Test deployment workflow on next push to main

### 2026-08-11 — Added Cloudflare Access and session configuration
- **Change:** Updated monitoring app to require email authentication + extended session to 30 days
- **Files:** `environments/prod/cloudflare-access.tf`, `modules/cloudflare-tunnel/main.tf`
- **Status:** Waiting for Terraform apply (stuck on pre-existing resources, not blocking)

### 2026-08-09 — Initial deployment of complete infrastructure
- **Completed:** EC2 instance + Cloudflare Tunnel + monitoring + mosar services
- **Services:** monitoring.maimons.dev (port 3000) + mosar.maimons.org (port 3001)
- **Status:** Infrastructure working, services accessible with Cloudflare Access auth

### 2026-11-30 — cookbook runtime secret; monitoring ECR repo removed
- `local.auto.tfvars`: `service_secret_names += "cookbook/runtime"`; targeted apply created `/platform/prod/cookbook/runtime` and updated `module.identity.aws_iam_role_policy.host`.
- The host-policy target drags in `module.data.aws_ecr_repository.service["monitoring"]` destroy (key no longer in `services`); user approved deleting it — images batch-deleted first (no `force_delete`), repo destroyed.
- `modules/identity`: added `s3:ListBucket` + bucket ARN for `maimons-infra` to match the live policy (deploy-service.yml "sync" mode needs it). Live had it; code didn't.
- `-exclude` is not available in Terraform 1.10–1.17.2. TF 1.17.2 installed via tfenv but default stays 1.10.0.
- Remaining monitoring leftovers in state: DNS record, SSM contract params, `/platform/prod/monitoring/runtime` secret, deployment role.

### 2026-12-02 — cookbook Access: two more admins
- `local.auto.tfvars` (gitignored) cookbook `access_emails`: two admins added (3 emails total). Applied with `-target='module.cloudflare.cloudflare_zero_trust_access_application.site["cookbook"]'` (1 change, plan JSON checked: only `policies[].include` differed). Re-plan: no changes.
- Full plan is NOT safe to apply: 11 add / 3 change / 9 destroy (monitoring DNS, SSM params, secret, deploy role; EC2 root volume; new IAM users; dmarcer/kubeman Access apps), and it errors in `modules/iam-users` (`templatefile` for `cookbook-deploy.json`, missing policy file / key).


### 2026-12-02 — Prod aligned with live; full plan is clean
- tfvars now match live: `instance_type = t3.medium`, `root_volume_size = 50` (AWS can't shrink EBS; `variables.tf` defaults still say t3.large/30).
- Removed the `module.iam_users` call, its outputs and unused locals; `state rm` done (its users were already gone from AWS). `modules/iam-users/` remains but is unused.
- Imported the hand-made `mosar` IAM user (2 inline policies, `maimons-infra` attachment) into `environments/prod/iam-mosar.tf`. Note `mosar-ecr` grants `ecr:*` and `kms:*` on `*`.
- Destroyed monitoring leftovers: DNS record, SSM params, deploy role, `/platform/prod/monitoring/runtime` secret (30-day recovery window). Removed the stale monitoring DNS `import` block.
- Created Access apps for dmarcer and kubeman (they were public). Created the cookbook SSM contract params. Host `Services` tag now includes kubeman.
- `terraform plan`: No changes. The full plan is now safe to apply.
- Unmanaged live leftover: Cloudflare Access app "Monitoring Dashboard" (monitor.maimons.dev), which no longer has a DNS record.
### 2026-12-03 — Removed dead monitoring deploy path
- Deleted `deploy-monitoring.sh`, `.github/workflows/deploy-monitoring.yml`, `docs/monitoring.md` and the `monitoring` entries in `deploy.sh`/README; `platform/monitoring` and its ECR repo were already gone (2026-11-30). Platform monitoring is Grafana Cloud via Alloy.
- No `monitor.maimons.dev` references remain in `*.tf`/`*.tfvars`.

### 2026-12-09 — Host downsized to t8i.small with swap; container memory caps
- Instance `t3.medium` → `t8i.small` (2 GB, x86, same AMI/disk). tfvars (gitignored) and `environments/prod/variables.tf` default updated; `terraform plan` clean. Cost ~$35 → ~$21/month
- 2 GB `/swapfile` + `vm.swappiness=10` (`/etc/sysctl.d/99-swap.conf`, fstab). Done live over SSM and added to `modules/compute/user-data.sh` (user_data is in `ignore_changes`, so no replacement)
- Every container is now memory-capped: mosar 768m (mosar repo `docker-compose.prod.yml`), kubeman 256m / shell 384m / gateway, aws, bootstrap 128m (kube-man `compose.prod.yml`); platform containers were already 512m
- Pre-change 4-week peak was ~29% of 4 GB (~1.1 GB), except a 73% spike on 2026-12-08 ~17:00 UTC from mosar's in-app JSON backup, which has since been disabled
- The `terraform apply` failed mid-way on a local DNS error after stopping the host; type change and start were finished with the AWS CLI. If an apply dies after "stop", check the instance isn't left stopped
- Rollback: `modify-instance-attribute` back to t3.medium (stop/start). AWS Backup AMI `ami-096ec97bca37fdfa3` (2026-12-09 02:14 UTC) predates all of this
- Elastic IP removed (resource, association and `elastic_ip` outputs; `direct_origin_ip` in `modules/cloudflare` now defaults to null). It only fed A records for a tunnel-less setup; DNS uses the tunnel CNAME. Host now uses an auto-assigned public IP that changes on stop/start; nothing depends on it. Setting `tunnel_cname = null` would now need an origin IP passed in again

### 2026-12-27 — Backups moved to an unlocked vault, 7-day retention
- `modules/backup`: new `maimons-infra-daily` vault (no lock) is the daily plan's target; `retention_days` default 35 → 7. Only the host instance is selected: its AMI already includes the data volume (`/dev/sdf`).
- `maimons-infra-platform` vault stays in code: its lock (35-day minimum) is permanent since 2026-08-13, so `min_retention_days` is hardcoded and must not follow `retention_days`. Its recovery points expire by themselves, the last around 2027-01-30.
- The broken DLM policy `policy-0d4f6be3f0946bb48` was never in Terraform; deleted with the AWS CLI. No DLM policies remain.
- `modules/identity`: added `maimon33/do` to the `maimons-infra-github-ssm` trust policy; it was live but missing from code. Applied; full `terraform plan` shows no changes.
- Follow-up: confirm the first recovery point lands in `maimons-infra-daily` after the next 02:00 UTC run.
