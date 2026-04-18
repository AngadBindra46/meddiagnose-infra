#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────
# stop.sh — Tear down the MedDiagnose GCP infrastructure
#
# Usage:
#   ./scripts/stop.sh              # Interactive confirmation
#   ./scripts/stop.sh --confirm    # Skip confirmation prompt
# ─────────────────────────────────────────────────────────────
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TF_DIR="$ROOT_DIR/terraform"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log()  { echo -e "${GREEN}[STOP]${NC}  $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC}  $*"; }
err()  { echo -e "${RED}[ERROR]${NC} $*" >&2; }
info() { echo -e "${BLUE}[INFO]${NC}  $*"; }

CONFIRMED=false
[[ "${1:-}" == "--confirm" ]] && CONFIRMED=true

# ── Pre-checks ────────────────────────────────────────────

if ! command -v terraform >/dev/null 2>&1; then
  err "terraform is not installed."
  exit 1
fi

if [[ ! -f "$TF_DIR/terraform.tfvars" ]]; then
  err "No terraform.tfvars found — nothing to tear down."
  exit 1
fi

cd "$TF_DIR"

if ! terraform state list >/dev/null 2>&1; then
  err "No Terraform state found. Infrastructure may not have been provisioned."
  exit 1
fi

# ── Show what will be destroyed ───────────────────────────

echo ""
echo -e "${RED}╔══════════════════════════════════════════════╗${NC}"
echo -e "${RED}║   MedDiagnose Platform — Destroy Services    ║${NC}"
echo -e "${RED}╚══════════════════════════════════════════════╝${NC}"
echo ""

info "Current resources:"
terraform state list 2>/dev/null | head -30
echo ""

RESOURCE_COUNT=$(terraform state list 2>/dev/null | wc -l | tr -d ' ')
warn "This will destroy $RESOURCE_COUNT resources including:"
echo "  - Cloud Run API service"
echo "  - Cloud SQL database (data will be LOST if deletion_protection is off)"
echo "  - Memorystore Redis instance"
echo "  - Secret Manager secrets"
echo "  - GCS upload bucket"
echo "  - VPC network and connectors"
echo "  - Artifact Registry repository"
echo ""

# ── Cloud SQL has deletion_protection = true ──────────────

if terraform state show 'module.cloud_sql.google_sql_database_instance.postgres' 2>/dev/null | grep -q 'deletion_protection.*= true'; then
  warn "Cloud SQL has deletion_protection enabled."
  warn "To destroy the database, first run:"
  echo ""
  echo "  cd terraform"
  echo "  terraform apply -target=module.cloud_sql -var='db_deletion_protection=false'"
  echo ""
fi

# ── Confirm ──────────────────────────────────────────────

if [[ "$CONFIRMED" != true ]]; then
  echo -e "${RED}Are you sure you want to destroy all infrastructure? (yes/no)${NC}"
  read -r answer
  if [[ "$answer" != "yes" ]]; then
    info "Aborted."
    exit 0
  fi
fi

# ── Destroy ──────────────────────────────────────────────

log "Destroying infrastructure..."
terraform destroy -auto-approve -input=false

echo ""
log "All GCP resources have been destroyed."
warn "The Terraform state bucket (gs://meddiagnose-tf-state) was NOT deleted."
warn "To remove it: gsutil rm -r gs://meddiagnose-tf-state"
echo ""
