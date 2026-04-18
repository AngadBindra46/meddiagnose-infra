#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────
# start.sh — Bootstrap the entire MedDiagnose platform on GCP
#
# Usage:
#   ./scripts/start.sh                  # Full deploy (infra + build + deploy)
#   ./scripts/start.sh --infra-only     # Only provision infrastructure
#   ./scripts/start.sh --deploy-only    # Only build & deploy the API image
#   ./scripts/start.sh --auto-approve   # Skip terraform approval prompts
# ─────────────────────────────────────────────────────────────
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TF_DIR="$ROOT_DIR/terraform"

# Defaults
INFRA_ONLY=false
DEPLOY_ONLY=false
AUTO_APPROVE=""
API_REPO_DIR=""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log()   { echo -e "${GREEN}[START]${NC} $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
err()   { echo -e "${RED}[ERROR]${NC} $*" >&2; }
info()  { echo -e "${BLUE}[INFO]${NC}  $*"; }

# ── Parse args ──────────────────────────────────────────────

while [[ $# -gt 0 ]]; do
  case "$1" in
    --infra-only)    INFRA_ONLY=true; shift ;;
    --deploy-only)   DEPLOY_ONLY=true; shift ;;
    --auto-approve)  AUTO_APPROVE="-auto-approve"; shift ;;
    --api-dir)       API_REPO_DIR="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: $0 [--infra-only] [--deploy-only] [--auto-approve] [--api-dir PATH]"
      echo ""
      echo "  --infra-only     Only provision GCP infrastructure (no Docker build)"
      echo "  --deploy-only    Only build & push API image + update Cloud Run"
      echo "  --auto-approve   Skip Terraform confirmation prompts"
      echo "  --api-dir PATH   Path to meddiagnose-api repo (auto-detected if sibling)"
      exit 0
      ;;
    *) err "Unknown option: $1"; exit 1 ;;
  esac
done

# ── Pre-flight checks ──────────────────────────────────────

