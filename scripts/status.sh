#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────
# status.sh — Show status of all MedDiagnose GCP services
# ─────────────────────────────────────────────────────────────
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TF_DIR="$ROOT_DIR/terraform"

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

log()  { echo -e "${GREEN}[STATUS]${NC} $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC}   $*"; }
err()  { echo -e "${RED}[ERROR]${NC}  $*"; }

# ── Load config ──────────────────────────────────────────

if [[ ! -f "$TF_DIR/terraform.tfvars" ]]; then
  err "No terraform.tfvars found. Run ./scripts/start.sh first."
  exit 1
fi

PROJECT_ID=$(grep -E '^project_id\s*=' "$TF_DIR/terraform.tfvars" | sed 's/.*=\s*"\(.*\)"/\1/')
REGION=$(grep -E '^region\s*=' "$TF_DIR/terraform.tfvars" | sed 's/.*=\s*"\(.*\)"/\1/' || echo "us-central1")

echo ""
echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║    MedDiagnose Platform — Service Status     ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}Project:${NC} $PROJECT_ID"
echo -e "${BLUE}Region:${NC}  $REGION"
echo ""

# ── Cloud Run ────────────────────────────────────────────

echo -e "${CYAN}── Cloud Run Services ──────────────────────────${NC}"
if gcloud run services list --project="$PROJECT_ID" --region="$REGION" --format="table(metadata.name,status.url,status.conditions[0].status,status.traffic[0].percent)" 2>/dev/null; then
  echo ""
else
  warn "No Cloud Run services found or gcloud not configured."
  echo ""
fi

# ── Cloud SQL ────────────────────────────────────────────

echo -e "${CYAN}── Cloud SQL Instances ─────────────────────────${NC}"
if gcloud sql instances list --project="$PROJECT_ID" --format="table(name,databaseVersion,settings.tier,state,ipAddresses[0].ipAddress)" 2>/dev/null; then
  echo ""
else
  warn "No Cloud SQL instances found."
  echo ""
fi

# ── Memorystore Redis ────────────────────────────────────

echo -e "${CYAN}── Redis Instances ────────────────────────────${NC}"
if gcloud redis instances list --project="$PROJECT_ID" --region="$REGION" --format="table(name,tier,memorySizeGb,state,host,port)" 2>/dev/null; then
  echo ""
else
  warn "No Redis instances found."
  echo ""
fi

# ── GCS Buckets ──────────────────────────────────────────

echo -e "${CYAN}── GCS Buckets ────────────────────────────────${NC}"
if gsutil ls -p "$PROJECT_ID" 2>/dev/null | grep meddiagnose; then
  echo ""
else
  warn "No MedDiagnose buckets found."
  echo ""
fi

# ── Artifact Registry ────────────────────────────────────

echo -e "${CYAN}── Artifact Registry ──────────────────────────${NC}"
if gcloud artifacts repositories list --project="$PROJECT_ID" --location="$REGION" --format="table(name,format,sizeBytes)" 2>/dev/null; then
  echo ""
  echo "  Recent images:"
  gcloud artifacts docker images list "${REGION}-docker.pkg.dev/${PROJECT_ID}/meddiagnose" \
    --format="table(package,version,createTime)" \
    --sort-by="~createTime" \
    --limit=5 2>/dev/null || echo "  (no images yet)"
  echo ""
else
  warn "No Artifact Registry repos found."
  echo ""
fi

# ── API Health Check ─────────────────────────────────────

echo -e "${CYAN}── API Health ─────────────────────────────────${NC}"
cd "$TF_DIR"
API_URL=$(terraform output -raw api_url 2>/dev/null || echo "")

if [[ -n "$API_URL" ]]; then
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "$API_URL/health" 2>/dev/null || echo "000")
  if [[ "$HTTP_CODE" == "200" ]]; then
    echo -e "  ${GREEN}HEALTHY${NC} — $API_URL/health (HTTP $HTTP_CODE)"
  else
    echo -e "  ${RED}UNHEALTHY${NC} — $API_URL/health (HTTP $HTTP_CODE)"
  fi
else
  warn "API URL not found in Terraform state."
fi

# ── Terraform State Summary ──────────────────────────────

echo ""
echo -e "${CYAN}── Terraform State ────────────────────────────${NC}"
if terraform state list >/dev/null 2>&1; then
  RESOURCE_COUNT=$(terraform state list | wc -l | tr -d ' ')
  echo "  Managed resources: $RESOURCE_COUNT"
  echo ""
  echo "  Modules:"
  terraform state list 2>/dev/null | grep -oE 'module\.\w+' | sort -u | while read -r mod; do
    count=$(terraform state list 2>/dev/null | grep -c "^$mod" || true)
    echo "    $mod ($count resources)"
  done
else
  warn "No Terraform state found."
fi

echo ""
