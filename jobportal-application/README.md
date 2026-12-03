# Layer 3 — Job Portal Application Deployment (`jobportal-application/`)

Deploys the **DB (`db/init.sql`)**, **API (FastAPI + Uvicorn)**, and **UI (Nginx static site)** onto the **Layer-2** infrastructure (`jobportal-infrastructure/`) built on top of **Layer-1** (`iac/`) using **AWS CodeBuild**, **Amazon S3**, **AWS Secrets Manager**, and **AWS Systems Manager (SSM) Run Command**.

---

## 3-Layer End-to-End Architecture

```mermaid
flowchart TB
    subgraph L1["Layer 1 - Network Foundation (iac/)"]
        CB1["CodeBuild: iac/buildspec-infra-layer-1.yml"]
        VPC["VPC 10.0.0.0/16 | 2 Public Subnets | 6 Private Subnets (web, app, db) | NAT GW | Bastion"]
        CB1 --> VPC
    end

    subgraph L2["Layer 2 - Application Infra (jobportal-infrastructure/)"]
        CB2["CodeBuild: jobportal-infrastructure/buildspec-layer-2.yml"]
        ALB["Public ALB (cloudbinary-dev-jobportal-alb :80)"]
        UI_ASG["Private UI ASG (cloudbinary-dev-jobportal-ui-asg :80)"]
        API_ASG["Private API ASG (cloudbinary-dev-jobportal-api-asg :8000)"]
        RDS[("Private RDS MySQL 8 (cloudbinary-dev-jobportal-mysql :3306)")]
        SM["AWS Secrets Manager (RDS Master Credentials)"]
        CB2 --> ALB & UI_ASG & API_ASG & RDS & SM
    end

    subgraph L3["Layer 3 - Application Deployment (jobportal-application/)"]
        CB_DB["CodeBuild DB: buildspec-db.yml"]
        CB_API["CodeBuild API: buildspec-api.yml"]
        CB_UI["CodeBuild UI: buildspec-ui.yml"]
        S3[("Amazon S3 Artifacts<br/>artifacts/dev/jobportal/{db,api,ui}/")]
        SSM["AWS SSM Run Command (No SSH)"]
    end

    CB_DB & CB_API & CB_UI -->|"Upload versioned .zip + SHA256SUMS"| S3
    S3 -->|"Presigned URLs"| SSM
    SM -.->|"DB Credentials"| SSM
    SSM -->|"1. migrate.sh -> init.sql"| API_ASG
    SSM -->|"2. api/deploy.sh -> /opt/jobportal-api"| API_ASG
    SSM -->|"3. ui/deploy.sh -> /var/www/jobportal"| UI_ASG

    ALB -->|"Default /"| UI_ASG
    ALB -->|"/api/*"| API_ASG
    API_ASG -->|"TCP 3306"| RDS
```

---

## Folder Layout (`jobportal-application/`)

| Path | Description |
|---|---|
| `config.env` | Shared settings (`us-east-1`, `dev`, `jobportal`, Layer-2 ALB/ASG/RDS names, S3 artifact bucket) |
| `ui/` | Frontend static files (`index.html`, `styles.css`, `app.js`) + `nginx.conf` (`/var/www/jobportal`) |
| `api/` | FastAPI backend (`app.py` with both `/health` for ALB TG and `/api/health`, `requirements.txt`, `jobportal-api.service`) |
| `db/` | `init.sql` (idempotent MySQL schema for RDS `jobportal` database) |
| `deployment/common.sh` | Shared helper functions run on EC2 instances via SSM |
| `deployment/ui/deploy.sh` | Deploys UI to `/var/www/jobportal` and reloads Nginx on every UI ASG instance |
| `deployment/api/deploy.sh` | Stops Layer-2 placeholder `jobportal-health`, deploys FastAPI to `/opt/jobportal-api`, writes `.env`, restarts `jobportal-api` |
| `deployment/db/migrate.sh` | Runs `db/init.sql` against private RDS MySQL from an API ASG instance using PyMySQL |
| `scripts/build-{db,api,ui}.sh` | Validates, packages `.zip` + `SHA256SUMS` + `manifest.json`, and uploads to S3 |
| `scripts/deploy-{db,api,ui}.sh` | Resolves ASG instances, RDS endpoint & Secrets Manager credentials, presigned S3 URLs, and runs SSM commands |
| `scripts/smoke-test.sh` | Verifies ALB Target Group health and tests `/`, `/api/health`, and `/api/tasks` |
| `buildspecs/` | Individual (`buildspec-db.yml`, `buildspec-api.yml`, `buildspec-ui.yml`) and combined (`buildspec-all.yml`) CodeBuild specs |

---

## CodeBuild Execution Order (All 3 Layers)

Create CodeBuild projects pointing to GitHub branch **`jobportal`** in region **`us-east-1`**:

| Order | Layer | CodeBuild Project (Suggested Name) | Buildspec Path |
|---|---|---|---|
| **1** | Layer 1 (Network) | `jobportal-layer1-network` | `iac/buildspec-infra-layer-1.yml` |
| **2** | Layer 2 (App Infra) | `jobportal-layer2-infra` | `jobportal-infrastructure/buildspec-layer-2.yml` |
| **3a** | Layer 3 (All-in-One) | `jobportal-layer3-app-all` | `jobportal-application/buildspecs/buildspec-all.yml` |
| **3b** *(or separate jobs)* | Layer 3 (DB) | `jobportal-layer3-db` | `jobportal-application/buildspecs/buildspec-db.yml` |
| **3c** | Layer 3 (API) | `jobportal-layer3-api` | `jobportal-application/buildspecs/buildspec-api.yml` |
| **3d** | Layer 3 (UI + Smoke Test) | `jobportal-layer3-ui` | `jobportal-application/buildspecs/buildspec-ui.yml` |

### Required CodeBuild Service Role Permissions (for Layer 3)
- **S3**: `s3:GetObject`, `s3:PutObject`, `s3:ListBucket` on `arn:aws:s3:::cloudbinary-dev-jobportal-tfstate-2026` (or your `ARTIFACT_BUCKET`)
- **Auto Scaling / ELBv2**: `autoscaling:DescribeAutoScalingGroups`, `elasticloadbalancing:DescribeLoadBalancers`, `elasticloadbalancing:DescribeTargetGroups`, `elasticloadbalancing:DescribeTargetHealth`
- **RDS & Secrets Manager**: `rds:DescribeDBInstances`, `secretsmanager:GetSecretValue` (for RDS managed master secret)
- **SSM**: `ssm:SendCommand`, `ssm:GetCommandInvocation`
