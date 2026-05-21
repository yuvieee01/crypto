# Walkthrough — DevOps CI/CD & Monitoring Pipeline

## What Was Built

A complete, production-grade CI/CD and monitoring pipeline for the **Crypto Sentiment & Price Ticker** FastAPI application, spanning 14 files across 4 components.

---

## Files Created (14 total)

### Application Dockerization (3 files)
| File | Purpose |
|------|---------|
| [Dockerfile](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/Dockerfile) | Multi-stage Python 3.11-slim build with TextBlob corpora, health check |
| [.dockerignore](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/.dockerignore) | Excludes infra/devops files from build context |
| [Dockerrun.aws.json](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/Dockerrun.aws.json) | Elastic Beanstalk v1 Docker descriptor (port 8000→80) |

### Terraform Infrastructure (3 files)
| File | Purpose |
|------|---------|
| [main.tf](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/terraform/main.tf) | EC2 (t3.micro), Elastic Beanstalk, Security Groups, IAM Roles |
| [variables.tf](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/terraform/variables.tf) | 8 configurable variables (region, key, instance types, etc.) |
| [outputs.tf](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/terraform/outputs.tf) | Public IP, EB URL, Jenkins/Grafana/Prometheus URLs |

### CI/CD Pipeline (1 file)
| File | Purpose |
|------|---------|
| [Jenkinsfile](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/Jenkinsfile) | 4-stage declarative pipeline: Checkout → Build → Push → Deploy |

### DevOps Monitoring Stack (5 files)
| File | Purpose |
|------|---------|
| [docker-compose.yml](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/devops-stack/docker-compose.yml) | Jenkins + Prometheus + Grafana orchestration |
| [prometheus.yml](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/devops-stack/prometheus.yml) | Scrape config for crypto-ticker `/metrics` endpoint |
| [datasource.yml](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/devops-stack/grafana/datasources/datasource.yml) | Auto-provisions Prometheus as Grafana datasource |
| [dashboards.yml](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/devops-stack/grafana/dashboards/dashboards.yml) | Dashboard provisioning configuration |
| [dashboard.json](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/devops-stack/grafana/dashboards/dashboard.json) | 8-panel Grafana dashboard (prices, sentiment, latency, errors) |

### Documentation (1 file)
| File | Purpose |
|------|---------|
| [setup.md](file:///Users/yuvraj/Documents/Yuvraj/Code%20Files/My_Projects/Docker/crypto/setup.md) | Exhaustive step-by-step guide with troubleshooting |

---

## End-to-End Flow

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant GH as GitHub
    participant JK as Jenkins (EC2)
    participant DH as Docker Hub
    participant EB as Elastic Beanstalk
    participant PM as Prometheus
    participant GF as Grafana

    Dev->>GH: git push origin main
    GH->>JK: Webhook POST /github-webhook/
    JK->>JK: Build Docker Image
    JK->>DH: Push image:tag + image:latest
    JK->>EB: Create version + Update environment
    EB->>EB: Pull image from Docker Hub & deploy
    PM->>EB: Scrape /metrics every 15s
    GF->>PM: Query metrics for dashboards
```

---

## Key Configuration Points

Before deploying, the user must update these placeholders:

1. **`yourdockerhubusername`** → actual Docker Hub username (in Jenkinsfile, Dockerrun.aws.json, and terraform/variables.tf)
2. **`ssh_key_name`** → existing AWS Key Pair name (in terraform/terraform.tfvars)
3. **`<ELASTIC_BEANSTALK_URL>`** → actual EB URL from Terraform output (in devops-stack/prometheus.yml)
