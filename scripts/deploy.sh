#!/usr/bin/env bash
set -euo pipefail

# ─────────────────────────────────────────────
# MedDiagnose Production Deployment Script
# ─────────────────────────────────────────────
# Usage:
#   ./scripts/deploy.sh docker     — Deploy with Docker Compose (single server)
#   ./scripts/deploy.sh k8s        — Deploy to Kubernetes (auto-scaling)
#   ./scripts/deploy.sh build      — Build Docker images only
# ─────────────────────────────────────────────

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GCP_PROJECT="${GCP_PROJECT_ID:-your-gcp-project-id}"
REGION="${GCP_REGION:-us-central1}"
IMAGE_TAG="${IMAGE_TAG:-latest}"

API_IMAGE="gcr.io/${GCP_PROJECT}/meddiagnose-api:${IMAGE_TAG}"
GPU_IMAGE="gcr.io/${GCP_PROJECT}/meddiagnose-inference:${IMAGE_TAG}"
NGINX_IMAGE="gcr.io/${GCP_PROJECT}/meddiagnose-nginx:${IMAGE_TAG}"

log() { echo "$(date '+%H:%M:%S') [deploy] $*"; }

build_images() {
    log "Building API image..."
    docker build -t "${API_IMAGE}" -f "${PROJECT_ROOT}/backend/Dockerfile.prod" "${PROJECT_ROOT}/backend"

    log "Building GPU inference image..."
    docker build -t "${GPU_IMAGE}" -f "${PROJECT_ROOT}/backend/Dockerfile.gpu" "${PROJECT_ROOT}/backend"

    log "Building Nginx image..."
    docker build -t "${NGINX_IMAGE}" "${PROJECT_ROOT}/nginx"

    log "All images built successfully"
}

push_images() {
    log "Pushing images to Container Registry..."
    docker push "${API_IMAGE}"
    docker push "${GPU_IMAGE}"
    docker push "${NGINX_IMAGE}"
    log "Images pushed"
}

deploy_docker() {
    log "Deploying with Docker Compose..."
    cd "${PROJECT_ROOT}"

    if [ ! -f .env.prod ]; then
        log "ERROR: .env.prod not found. Copy .env.prod.example and fill in secrets."
        exit 1
    fi

    docker compose -f docker-compose.prod.yml down
    docker compose -f docker-compose.prod.yml up -d --build

    log "Waiting for services to be healthy..."
    sleep 10

    if curl -sf http://localhost/health > /dev/null 2>&1; then
        log "Deployment successful! API is healthy."
        curl -s http://localhost/health | python3 -m json.tool
    else
        log "WARNING: Health check failed. Check logs with: docker compose -f docker-compose.prod.yml logs"
    fi
}

deploy_k8s() {
    log "Deploying to Kubernetes..."

    build_images
    push_images

    log "Applying Kubernetes manifests..."
    kubectl apply -f "${PROJECT_ROOT}/k8s/namespace.yml"
    kubectl apply -f "${PROJECT_ROOT}/k8s/secrets.yml"
    kubectl apply -f "${PROJECT_ROOT}/k8s/postgres-deployment.yml"
    kubectl apply -f "${PROJECT_ROOT}/k8s/redis-deployment.yml"

    log "Waiting for database and cache..."
    kubectl -n meddiagnose wait --for=condition=ready pod -l component=postgres --timeout=120s
    kubectl -n meddiagnose wait --for=condition=ready pod -l component=redis --timeout=60s

    kubectl apply -f "${PROJECT_ROOT}/k8s/api-deployment.yml"
    kubectl apply -f "${PROJECT_ROOT}/k8s/celery-deployment.yml"
    kubectl apply -f "${PROJECT_ROOT}/k8s/inference-deployment.yml"
    kubectl apply -f "${PROJECT_ROOT}/k8s/ingress.yml"

    log "Waiting for API pods..."
    kubectl -n meddiagnose wait --for=condition=ready pod -l component=api --timeout=180s

    log "Deployment complete!"
    kubectl -n meddiagnose get pods
    kubectl -n meddiagnose get hpa
    echo ""
    log "Ingress:"
    kubectl -n meddiagnose get ingress
}

setup_gke() {
    log "Setting up GKE cluster with GPU node pool..."

    gcloud container clusters create meddiagnose-cluster \
        --project="${GCP_PROJECT}" \
        --region="${REGION}" \
        --num-nodes=3 \
        --machine-type=e2-standard-4 \
        --disk-size=100 \
        --enable-autoscaling \
        --min-nodes=2 \
        --max-nodes=10 \
        --enable-autorepair \
        --enable-autoupgrade \
        --release-channel=stable

    log "Adding GPU node pool (NVIDIA T4)..."
    gcloud container node-pools create gpu-pool \
        --project="${GCP_PROJECT}" \
        --region="${REGION}" \
        --cluster=meddiagnose-cluster \
        --machine-type=n1-standard-8 \
        --accelerator=type=nvidia-tesla-t4,count=1 \
        --num-nodes=1 \
        --enable-autoscaling \
        --min-nodes=0 \
        --max-nodes=4 \
        --disk-size=200

    log "Installing NVIDIA GPU drivers..."
    kubectl apply -f https://raw.githubusercontent.com/GoogleCloudPlatform/container-engine-accelerators/master/nvidia-driver-installer/cos/daemonset-preloaded-latest.yaml

    log "Installing nginx-ingress controller..."
    kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.10.0/deploy/static/provider/cloud/deploy.yaml

    log "Installing cert-manager for TLS..."
    kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.14.4/cert-manager.yaml

    log "GKE cluster ready! Run: ./scripts/deploy.sh k8s"
}

case "${1:-help}" in
    build)
        build_images
        ;;
    docker)
        deploy_docker
        ;;
    k8s)
        deploy_k8s
        ;;
    setup-gke)
        setup_gke
        ;;
    *)
        echo "Usage: $0 {build|docker|k8s|setup-gke}"
        echo ""
        echo "Commands:"
        echo "  build      Build Docker images locally"
        echo "  docker     Deploy with Docker Compose (single server)"
        echo "  k8s        Deploy to Kubernetes cluster"
        echo "  setup-gke  Create a new GKE cluster with GPU support"
        exit 1
        ;;
esac
