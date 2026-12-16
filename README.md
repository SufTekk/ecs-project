# ECS Fargate Platform with Terraform & GitHub Actions

A containerised Go service ([IT-Tools](https://github.com/CorentinTh/it-tools) frontend) deployed to **AWS ECS Fargate**, built entirely with **Terraform modules** and shipped through a **keyless GitHub Actions CI/CD pipeline** (OIDC).

Live (when deployed): `https://tm.labs.sufyaanmoalim.co.uk`

![Live site](screenshots/ecs-21-cd-live-site.png)

---

## Architecture

```
Browser
  │  DNS: Cloudflare delegates labs.* → Route 53 (4 NS records)
  ▼
Route 53 alias record ──► Application Load Balancer (2 AZs)
                              │  :80  → 301 redirect to :443
                              │  :443 → TLS ends here (ACM certificate)
                              ▼
                         Target group (HTTP :8080, target type ip, /health checks)
                              ▼
                         ECS Fargate task (Go binary, distroless, non-root)
                              ▲  security group: 8080 only from the ALB's SG
                              │
                         ECR (image tagged with the commit SHA)
```

## What's in the repo

| Path | What it is |
|---|---|
| `app/` | Go service + 3-stage Dockerfile (Node builds frontend → Go compiles binary → distroless runs it) |
| `terraform/bootstrap/` | Long-lived resources: S3 state bucket, Route 53 `labs` zone, GitHub OIDC role. Applied once, never destroyed |
| `terraform/` | Root module wiring 5 modules together, plus remote S3 backend |
| `terraform/modules/` | `ecr`, `vpc`, `acm`, `alb`, `ecs` |
| `.github/workflows/ci.yml` | CI on every push to main |
| `.github/workflows/cd.yml` | Manual deploy / destroy |
| `screenshots/` | Evidence at each stage |

## Key design decisions

**Docker: 1.43 GB → 37 MB**
- 3-stage build; the final image is `distroless/static:nonroot` with a single static Go binary (`CGO_ENABLED=0`).
- The frontend is baked into the binary with `go:embed`, and an SPA fallback handler serves `index.html` for client-side routes.
- No shell, no package manager and no root user means a tiny attack surface. The app listens on 8080 because non-root can't bind below 1024.

**Terraform**
- **Bootstrap pattern:** the state bucket can't store the state of its own creation, so it lives in a separate config with local state.
- **Remote state:** S3 with versioning (roll back a bad state), encryption, public access blocked, and native locking (`use_lockfile`, no DynamoDB needed).
- **Modules** pass outputs into inputs (e.g. the ALB's security group ID → ECS), which also sets the build order.
- **No NAT gateway** (saves ~$35/month): tasks run in public subnets with public IPs, but their security group only accepts 8080 from the ALB.

**Networking & TLS**
- Only the `labs` subdomain is delegated to Route 53, so the main domain on Cloudflare is never touched.
- ACM certificate validated automatically through a DNS record Terraform creates.
- TLS terminates at the ALB; HTTP redirects to HTTPS.

**Reliability**
- ALB health checks on `/health`.
- ECS deployment circuit breaker rolls back failing deployments.

## CI/CD (keyless)

GitHub Actions authenticates to AWS with **OIDC**: GitHub presents a signed token, AWS checks the `aud` and `sub` claims against the role's trust policy, and returns credentials that expire in about an hour. **No AWS keys are stored anywhere.**

The role trusts only this repo's `main` branch and has PowerUserAccess plus IAM scoped to `ecs-app-*` roles, so the pipeline can't escalate its own permissions.

**CI (every push to main)**
1. Build the Docker image, tagged with the commit SHA
2. `terraform fmt -check`, `init`, `validate`, `plan`

**CD (manual: deploy or destroy)**
1. `terraform apply -target=module.ecr` (the image needs a registry first)
2. Build and push the image tagged with the commit SHA
3. `terraform apply` with that exact tag
4. `aws ecs wait services-stable`
5. `curl /health` until it returns 200, otherwise the run fails

A separate **destroy** job tears everything down so nothing runs up a bill.

## Problems I hit (and how I fixed them)

| Problem | Root cause | Fix |
|---|---|---|
| First request after deploy returned **503** | DNS, TLS and the ALB were fine; the task hadn't passed its health checks yet | Waited for 2 healthy checks; CD now waits for the service to stabilise before the health gate |
| OIDC login: **Not authorized to perform sts:AssumeRoleWithWebIdentity** | GitHub sent the immutable-ID subject (`repo:Owner@id/repo@id:...`); the trust policy expected names only | Decoded the token claims in a debug step and matched the trust policy to them |
| `docker login` to ECR returned **400** | PowerShell mangled the piped password | Passed the token directly instead of piping |

## What I'd improve next

- Private subnets with VPC endpoints, so tasks have no public IPs
- A GitHub environment with required approval before `apply`
- CloudWatch alarms on 5xx errors and unhealthy targets, plus ECS autoscaling

## Run it yourself

```bash
# once
cd terraform/bootstrap && terraform init && terraform apply
# add the printed NS records for "labs" in your DNS provider

# then use the GitHub Actions "CD" workflow → deploy / destroy
```

## Credits

Frontend: [IT-Tools](https://github.com/CorentinTh/it-tools) by Corentin Thomasset, licensed under **GPL-3.0**. Used unmodified and built from a pinned release.
