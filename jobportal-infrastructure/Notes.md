Layer-1 : infra : GitHub Repo 
basement
pillers
slab
walls

Layer-2 : Application Specific : jobportal 

    ├── backend.tf
    ├── provider.tf
    ├── data.tf
    ├── variables.tf
    ├── iam.tf
    ├── security-groups.tf
    ├── alb.tf
    ├── ui.tf
    ├── api.tf
    ├── rds.tf
    ├── s3.tf
    ├── ecr.tf
    ├── secrets.tf
    ├── cloudwatch.tf
    └── outputs.tf


# Job Portal infrastructure choices

1. UI deployment

EC2 + Auto Scaling Group

2. API deployment

EC2 + Auto Scaling Group

3. Database

Amazon RDS MySQL

4. Load balancer

One public ALB for UI and API routing

5. EC2 operating system

Ubuntu 24.04 LTS

We'll build Layer 2 using the choices you confirmed:
- UI: Ubuntu EC2 instances in private Web subnets.
- API: Ubuntu EC2 instances in private App subnets.
- Database: Amazon RDS for MySQL in private DB subnets.
- Load balancer: One internet-facing Application Load Balancer (ALB), routing UI and API traffic.
- Deployment model: EC2 Launch Templates and Auto Scaling Groups across two Availability Zones.
