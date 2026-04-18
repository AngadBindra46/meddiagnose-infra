# ─────────────────────────────────────────────
# All tunable infrastructure knobs in one file.
# Change values here → terraform apply → done.
# ─────────────────────────────────────────────

# ── GCP Project ──────────────────────────────

variable "project_id" {
  description = "GCP project ID"
  type        = string
}

variable "region" {
  description = "GCP region for all resources"
  type        = string
  default     = "us-central1"
}

# ── Cloud Run: API Service ───────────────────

variable "api_image" {
  description = "Container image for the API (Artifact Registry URL)"
  type        = string
}

variable "api_cpu" {
  description = "CPU per API instance (e.g. '1', '2', '4')"
  type        = string
  default     = "2"
}

variable "api_memory" {
  description = "Memory per API instance (e.g. '512Mi', '1Gi', '2Gi')"
  type        = string
  default     = "1Gi"
}

variable "api_min_instances" {
  description = "Minimum number of API instances (0 = scale to zero)"
  type        = number
  default     = 1
}

variable "api_max_instances" {
  description = "Maximum number of API instances"
  type        = number
  default     = 10
}

variable "api_concurrency" {
  description = "Max concurrent requests per API instance"
  type        = number
  default     = 80
}

variable "api_timeout" {
  description = "Request timeout in seconds (diagnosis can be slow)"
  type        = number
  default     = 300
}

# ── Cloud Run: Airflow Worker ────────────────

variable "airflow_image" {
  description = "Container image for Airflow (optional, set empty to skip)"
  type        = string
  default     = ""
}

variable "airflow_cpu" {
  description = "CPU per Airflow worker instance"
  type        = string
  default     = "2"
}

variable "airflow_memory" {
  description = "Memory per Airflow worker instance"
  type        = string
  default     = "2Gi"
}

variable "airflow_min_instances" {
  description = "Minimum Airflow worker instances"
  type        = number
  default     = 0
}

variable "airflow_max_instances" {
  description = "Maximum Airflow worker instances"
  type        = number
  default     = 3
}

# ── Cloud SQL (PostgreSQL) ───────────────────

variable "db_tier" {
  description = "Cloud SQL machine type (e.g. 'db-f1-micro', 'db-custom-2-4096', 'db-custom-4-8192')"
  type        = string
  default     = "db-custom-2-4096"
}

variable "db_disk_size_gb" {
  description = "Database disk size in GB"
  type        = number
  default     = 20
}

variable "db_disk_autoresize" {
  description = "Auto-resize disk when running low"
  type        = bool
  default     = true
}

variable "db_ha_enabled" {
  description = "Enable high availability (regional failover)"
  type        = bool
  default     = false
}

variable "db_backup_enabled" {
  description = "Enable automated daily backups"
  type        = bool
  default     = true
}

variable "db_point_in_time_recovery" {
  description = "Enable point-in-time recovery (requires backups)"
  type        = bool
  default     = true
}

# ── Memorystore (Redis) ─────────────────────

variable "redis_tier" {
  description = "Redis tier: 'BASIC' (no replication) or 'STANDARD_HA' (with replica)"
  type        = string
  default     = "BASIC"
}

variable "redis_memory_size_gb" {
  description = "Redis memory in GB"
  type        = number
  default     = 1
}

variable "redis_version" {
  description = "Redis version"
  type        = string
  default     = "REDIS_7_0"
}

# ── GCS (Upload Storage) ────────────────────

variable "gcs_location" {
  description = "GCS bucket location"
  type        = string
  default     = "US"
}

variable "gcs_storage_class" {
  description = "Storage class: STANDARD, NEARLINE, COLDLINE"
  type        = string
  default     = "STANDARD"
}

# ── Networking ──────────────────────────────

variable "vpc_name" {
  description = "VPC network name"
  type        = string
  default     = "meddiagnose-vpc"
}

# ── Environment ─────────────────────────────

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "prod"
}
