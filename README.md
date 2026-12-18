### Building a Production-Grade Multi-Region Active-Active Failover E-Commerce Platform on AWS: Secure, Highly Available, Scalable, and Cost-Optimized.

How I built a resilient global e-commerce architecture using Terraform, WAF, Auto Scaling, and DynamoDB Global Tables

This is how real companies run a site that must stay up when an entire AWS region goes down.

A visitor in Accra, London, or New York hits the closest healthy region automatically. If `us-east-1` fails, traffic keeps serving from `eu-west-2`. Cart data is replicated globally. Infrastructure is fully deployed by terraform, secure, and cost-optimized.

Architecture
![AWS Multi-Region Active-Active Architecture](images/Active-Active-Failover2.jpg)

### Traffic Flow

1.  A user types `https://iamjossi.com` in browser.
2.  **Route 53** answers with the ALB IP of the lowest-latency healthy region. Health checks run every 30s. If one ALB is unhealthy, Route 53 stops returning it.
3.  **AWS WAF** inspects the request first — blocks common OWASP Top 10 attacks and rate-limits to 2000 requests / 5 min per IP.
4.  **Application Load Balancer (ALB)** terminates TLS on port 443 using the ACM certificate for `iamjossi.com` + `www.iamjossi.com`. HTTP on port 80 redirects to HTTPS.
5.  **ALB** forwards to the **Auto Scaling Group** target group in private subnets.
6.  **EC2 (Flask app)** serves the e-commerce site. It reads/writes cart data to DynamoDB via a **Gateway VPC Endpoint** — traffic never leaves the AWS network, no NAT charges for DynamoDB.
7.  **DynamoDB Global Table** `iamjossi-cart-orders` replicates writes bi-directionally between `us-east-1` and `eu-west-2` in under a second.
8.  **Auto Scaling** scales out +1 instance when CPU > 70% for 2 minutes, scales in -1 when CPU < 30%.

### Security — Best Practices

- **EC2 in private subnets only.** No public IPs. No SSH from internet. SSH only via SSM
- **Least-privilege IAM:** EC2 role can only `GetItem / PutItem / UpdateItem / Query / Scan` on `iamjossi-cart-orders`.
- **No long-lived secrets:** No AWS keys on EC2. IAM Role + Instance Profile only.
- **TLS** ACM `RSA_2048`, `ELBSecurityPolicy-TLS13-1-2-2021-06`, HSTS via redirect.
- **WAF in front of ALB:** AWS Managed Core Rule Set + SQLi + Known Bad Inputs + Rate Limit.
- **DynamoDB via Gateway Endpoint** — private, no NAT, no internet.

### High Availability

- 2 AZs per region, 2 EC2 min per region = **4 instances minimum** across 2 regions.
- ALB health checks: `/health` every 30s.
- Route 53 health checks fail over automatically.
- DynamoDB Global Table: multi-region active-active replication, automatic conflict resolution (last-writer-wins).
- ASG replaces unhealthy instances automatically.

### Cost Optimization 

This project is designed for cost optimization.

- **1 NAT Gateway per region, not 1 per AZ.** Saves ~66% on NAT cost. Trade-off accepted: if the NAT AZ fails, private instances in the other AZ lose internet for egress until NAT recovers. For a portfolio demo, this is the correct trade-off. For real prod with strict SLA, use 1 NAT per AZ.
- **t2.micro EC2** — Free Tier eligible, enough for Flask demo.
- **DynamoDB PAY_PER_REQUEST** — Pay only for reads/writes, no provisioned capacity wasted while idle.
- **Gateway VPC Endpoint for DynamoDB** — Free, and avoids NAT data-processing charges for DynamoDB traffic.
- **ALB** — One ALB per region handles TLS + routing.
- **CloudWatch Alarms only for scaling** — No expensive detailed monitoring, no extra log ingestion.

## Prerequisites

- AWS Account with Route 53 hosted zone for `iamjossi.com`
- Domain `iamjossi.com` — Name servers pointed to Route 53 (via HostAfrica in this project)
- Terraform 
- AWS CLI v2 configured
- Git

### Domain Setup (HostAfrica → Route 53)

1.  In AWS: Route 53 → Hosted Zones → Create for `iamjossi.com` → Copy the 4 NS records.
2.  In HostAfrica: Domain → `iamjossi.com` → Change Name Servers → Paste the 4 Route 53 NS values.
3.  Wait 10-60 min for propagation. Verify

## To Build This

# 1. Clone this repository, then run commands
- **cd Terraform-Bootstrap**

- **terraform init**

- **terraform validate**

- **terraform apply**
(This creates an s3 bucket to be used as terraform backend for the application)

# 2. Change Directory, then run commands
- **cd Active-Active-Failover**

- **terraform init -migrate-state**: (This migrates the state file to the s3 bucket created in Terrafrom-Bootstrap)

- **terraform validate**

- **terraform plan**

- **terraform apply**
(This deploys the infrastructure and application)

# 3. Testing The Application
Typed in www.iamjossi.com in the browser, an ecommerce website was displayed routed to the closest region of user (use your domain name)
Items were selected and saved in the database. Saved items were queried in the database.

# 4. Failover Test, run commands
1. Since user is closer to eu-west-2

aws autoscaling update-auto-scaling-group --auto-scaling-group-name iamjossi-euw2-asg --region eu-west-2 --min-size 0 --max-size 0 --desired-capacity 0

This command kills the application in eu-west-2 closer to the user and application fails over to us-east-1

After 5mins, refresh browser.

curl -s https://iamjossi.com/health

This command shows the region the application is being served from.

2. To restore the application in eu-west-2

aws autoscaling update-auto-scaling-group --auto-scaling-group-name iamjossi-euw2-asg --region eu-west-2 --min-size 1 --max-size 2 --desired-capacity 1

This command restores the application in eu-west-2 and user gets re-routed to eu-west-2 for low latency.

To confirm, use this command to check

curl -s https://iamjossi.com/health


# 5. To Destroy the Application After Testing
- **terraform destroy**
(This destroys the infrastructure and application)


- **cd Terraform-Bootstrap**


- **terraform destroy** (This destroys the s3 bucket used as terraform backend)
