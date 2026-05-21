# 🚀 Complete Setup Guide — Crypto Sentiment & Price Ticker DevOps Pipeline

This guide walks you through **every single step** to set up a fully automated CI/CD and monitoring pipeline for the Crypto Sentiment & Price Ticker application using Git, GitHub, Docker, Jenkins, Terraform, AWS Elastic Beanstalk, Prometheus, and Grafana.

---

## Table of Contents

1. [Architecture Overview](#1-architecture-overview)
2. [Prerequisites](#2-prerequisites)
3. [Project Structure](#3-project-structure)
4. [Step 1 — Configure Your Variables](#step-1--configure-your-variables)
5. [Step 2 — Provision AWS Infrastructure with Terraform](#step-2--provision-aws-infrastructure-with-terraform)
6. [Step 3 — Set Up the DevOps Stack on EC2](#step-3--set-up-the-devops-stack-on-ec2)
7. [Step 4 — Configure Jenkins](#step-4--configure-jenkins)
8. [Step 5 — Configure GitHub Webhook](#step-5--configure-github-webhook)
9. [Step 6 — Create the S3 Deployment Bucket](#step-6--create-the-s3-deployment-bucket)
10. [Step 7 — Test the Full Pipeline](#step-7--test-the-full-pipeline)
11. [Step 8 — Access Grafana Dashboard](#step-8--access-grafana-dashboard)
12. [Step 9 — Update Prometheus Target](#step-9--update-prometheus-target)
13. [Troubleshooting](#troubleshooting)
14. [Cleanup / Teardown](#cleanup--teardown)

---

## 1. Architecture Overview

```
Developer → Git Push → GitHub → Webhook → Jenkins (EC2)
                                              │
                                    ┌─────────┴──────────┐
                                    ▼                    ▼
                             Docker Build          Docker Push
                                                   (Docker Hub)
                                                        │
                                                        ▼
                                              AWS Elastic Beanstalk
                                              (Docker Container)
                                                        │
                                              ┌─────────┴──────────┐
                                              ▼                    ▼
                                         Prometheus ──────── Grafana
                                        (Scrapes /metrics)   (Dashboard)
```

**All components run on AWS:**
- **Elastic Beanstalk**: Hosts the FastAPI crypto application in a Docker container.
- **EC2 Instance (t3.micro)**: Runs Jenkins, Prometheus, and Grafana via Docker Compose.

---

## 2. Prerequisites

Before you begin, ensure you have the following installed and configured on your local machine:

### 2.1 Local Tools

| Tool | Version | Install Command / Link |
|------|---------|----------------------|
| **Git** | 2.x+ | `brew install git` (macOS) |
| **Docker** | 24.x+ | [Docker Desktop](https://docs.docker.com/desktop/install/mac-install/) |
| **Terraform** | 1.5+ | `brew install terraform` |
| **AWS CLI** | 2.x+ | `brew install awscli` |

### 2.2 Accounts & Credentials

| Service | What You Need |
|---------|--------------|
| **AWS Account** | Active account with billing enabled |
| **AWS IAM User** | Programmatic access with `AdministratorAccess` (or scoped policy — see below) |
| **Docker Hub Account** | Free account at [hub.docker.com](https://hub.docker.com) |
| **GitHub Account** | Repository for this project |

### 2.3 AWS IAM Minimum Permissions

If you don't want to use `AdministratorAccess`, create an IAM user with these managed policies:
- `AmazonEC2FullAccess`
- `AWSElasticBeanstalkFullAccess`
- `AmazonS3FullAccess`
- `IAMFullAccess`
- `AmazonVPCFullAccess`

### 2.4 Configure AWS CLI

```bash
aws configure
```

Enter when prompted:
```
AWS Access Key ID:     <YOUR_ACCESS_KEY>
AWS Secret Access Key: <YOUR_SECRET_KEY>
Default region name:   us-east-1
Default output format: json
```

### 2.5 AWS Key Pair

You must have an existing EC2 Key Pair in `us-east-1`. If you don't have one:

```bash
aws ec2 create-key-pair \
    --key-name crypto-devops-key \
    --query 'KeyMaterial' \
    --output text > crypto-devops-key.pem

chmod 400 crypto-devops-key.pem
```

> ⚠️ **Save this `.pem` file securely** — you'll need it to SSH into the DevOps EC2 instance.

---

## 3. Project Structure

After setup, your project will look like this:

```
crypto/
├── app.py                          # FastAPI application
├── requirements.txt                # Python dependencies
├── Dockerfile                      # Multi-stage Docker build
├── .dockerignore                   # Docker build context exclusions
├── Dockerrun.aws.json              # Elastic Beanstalk Docker config
├── Jenkinsfile                     # CI/CD pipeline definition
├── setup.md                        # This file
├── terraform/
│   ├── main.tf                     # AWS infrastructure definitions
│   ├── variables.tf                # Configurable parameters
│   └── outputs.tf                  # Terraform output values
└── devops-stack/
    ├── docker-compose.yml          # Jenkins + Prometheus + Grafana
    ├── prometheus.yml              # Prometheus scrape config
    └── grafana/
        ├── datasources/
        │   └── datasource.yml      # Auto-provisioned Prometheus datasource
        └── dashboards/
            ├── dashboards.yml      # Dashboard provisioning config
            └── dashboard.json      # Pre-built Grafana dashboard
```

---

## Step 1 — Configure Your Variables

### 1.1 Terraform Variables

Open `terraform/variables.tf` and review the defaults. Then create a `terraform/terraform.tfvars` file:

```bash
cd terraform
cat > terraform.tfvars << 'EOF'
# ── Required ──
ssh_key_name = "crypto-devops-key"     # Your existing AWS Key Pair name

# ── Optional Overrides ──
# aws_region          = "us-east-1"
# devops_instance_type = "t3.micro"
# eb_instance_type     = "t3.micro"
# app_name             = "crypto-ticker"
# eb_environment_name  = "crypto-ticker-env"
EOF
```

### 1.2 Docker Hub Image Name

Update the Docker Hub image name in **three files**. Replace `yourdockerhubusername` with your actual Docker Hub username:

**File 1 — `Jenkinsfile`** (line ~13):
```groovy
DOCKER_IMAGE = 'yourdockerhubusername/crypto-ticker'
```

**File 2 — `Dockerrun.aws.json`**:
```json
"Name": "yourdockerhubusername/crypto-ticker:latest"
```

**File 3 — `terraform/variables.tf`** (the `docker_image` variable default):
```hcl
default = "yourdockerhubusername/crypto-ticker:latest"
```

---

## Step 2 — Provision AWS Infrastructure with Terraform

### 2.1 Initialize Terraform

```bash
cd terraform
terraform init
```

Expected output:
```
Terraform has been successfully initialized!
```

### 2.2 Preview the Infrastructure

```bash
terraform plan
```

Review the output carefully. You should see resources for:
- 1 EC2 Instance (DevOps server)
- 1 Elastic Beanstalk Application + Environment
- 2 Security Groups
- IAM Roles and Instance Profiles

### 2.3 Apply (Create Resources)

```bash
terraform apply
```

Type `yes` when prompted. This will take **3–5 minutes**.

### 2.4 Note the Outputs

After apply completes, Terraform will print output values:

```
devops_server_public_ip = "54.123.45.67"
elastic_beanstalk_url   = "crypto-ticker-env.us-east-1.elasticbeanstalk.com"
devops_jenkins_url      = "http://54.123.45.67:8080"
devops_grafana_url      = "http://54.123.45.67:3000"
devops_prometheus_url   = "http://54.123.45.67:9090"
```

> 📝 **Save these values!** You'll need them throughout the rest of the setup.

---

## Step 3 — Set Up the DevOps Stack on EC2

### 3.1 SSH into the DevOps EC2 Instance

```bash
ssh -i /path/to/crypto-devops-key.pem ec2-user@<DEVOPS_SERVER_PUBLIC_IP>
```

> ⚠️ Wait **2–3 minutes** after `terraform apply` for the EC2 user data script to finish installing Docker and Git.

### 3.2 Verify Docker is Running

```bash
docker --version
docker compose version
```

If Docker Compose is not available, install it manually:
```bash
sudo mkdir -p /usr/local/lib/docker/cli-plugins
sudo curl -SL https://github.com/docker/compose/releases/latest/download/docker-compose-linux-x86_64 \
    -o /usr/local/lib/docker/cli-plugins/docker-compose
sudo chmod +x /usr/local/lib/docker/cli-plugins/docker-compose
```

### 3.3 Clone the Repository

```bash
git clone https://github.com/<YOUR_GITHUB_USERNAME>/<YOUR_REPO_NAME>.git
cd <YOUR_REPO_NAME>
```

### 3.4 Update the Prometheus Target

Before starting the stack, update the Prometheus scrape target with the actual Elastic Beanstalk URL:

```bash
cd devops-stack
sed -i "s/<ELASTIC_BEANSTALK_URL>/crypto-ticker-env.us-east-1.elasticbeanstalk.com/g" prometheus.yml
```

> Replace the URL above with the actual `elastic_beanstalk_url` from your Terraform output.

### 3.5 Launch the DevOps Stack

```bash
cd devops-stack
docker compose up -d
```

### 3.6 Verify All Containers are Running

```bash
docker compose ps
```

Expected output:
```
NAME         IMAGE                    STATUS          PORTS
jenkins      jenkins/jenkins:lts      Up (healthy)    0.0.0.0:8080->8080/tcp
prometheus   prom/prometheus:latest   Up              0.0.0.0:9090->9090/tcp
grafana      grafana/grafana:latest   Up              0.0.0.0:3000->3000/tcp
```

---

## Step 4 — Configure Jenkins

### 4.1 Get the Jenkins Initial Admin Password

```bash
docker compose exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
```

Copy the password shown.

### 4.2 Access Jenkins Web UI

Open in your browser:
```
http://<DEVOPS_SERVER_PUBLIC_IP>:8080
```

1. Paste the admin password from step 4.1.
2. Click **"Install suggested plugins"** — wait for installation to complete.
3. Create your admin user when prompted.
4. Set the Jenkins URL to `http://<DEVOPS_SERVER_PUBLIC_IP>:8080/` and click **Save and Finish**.

### 4.3 Install Required Jenkins Plugins

Go to **Manage Jenkins → Plugins → Available plugins**. Search for and install:

| Plugin | Purpose |
|--------|---------|
| **Docker Pipeline** | Build Docker images in pipeline |
| **GitHub Integration** | GitHub webhook trigger |
| **Pipeline: AWS Steps** | AWS credentials binding |
| **Amazon Web Services SDK** | AWS SDK support |

Click **"Install"** and restart Jenkins when prompted.

### 4.4 Install Docker CLI inside Jenkins Container

SSH into the EC2 instance and run:

```bash
docker compose exec -u root jenkins bash -c "\
    apt-get update && \
    apt-get install -y docker.io awscli zip && \
    apt-get clean"
```

This installs the Docker CLI and AWS CLI inside the Jenkins container so the pipeline can build images and deploy to EB.

### 4.5 Add Docker Hub Credentials

1. Go to **Manage Jenkins → Credentials → System → Global credentials**.
2. Click **"Add Credentials"**.
3. Fill in:
   - **Kind**: Username with password
   - **Scope**: Global
   - **Username**: Your Docker Hub username
   - **Password**: Your Docker Hub password (or access token)
   - **ID**: `docker-hub-credentials`
   - **Description**: Docker Hub login
4. Click **Save**.

### 4.6 Add AWS Credentials

1. Go to **Manage Jenkins → Credentials → System → Global credentials**.
2. Click **"Add Credentials"**.
3. Fill in:
   - **Kind**: AWS Credentials
   - **Scope**: Global
   - **Access Key ID**: Your AWS access key
   - **Secret Access Key**: Your AWS secret key
   - **ID**: `aws-credentials`
   - **Description**: AWS IAM for Elastic Beanstalk
4. Click **Save**.

> 💡 If "AWS Credentials" kind is not available, use "Secret text" with the access key and secret concatenated, or install the **CloudBees AWS Credentials Plugin**.

### 4.7 Create the Jenkins Pipeline Job

1. From the Jenkins dashboard, click **"New Item"**.
2. Enter name: `crypto-ticker-pipeline`.
3. Select **"Pipeline"** and click **OK**.
4. In the configuration page:
   - **General**:
     - ✅ Check **"GitHub project"**
     - Enter: `https://github.com/<YOUR_USERNAME>/<YOUR_REPO>/`
   - **Build Triggers**:
     - ✅ Check **"GitHub hook trigger for GITScm polling"**
   - **Pipeline**:
     - **Definition**: Pipeline script from SCM
     - **SCM**: Git
     - **Repository URL**: `https://github.com/<YOUR_USERNAME>/<YOUR_REPO>.git`
     - **Credentials**: Add GitHub credentials if it's a private repo
     - **Branch Specifier**: `*/main`
     - **Script Path**: `Jenkinsfile`
5. Click **Save**.

---

## Step 5 — Configure GitHub Webhook

### 5.1 Go to Your GitHub Repository Settings

1. Navigate to your repository on GitHub.
2. Go to **Settings → Webhooks → Add webhook**.

### 5.2 Configure the Webhook

| Field | Value |
|-------|-------|
| **Payload URL** | `http://<DEVOPS_SERVER_PUBLIC_IP>:8080/github-webhook/` |
| **Content type** | `application/json` |
| **Secret** | (leave blank or set one matching Jenkins config) |
| **Events** | Select **"Just the push event"** |
| **Active** | ✅ Checked |

3. Click **"Add webhook"**.

### 5.3 Verify the Webhook

GitHub will send a ping event. Check:
- The webhook shows a ✅ green checkmark in the **Recent Deliveries** tab.
- If you see a ❌ red X, check that the Jenkins server is reachable on port 8080 from the internet.

---

## Step 6 — Create the S3 Deployment Bucket

The Jenkins pipeline uploads deployment artifacts to S3 before deploying to Elastic Beanstalk. Create the bucket:

```bash
aws s3 mb s3://crypto-ticker-eb-deploy --region us-east-1
```

> ⚠️ S3 bucket names must be globally unique. If `crypto-ticker-eb-deploy` is taken, choose a different name and update the `S3_BUCKET` variable in the `Jenkinsfile`.

---

## Step 7 — Test the Full Pipeline

### 7.1 Push a Test Commit

On your local machine:

```bash
cd /path/to/crypto
git add .
git commit -m "feat: initial DevOps pipeline setup"
git push origin main
```

### 7.2 Monitor the Jenkins Build

1. Open Jenkins at `http://<DEVOPS_SERVER_PUBLIC_IP>:8080`.
2. Click on the `crypto-ticker-pipeline` job.
3. You should see a new build triggered automatically.
4. Click on the build number → **Console Output** to watch it live.

### 7.3 Expected Pipeline Stages

```
✅ Checkout          — Source code pulled from GitHub
✅ Build Docker Image — Docker image built successfully
✅ Push to Docker Hub — Image pushed with :latest and :BUILD_NUMBER tags
✅ Deploy to EB       — New version deployed to Elastic Beanstalk
```

### 7.4 Verify the Application is Running

After the deployment completes (takes 2–3 minutes for EB to update), test the application:

```bash
# Health check
curl http://<ELASTIC_BEANSTALK_URL>/healthz
# Expected: {"status":"healthy"}

# View all tracked tickers
curl http://<ELASTIC_BEANSTALK_URL>/api/tickers

# View Prometheus metrics
curl http://<ELASTIC_BEANSTALK_URL>/metrics

# Swagger docs
open http://<ELASTIC_BEANSTALK_URL>/docs
```

---

## Step 8 — Access Grafana Dashboard

### 8.1 Log in to Grafana

Open in your browser:
```
http://<DEVOPS_SERVER_PUBLIC_IP>:3000
```

| Field | Value |
|-------|-------|
| **Username** | `admin` |
| **Password** | `admin123` |

> 💡 You'll be prompted to change the password on first login.

### 8.2 Verify the Prometheus Data Source

1. Go to **Configuration (⚙️) → Data sources**.
2. You should see **"Prometheus"** already configured and pointing to `http://prometheus:9090`.
3. Click **"Test"** — it should show **"Data source is working"**.

### 8.3 Open the Pre-built Dashboard

1. Go to **Dashboards (📊) → Browse**.
2. You should see **"Crypto Sentiment & Price Ticker"** dashboard.
3. Click to open it.

### 8.4 Dashboard Panels

The dashboard includes these panels:

| Panel | Type | Metric |
|-------|------|--------|
| **Crypto Prices (USD)** | Time Series | `crypto_price_usd` |
| **Sentiment Scores** | Gauge | `crypto_sentiment_score` |
| **API Request Rate** | Stat | `rate(crypto_api_requests_total[5m])` |
| **API Error Rate** | Time Series | `rate(crypto_api_errors_total[5m])` |
| **Scrape Latency (p95)** | Gauge | `histogram_quantile(0.95, ...)` |
| **API Latency Distribution** | Heatmap | `crypto_api_request_duration_seconds` |
| **Total Requests** | Stat | `crypto_api_requests_total` |
| **Total Errors** | Stat | `crypto_api_errors_total` |

> 📝 Data will start appearing after the first ingestion cycle (~30 seconds after the app starts).

---

## Step 9 — Update Prometheus Target

If you didn't update the Prometheus target in Step 3.4, or if the Elastic Beanstalk URL changed:

### 9.1 SSH into the DevOps EC2 Instance

```bash
ssh -i /path/to/crypto-devops-key.pem ec2-user@<DEVOPS_SERVER_PUBLIC_IP>
```

### 9.2 Edit the Prometheus Config

```bash
cd <YOUR_REPO_NAME>/devops-stack
nano prometheus.yml
```

Replace `<ELASTIC_BEANSTALK_URL>` with the actual URL:
```yaml
static_configs:
  - targets: ['crypto-ticker-env.us-east-1.elasticbeanstalk.com:80']
```

### 9.3 Restart Prometheus

```bash
docker compose restart prometheus
```

### 9.4 Verify Prometheus is Scraping

Open `http://<DEVOPS_SERVER_PUBLIC_IP>:9090/targets` in your browser. You should see the `crypto-ticker` target with status **UP**.

---

## Troubleshooting

### Jenkins Build Fails at Docker Build Stage

**Cause**: Docker socket not accessible inside Jenkins container.

**Fix**:
```bash
# On the EC2 instance
docker compose exec -u root jenkins bash -c "chmod 666 /var/run/docker.sock"
```

### Jenkins Can't Reach GitHub (Webhook Not Triggering)

**Checklist**:
1. Security Group allows inbound on port 8080 from `0.0.0.0/0`.
2. GitHub webhook URL ends with a trailing slash: `http://IP:8080/github-webhook/`.
3. Jenkins has the **GitHub Integration** plugin installed.

### Elastic Beanstalk Shows "Degraded" or "Severe"

```bash
# Check EB health
aws elasticbeanstalk describe-environment-health \
    --environment-name crypto-ticker-env \
    --attribute-names All \
    --region us-east-1

# Check EB logs
aws elasticbeanstalk request-environment-info \
    --environment-name crypto-ticker-env \
    --info-type tail \
    --region us-east-1

# Wait a moment, then retrieve
aws elasticbeanstalk retrieve-environment-info \
    --environment-name crypto-ticker-env \
    --info-type tail \
    --region us-east-1
```

### Prometheus Shows Target as "DOWN"

1. Verify the Elastic Beanstalk app is running: `curl http://<EB_URL>/healthz`
2. Verify the Security Group allows traffic on port 80 from the DevOps EC2.
3. Make sure `prometheus.yml` has the correct target URL (without `http://`, just hostname:port).

### Grafana Dashboard Shows "No Data"

1. Check Prometheus is scraping correctly at `http://<DEVOPS_IP>:9090/targets`.
2. Try a manual query in Prometheus: `http://<DEVOPS_IP>:9090/graph` → query `crypto_price_usd`.
3. Wait at least 30 seconds for the first ingestion cycle.

### t3.micro Running Out of Memory

If Jenkins and the stack are too heavy for t3.micro:
```bash
# Create a 2GB swap file on EC2
sudo dd if=/dev/zero of=/swapfile bs=128M count=16
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
echo "/swapfile swap swap defaults 0 0" | sudo tee -a /etc/fstab
```

---

## Cleanup / Teardown

### Destroy All AWS Resources

```bash
cd terraform
terraform destroy
```

Type `yes` when prompted. This removes:
- The DevOps EC2 instance
- The Elastic Beanstalk application and environment
- All Security Groups and IAM roles

### Delete the S3 Bucket

```bash
aws s3 rb s3://crypto-ticker-eb-deploy --force --region us-east-1
```

### Remove Docker Hub Images (Optional)

Log in to [Docker Hub](https://hub.docker.com), go to your `crypto-ticker` repository, and delete it.

### Remove GitHub Webhook

Go to your GitHub repository → **Settings → Webhooks** and delete the Jenkins webhook.

---

## Summary of All URLs

| Service | URL | Credentials |
|---------|-----|-------------|
| **Application** | `http://<EB_URL>/` | — |
| **API Docs** | `http://<EB_URL>/docs` | — |
| **Prometheus Metrics** | `http://<EB_URL>/metrics` | — |
| **Jenkins** | `http://<DEVOPS_IP>:8080` | Admin user you created |
| **Grafana** | `http://<DEVOPS_IP>:3000` | admin / admin123 |
| **Prometheus** | `http://<DEVOPS_IP>:9090` | — |

---

**🎉 Congratulations!** Your fully automated CI/CD and monitoring pipeline is now live. Every push to `main` will automatically build, push, and deploy your application, with real-time metrics visible in Grafana.
