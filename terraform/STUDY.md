# Study sheet: explain it like an interview

## The 30-second pitch
"I deployed a containerised Go service to ECS Fargate with Terraform, split into
5 reusable modules. Traffic goes Route 53 -> an internet-facing ALB that terminates
TLS with an ACM cert -> Fargate tasks in a VPC, pulling a 37 MB distroless image from
ECR. State is remote in S3 with versioning, encryption and native S3 locking, created by
a separate bootstrap config. The tasks' security group only accepts traffic from the ALB."

## Request journey (say it out loud)
1. Browser asks DNS for tm.labs.sufyaanmoalim.co.uk
2. Cloudflare: "labs is handled by AWS" (NS delegation) -> Route 53
3. Route 53 alias record -> ALB
4. ALB on 443: TLS ends here (ACM cert), forwards plain HTTP to target group on 8080
5. Target group -> Fargate task IP (target_type = ip)
6. Go app answers; ALB keeps checking /health

## File by file
| File | One-liner |
|---|---|
| bootstrap/ | Created once: state bucket + DNS zone. Its own state is local. |
| backend.tf | Where state lives (S3) + locking. No variables allowed here. |
| versions.tf | Pins Terraform >= 1.10 and AWS provider ~> 5.0; default tags. |
| variables.tf | Inputs with defaults (region, names, port 8080, image tag). |
| main.tf | Conductor: calls modules, passes outputs of one into inputs of another. |
| outputs.tf | Prints URL + ECR repo after apply. |
| modules/ecr | Private image registry, scan on push, keep last 10 images. |
| modules/vpc | Network, internet gateway, 2 public subnets in 2 AZs, route table. |
| modules/acm | Cert + DNS validation record + wait until issued. |
| modules/alb | ALB, its SG, target group (/health), 80->443 redirect, 443 HTTPS listener. |
| modules/ecs | Cluster, logs, execution role, task SG, task definition, service. |

## Quiz yourself (answers below - cover them!)
1. Why is bootstrap separate from the main project?
2. Why is the Route 53 zone in bootstrap, not the main project?
3. `data` vs `resource`?
4. Why 2 subnets?
5. What makes a subnet "public"?
6. Why no NAT gateway, and what's the trade-off?
7. Why does the ACM module output from the *validation* resource?
8. Where does TLS end, and why does the app stay on 8080?
9. Why `target_type = "ip"`?
10. Execution role vs task role?
11. Why no container healthCheck in the task definition?
12. What stops someone hitting the task directly on its public IP?
13. Why `terraform apply -target=module.ecr` first?
14. What does the deployment circuit breaker do?
15. What does `use_lockfile` prevent?
16. `~> 5.0` means?
17. Why `depends_on = [module.alb]` on ECS?

## Answers
1. Chicken-and-egg: the bucket that stores state can't be in the state it stores. And it should never be destroyed.
2. Destroying/recreating a zone gives new name servers -> you'd redo Cloudflare every time.
3. data = read something that exists; resource = create/manage it.
4. An ALB requires subnets in at least 2 AZs (high availability).
5. A route table sending 0.0.0.0/0 to an internet gateway.
6. NAT ~ $35+/month idle. Trade-off: tasks have public IPs; locked down by SG. Production: private subnets + NAT or VPC endpoints.
7. So anything using the ARN waits until the cert is actually Issued.
8. At the ALB (443). App runs as non-root, can't bind <1024, and doesn't need to handle certs.
9. Fargate has no EC2 instance; each task has its own ENI/IP (awsvpc).
10. Execution role = ECS uses it to pull image + write logs. Task role = your app calls AWS APIs. Our app doesn't, so none.
11. Distroless has no shell/curl; ALB health check covers it.
12. Task SG only allows 8080 from the ALB's security group.
13. ECS needs an image in ECR to start; the repo must exist before you can push.
14. Repeated failed deploy -> stops and rolls back to last working task definition.
15. Two applies writing state at once and corrupting it.
16. Any 5.x version, never 6.0 (majors can break things).
17. The target group must be attached to a listener before an ECS service can register with it.
