# meddiagnose-infra

Infrastructure, deployment, and configuration for the MedDiagnose platform. Contains Terraform IaC for GCP (Cloud Run, Cloud SQL, Redis, GCS, VPC), Docker Compose files, Kubernetes manifests, and deployment scripts.

## Contents

```
Makefile                       # make start / stop / status / deploy / logs
scripts/
  start.sh                     # Bootstrap entire platform on GCP
  stop.sh                      # Tear down all GCP resources
  status.sh                    # Health check all services
  deploy.sh                    # Legacy production deploy
terraform/                     # Terraform IaC for GCP
  main.tf                      # Root module: enables APIs, wires modules
  variables.tf                 # All tunable knobs (CPU, memory, scaling, DB, Redis)
  outputs.tf                   # Key outputs (API URL, DB connection, etc.)
  terraform.tfvars.example     # Example values — copy to terraform.tfvars
  modules/
    artifact-registry/         # Docker image repository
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
docs/                          # Architecture docs
```

## Start the Whole Platform

One command to provision all GCP infrastructure, build the API image, and deploy:

```bash
# 1. Configure your settings
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Edit terraform.tfvars with your project_id

# 2. Start everything
make start

# Or with no prompts
make start-fast
```

That's it. The start script handles: state bucket creation, Artifact Registry, Docker build + push, VPC, Cloud SQL, Redis, GCS, Secret Manager, and Cloud Run deployment — in the correct order.

### Other commands

```bash
make status        # Check all service health
make deploy        # Rebuild & redeploy API only (infra already exists)
make infra         # Provision infra only (no Docker build)
make stop          # Tear down all GCP resources
make logs          # Tail Cloud Run logs
make plan          # Preview Terraform changes
make apply         # Apply Terraform changes
make output        # Show API URL, DB connection, etc.
```

Or use the scripts directly:

```bash
./scripts/start.sh                      # Full deploy
./scripts/start.sh --infra-only         # Infrastructure only
./scripts/start.sh --deploy-only        # Rebuild + redeploy API
./scripts/start.sh --auto-approve       # No Terraform prompts
./scripts/start.sh --api-dir ../api     # Custom API repo path
./scripts/status.sh                     # Service status
./scripts/stop.sh                       # Destroy everything
```

## Terraform (GCP Infrastructure)

### Prerequisites

- [Terraform >= 1.5](https://developer.hashicorp.com/terraform/downloads)
- [gcloud CLI](https://cloud.google.com/sdk/docs/install) authenticated
- [Docker](https://docs.docker.com/get-docker/) running
- A GCP project with billing enabled

### Manual setup (if not using `make start`)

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
