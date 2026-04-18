# meddiagnose-infra

Infrastructure, deployment, and configuration for the MedDiagnose platform. Contains Terraform IaC for GCP (Cloud Run, Cloud SQL, Redis, GCS, VPC), Docker Compose files, Kubernetes manifests, and deployment scripts.

## Contents

```
terraform/                     # Terraform IaC for GCP
  main.tf                      # Root module: enables APIs, wires modules
  variables.tf                 # All tunable knobs (CPU, memory, scaling, DB, Redis)
  outputs.tf                   # Key outputs (API URL, DB connection, etc.)
  terraform.tfvars.example     # Example values — copy to terraform.tfvars
  modules/
    cloud-run/                 # Cloud Run v2 service (API, workers)
    cloud-sql/                 # PostgreSQL 16 with HA, backups, PITR
    redis/                     # Memorystore Redis
    secret-manager/            # DATABASE_URL, REDIS_URL, SECRET_KEY
    gcs/                       # Upload bucket with versioning + lifecycle
    vpc/                       # VPC, private subnet, peering, connector
docker-compose.yaml            # Dev: Backend + Postgres + Redis + Kafka
docker-compose.prod.yml        # Prod: Full stack with replicas + resource limits
k8s/                           # Kubernetes manifests (legacy)
nginx/                         # Reverse proxy config
keycloak/                      # SSO realm config
scripts/                       # Deploy + dev startup scripts
docs/                          # Architecture docs
```

## Terraform (GCP Infrastructure)

### Prerequisites

- [Terraform >= 1.5](https://developer.hashicorp.com/terraform/downloads)
- [gcloud CLI](https://cloud.google.com/sdk/docs/install) authenticated
- A GCP project with billing enabled

### Setup

```bash
cd terraform

# Create the state bucket (one time)
gsutil mb -l us-central1 gs://meddiagnose-tf-state

# Copy and fill in your config
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your project ID, image URL, etc.

# Initialize
terraform init

# Preview changes
terraform plan

# Apply
terraform apply
```

### What you can control

| Knob | Variable | Default |
|------|----------|---------|
| API CPUs per instance | `api_cpu` | `2` |
| API memory per instance | `api_memory` | `1Gi` |
| Min API instances | `api_min_instances` | `1` |
| Max API instances | `api_max_instances` | `10` |
| Concurrency per instance | `api_concurrency` | `80` |
| Request timeout | `api_timeout` | `300s` |
| DB machine type | `db_tier` | `db-custom-2-4096` |
| DB disk size | `db_disk_size_gb` | `20` |
| DB high availability | `db_ha_enabled` | `false` |
| Redis tier | `redis_tier` | `BASIC` |
| Redis memory | `redis_memory_size_gb` | `1` |

All variables are in `terraform/variables.tf`. Change values in `terraform.tfvars`, run `terraform apply`.

### Scaling examples

```hcl
# Scale API to handle more traffic
api_min_instances = 3
api_max_instances = 20
api_cpu           = "4"
api_memory        = "2Gi"

# Enable database HA for production
db_ha_enabled             = true
db_tier                   = "db-custom-4-8192"
db_point_in_time_recovery = true

# Upgrade Redis for production
redis_tier           = "STANDARD_HA"
redis_memory_size_gb = 2
```

## Quick Start (Local Development)

```bash
# Start backend + Postgres + Redis + Kafka
docker compose up -d

# With Kafka consumer workers
docker compose --profile kafka up -d
```

## Architecture

```
Internet -> Cloud Run (API, autoscaled)
             |-> Cloud SQL (Postgres 16)
             |-> Memorystore (Redis 7)
             |-> GCS (file uploads)
             All connected via private VPC
```

## Monitoring

Monitoring (Prometheus + Grafana) is in a separate repo:
[meddiagnose-monitoring](https://github.com/meddiagnosis/meddiagnose-monitoring)

## Related Repos

- [meddiagnose-api](https://github.com/meddiagnosis/meddiagnose-api) -- Backend API
- [meddiagnose-monitoring](https://github.com/meddiagnosis/meddiagnose-monitoring) -- Prometheus + Grafana
- [meddiagnose-web](https://github.com/meddiagnosis/meddiagnose-web) -- Web dashboard
- [meddiagnose-mobile](https://github.com/meddiagnosis/meddiagnose-mobile) -- Mobile app
- [meddiagnose-airflow](https://github.com/meddiagnosis/meddiagnose-airflow) -- Batch pipelines
- [meddiagnose-ml](https://github.com/meddiagnosis/meddiagnose-ml) -- ML inference library
- [meddiagnose-knowledge](https://github.com/meddiagnosis/meddiagnose-knowledge) -- Disease knowledge base
