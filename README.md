# meddiagnose-infra

Infrastructure, deployment, and configuration for the MedDiagnose platform. Contains Docker Compose files, Kubernetes manifests, Nginx reverse proxy, Keycloak SSO, and deployment scripts.

## Contents

```
docker-compose.yaml           # Dev: Backend + Postgres + Redis + Kafka
docker-compose.prod.yml       # Prod: Full stack with replicas, resource limits, GPU inference
docker-compose.keycloak.yml   # Keycloak SSO server
k8s/                          # Kubernetes manifests
  namespace.yml
  api-deployment.yml           # API server (scalable replicas)
  celery-deployment.yml        # Celery workers
  inference-deployment.yml     # GPU inference service
  postgres-deployment.yml
  redis-deployment.yml
  ingress.yml                  # Ingress rules
  secrets.yml                  # Secret template
nginx/
  nginx.conf                   # Reverse proxy / load balancer config
  Dockerfile
keycloak/
  realm-import/
    meddiagnose-realm.json     # Pre-configured realm with 3 clients (admin, doctor, patient)
scripts/
  deploy.sh                    # Production deployment script
  start-dev.sh                 # Local dev startup
  start-keycloak.sh            # Keycloak startup
  run_demo.py                  # Demo runner
docs/
  DESIGN.md                    # Architecture design document
  KEYCLOAK_SETUP.md            # Keycloak setup guide
  KEYCLOAK_ONBOARDING_ARCHITECTURE.md
```

## Quick Start (Development)

```bash
# Start backend + Postgres + Redis + Kafka
docker compose up -d

# With Kafka consumer workers
docker compose --profile kafka up -d

# Start Keycloak SSO
docker compose -f docker-compose.keycloak.yml up -d
```

## Production Deployment

```bash
# Full production stack (2 API replicas, Celery workers, GPU inference, Kafka)
docker compose -f docker-compose.prod.yml up -d

# Or use the deploy script
./scripts/deploy.sh
```

## Kubernetes

```bash
# Create namespace
kubectl apply -f k8s/namespace.yml

# Configure secrets (edit secrets.yml first)
kubectl apply -f k8s/secrets.yml

# Deploy all services
kubectl apply -f k8s/

# Check status
kubectl -n meddiagnose get pods
```

## Architecture

```
Internet -> Nginx (LB) -> API Servers (x2)
                       -> GPU Inference Server
                       -> Celery Workers (default + GPU queues)
                       -> Kafka Consumers (x2, bulk diagnosis)
            Postgres (data) + Redis (cache/broker)
```

## Monitoring

Monitoring (Prometheus + Grafana) is in a separate repo:
[meddiagnose-monitoring](https://github.com/AngadBindra46/meddiagnose-monitoring)

## Related Repos

- [meddiagnose-api](https://github.com/AngadBindra46/meddiagnose-api) -- Backend API
- [meddiagnose-monitoring](https://github.com/AngadBindra46/meddiagnose-monitoring) -- Prometheus + Grafana
- [meddiagnose-web](https://github.com/AngadBindra46/meddiagnose-web) -- Web dashboard
- [meddiagnose-mobile](https://github.com/AngadBindra46/meddiagnose-mobile) -- Mobile app
- [meddiagnose-airflow](https://github.com/AngadBindra46/meddiagnose-airflow) -- Batch pipelines
- [meddiagnose-ml](https://github.com/AngadBindra46/meddiagnose-ml) -- ML inference library
- [meddiagnose-knowledge](https://github.com/AngadBindra46/meddiagnose-knowledge) -- Disease knowledge base
