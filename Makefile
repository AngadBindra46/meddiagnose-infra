.PHONY: start stop status plan apply deploy init help

# ─────────────────────────────────────────────
# MedDiagnose Infrastructure — Makefile
# ─────────────────────────────────────────────

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'

start: ## Start the whole platform (infra + build + deploy)
	@./scripts/start.sh

start-fast: ## Start with auto-approve (no prompts)
	@./scripts/start.sh --auto-approve

infra: ## Provision infrastructure only (no Docker build)
	@./scripts/start.sh --infra-only

deploy: ## Build & deploy API only (infra must exist)
	@./scripts/start.sh --deploy-only

stop: ## Tear down all GCP infrastructure
	@./scripts/stop.sh

status: ## Show status of all services
	@./scripts/status.sh

init: ## Initialize Terraform (run once)
	@cd terraform && terraform init

plan: ## Preview infrastructure changes
	@cd terraform && terraform plan

apply: ## Apply infrastructure changes
	@cd terraform && terraform apply

output: ## Show Terraform outputs (API URL, DB, Redis, etc.)
	@cd terraform && terraform output

fmt: ## Format Terraform files
	@cd terraform && terraform fmt -recursive

validate: ## Validate Terraform configuration
	@cd terraform && terraform validate

logs: ## Tail Cloud Run API logs
	@PROJECT=$$(grep -E '^project_id' terraform/terraform.tfvars | sed 's/.*= *"\(.*\)"/\1/'); \
	REGION=$$(grep -E '^region' terraform/terraform.tfvars | sed 's/.*= *"\(.*\)"/\1/' || echo "us-central1"); \
	gcloud run services logs tail meddiagnose-api --project="$$PROJECT" --region="$$REGION"
