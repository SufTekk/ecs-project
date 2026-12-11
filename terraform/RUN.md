# How to run it (PowerShell)

## 0. Put the files in
Unzip into `C:\Users\moali\ecs-project\` so you get `ecs-project\terraform\...`
Overwrite when asked. Then delete any stray old .tf files outside `terraform\`.

## 1. Bootstrap: create the DNS zone (one time)
    cd C:\Users\moali\ecs-project\terraform\bootstrap
    terraform apply          # expect: 1 to add (the zone) -> yes
Copy the 4 name servers it prints.

## 2. Cloudflare: delegate "labs" to AWS (manual, one time)
Cloudflare -> sufyaanmoalim.co.uk -> DNS -> Records -> Add record, 4 times:
- Type: NS   Name: labs   Nameserver: ns-xxx.awsdns-xx.xxx   (one per server)
Check it worked (can take 5-30 min):
    nslookup -type=NS labs.sufyaanmoalim.co.uk 1.1.1.1
You should see the 4 awsdns servers.

## 3. Main project: init (connects to the S3 backend)
    cd ..                     # now in ecs-project\terraform
    terraform init
    terraform fmt -recursive
    terraform validate        # expect: Success! The configuration is valid.

## 4. Create ONLY the ECR repo first (chicken-and-egg: ECS needs an image to exist)
    terraform apply -target="module.ecr"
Copy `ecr_repository_url` from the output.

## 5. Push the image
    $REPO = "<paste ecr_repository_url>"
    aws ecr get-login-password --region eu-north-1 | docker login --username AWS --password-stdin $REPO.Split('/')[0]
    docker tag ecs-app:itools "${REPO}:latest"
    docker push "${REPO}:latest"

## 6. Everything else
    terraform plan            # read it! roughly 25 to add
    terraform apply           # ACM validation step may sit for a few minutes - normal

## 7. Test
    curl.exe -i https://tm.labs.sufyaanmoalim.co.uk/health
    curl.exe -I http://tm.labs.sufyaanmoalim.co.uk      # expect 301 -> https
Open https://tm.labs.sufyaanmoalim.co.uk in the browser -> padlock + IT-Tools.
Screenshots: ecs-10-terraform-apply.png, ecs-11-https-health.png, ecs-12-itools-live.png
(blur account ID!)

## 8. DESTROY (costs money every hour: ALB + Fargate + public IPs)
    terraform destroy         # main project only. NEVER destroy bootstrap.

## If something breaks
- ACM "still creating" > 15 min  -> Cloudflare NS records wrong (step 2)
- Service tasks keep stopping     -> ECS console -> Tasks -> Stopped -> reason; usually image not pushed (step 5)
- Target unhealthy               -> app must answer 200 on /health on 8080
- "Error acquiring the state lock" -> another apply running; wait, or `terraform force-unlock <ID>` if it crashed