preflight() {
  log "Running pre-flight checks..."
  local missing=()

  command -v gcloud  >/dev/null 2>&1 || missing+=("gcloud (Google Cloud SDK)")
  command -v terraform >/dev/null 2>&1 || missing+=("terraform")
  command -v docker  >/dev/null 2>&1 || missing+=("docker")

  if [[ ${#missing[@]} -gt 0 ]]; then
    err "Missing required tools:"
    for tool in "${missing[@]}"; do
      echo "  - $tool"
    done
    exit 1
  fi

  # Check gcloud auth
  if ! gcloud auth print-access-token >/dev/null 2>&1; then
    err "Not authenticated with gcloud. Run: gcloud auth login"
    exit 1
  fi

  # Check docker daemon
  if ! docker info >/dev/null 2>&1; then
    err "Docker daemon is not running. Start Docker Desktop or the Docker service."
    exit 1
  fi

  log "Pre-flight checks passed."
}

# ── Load config from terraform.tfvars ──────────────────────

load_config() {
  if [[ ! -f "$TF_DIR/terraform.tfvars" ]]; then
    err "Missing $TF_DIR/terraform.tfvars"
    echo ""
    echo "  cp $TF_DIR/terraform.tfvars.example $TF_DIR/terraform.tfvars"
    echo "  # Edit with your project_id and settings"
    echo ""
    exit 1
  fi

  # Extract project_id and region from tfvars
  PROJECT_ID=$(grep -E '^project_id\s*=' "$TF_DIR/terraform.tfvars" | sed 's/.*=\s*"\(.*\)"/\1/')
  REGION=$(grep -E '^region\s*=' "$TF_DIR/terraform.tfvars" | sed 's/.*=\s*"\(.*\)"/\1/' || echo "us-central1")

  if [[ -z "$PROJECT_ID" ]]; then
    err "project_id not found in terraform.tfvars"
    exit 1
  fi

  REGISTRY_URL="${REGION}-docker.pkg.dev/${PROJECT_ID}/meddiagnose"
  API_IMAGE="${REGISTRY_URL}/api:latest"

  info "Project:  $PROJECT_ID"
  info "Region:   $REGION"
  info "Registry: $REGISTRY_URL"
}

# ── Find API repo ──────────────────────────────────────────

find_api_repo() {
  if [[ -n "$API_REPO_DIR" && -d "$API_REPO_DIR" ]]; then
    return
  fi

  # Try sibling directory
  local sibling="$ROOT_DIR/../meddiagnose-api"
  if [[ -d "$sibling" ]]; then
    API_REPO_DIR="$(cd "$sibling" && pwd)"
    info "Found API repo: $API_REPO_DIR"
    return
  fi

  err "Cannot find meddiagnose-api repo."
  echo "  Pass --api-dir /path/to/meddiagnose-api or place it as a sibling directory."
  exit 1
}

# ── Create TF state bucket ────────────────────────────────

create_state_bucket() {
  local bucket="meddiagnose-tf-state"
  if gsutil ls "gs://$bucket" >/dev/null 2>&1; then
    info "State bucket gs://$bucket already exists."
  else
    log "Creating Terraform state bucket: gs://$bucket"
    gsutil mb -p "$PROJECT_ID" -l "$REGION" "gs://$bucket"
    gsutil versioning set on "gs://$bucket"
    log "State bucket created with versioning enabled."
  fi
}

# ── Terraform: init + apply infrastructure ────────────────

terraform_init() {
  log "Initializing Terraform..."
  cd "$TF_DIR"
  terraform init -input=false
}

terraform_apply_registry() {
  log "Provisioning Artifact Registry (needed before pushing images)..."
  cd "$TF_DIR"
  terraform apply \
    -target=module.artifact_registry \
    -target=google_project_service.apis \
    $AUTO_APPROVE \
    -input=false
}

terraform_apply_all() {
  log "Provisioning all GCP infrastructure..."
  cd "$TF_DIR"
  terraform apply $AUTO_APPROVE -input=false
}

# ── Build & push Docker image ─────────────────────────────

build_and_push() {
  find_api_repo

  log "Configuring Docker for Artifact Registry..."
  gcloud auth configure-docker "${REGION}-docker.pkg.dev" --quiet

  log "Building API image..."
  docker build \
    -t "$API_IMAGE" \
    -f "$API_REPO_DIR/Dockerfile" \
    "$API_REPO_DIR"

  log "Pushing image to $API_IMAGE..."
  docker push "$API_IMAGE"

  log "Image pushed successfully."

  # Ensure terraform.tfvars has the correct image URL
  if grep -q '^api_image' "$TF_DIR/terraform.tfvars"; then
    sed -i.bak "s|^api_image.*|api_image = \"$API_IMAGE\"|" "$TF_DIR/terraform.tfvars"
    rm -f "$TF_DIR/terraform.tfvars.bak"
  else
    echo "api_image = \"$API_IMAGE\"" >> "$TF_DIR/terraform.tfvars"
  fi
  info "Updated api_image in terraform.tfvars"
}

# ── Post-deploy health check ─────────────────────────────

health_check() {
  cd "$TF_DIR"
  local api_url
  api_url=$(terraform output -raw api_url 2>/dev/null || echo "")

  if [[ -z "$api_url" ]]; then
    warn "Could not retrieve API URL from Terraform outputs."
    return
  fi

  log "Running health check on $api_url/health ..."
  local attempts=0
  local max_attempts=12

  while [[ $attempts -lt $max_attempts ]]; do
    local status_code
    status_code=$(curl -s -o /dev/null -w "%{http_code}" "$api_url/health" 2>/dev/null || echo "000")

    if [[ "$status_code" == "200" ]]; then
      log "Health check passed! API is live."
      return
    fi

    attempts=$((attempts + 1))
    info "Waiting for API to become healthy... (attempt $attempts/$max_attempts, got $status_code)"
    sleep 10
  done

  warn "Health check did not pass after $max_attempts attempts."
  warn "The service may still be starting up. Check: gcloud run services describe meddiagnose-api --region $REGION"
}

# ── Print summary ────────────────────────────────────────

print_summary() {
  cd "$TF_DIR"
  echo ""
  echo -e "${GREEN}════════════════════════════════════════════════════${NC}"
  echo -e "${GREEN}  MedDiagnose Platform — Deployment Complete${NC}"
  echo -e "${GREEN}════════════════════════════════════════════════════${NC}"
  echo ""

  local api_url db_conn redis_host gcs_bucket registry
  api_url=$(terraform output -raw api_url 2>/dev/null || echo "N/A")
  db_conn=$(terraform output -raw database_connection 2>/dev/null || echo "N/A")
  redis_host=$(terraform output -raw redis_host 2>/dev/null || echo "N/A")
  gcs_bucket=$(terraform output -raw gcs_bucket 2>/dev/null || echo "N/A")
  registry=$(terraform output -raw docker_registry 2>/dev/null || echo "N/A")

  echo -e "  ${BLUE}API URL:${NC}          $api_url"
  echo -e "  ${BLUE}Docker Registry:${NC}  $registry"
  echo -e "  ${BLUE}Database:${NC}         $db_conn"
  echo -e "  ${BLUE}Redis:${NC}            $redis_host"
  echo -e "  ${BLUE}GCS Bucket:${NC}       $gcs_bucket"
  echo ""
  echo -e "  ${YELLOW}Manage:${NC}"
  echo "    terraform plan       # Preview changes"
  echo "    terraform apply      # Apply changes"
  echo "    ./scripts/status.sh  # Check service status"
  echo "    ./scripts/stop.sh    # Tear down everything"
  echo ""
}

# ── Main ─────────────────────────────────────────────────

main() {
  echo ""
  echo -e "${GREEN}╔══════════════════════════════════════════════╗${NC}"
  echo -e "${GREEN}║     MedDiagnose Platform — Start Service     ║${NC}"
  echo -e "${GREEN}╚══════════════════════════════════════════════╝${NC}"
  echo ""

  preflight
  load_config

  if [[ "$DEPLOY_ONLY" == true ]]; then
    # Just rebuild and redeploy the API
    build_and_push
    terraform_init
    terraform_apply_all
    health_check
    print_summary
    return
  fi

  create_state_bucket
  terraform_init

  if [[ "$INFRA_ONLY" == true ]]; then
    terraform_apply_all
    print_summary
    return
  fi

  # Full deploy: infra → build → deploy
  # Phase 1: Create Artifact Registry first (needed for docker push)
  terraform_apply_registry

  # Phase 2: Build and push API image
  build_and_push

  # Phase 3: Apply everything (Cloud Run will pull the image)
  terraform_apply_all

  # Phase 4: Verify
  health_check
  print_summary
}

main
