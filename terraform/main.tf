terraform {
  required_version = ">= 1.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }

  # Store state in GCS (create bucket first: gsutil mb gs://meddiagnose-tf-state)
  backend "gcs" {
    bucket = "meddiagnose-tf-state"
    prefix = "terraform/state"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

# ── Enable required GCP APIs ──────────────────

resource "google_project_service" "apis" {
  for_each = toset([
    "run.googleapis.com",
    "sqladmin.googleapis.com",
    "redis.googleapis.com",
    "secretmanager.googleapis.com",
    "artifactregistry.googleapis.com",
    "vpcaccess.googleapis.com",
    "compute.googleapis.com",
    "bigquery.googleapis.com",
  ])
  service            = each.value
  disable_on_destroy = false
}

# ── Artifact Registry ────────────────────────

module "artifact_registry" {
  source        = "./modules/artifact-registry"
  project_id    = var.project_id
  region        = var.region
  repository_id = "meddiagnose"
  depends_on    = [google_project_service.apis]
}

# ── VPC Network ──────────────────────────────

module "vpc" {
  source     = "./modules/vpc"
  project_id = var.project_id
  region     = var.region
  vpc_name   = var.vpc_name
  depends_on = [google_project_service.apis]
}

# ── Cloud SQL (PostgreSQL) ───────────────────

module "cloud_sql" {
  source                 = "./modules/cloud-sql"
  project_id             = var.project_id
  region                 = var.region
  environment            = var.environment
  tier                   = var.db_tier
  disk_size_gb           = var.db_disk_size_gb
  disk_autoresize        = var.db_disk_autoresize
  ha_enabled             = var.db_ha_enabled
  backup_enabled         = var.db_backup_enabled
  point_in_time_recovery = var.db_point_in_time_recovery
  vpc_network_id         = module.vpc.network_id
  depends_on             = [google_project_service.apis]
}

# ── Memorystore (Redis) ─────────────────────

module "redis" {
  source         = "./modules/redis"
  project_id     = var.project_id
  region         = var.region
  environment    = var.environment
  tier           = var.redis_tier
  memory_size_gb = var.redis_memory_size_gb
  redis_version  = var.redis_version
  vpc_network_id = module.vpc.network_id
  depends_on     = [google_project_service.apis]
}

# ── Secret Manager ──────────────────────────

module "secrets" {
  source       = "./modules/secret-manager"
  project_id   = var.project_id
  database_url = module.cloud_sql.connection_url
  redis_url    = module.redis.connection_url
  depends_on   = [google_project_service.apis]
}

# ── GCS Bucket (uploads) ────────────────────

module "gcs" {
  source        = "./modules/gcs"
  project_id    = var.project_id
  environment   = var.environment
  location      = var.gcs_location
  storage_class = var.gcs_storage_class
  depends_on    = [google_project_service.apis]
}

# ── BigQuery (Analytics) ────────────────────

module "bigquery" {
  source      = "./modules/bigquery"
  project_id  = var.project_id
  location    = var.gcs_location
  environment = var.environment
  depends_on  = [google_project_service.apis]
}

# ── Cloud Run: API ──────────────────────────

module "api" {
  source              = "./modules/cloud-run"
  project_id          = var.project_id
  region              = var.region
  service_name        = "meddiagnose-api"
  image               = var.api_image
  port                = 8000
  cpu                 = var.api_cpu
  memory              = var.api_memory
  min_instances       = var.api_min_instances
  max_instances       = var.api_max_instances
  concurrency         = var.api_concurrency
  timeout             = var.api_timeout
  vpc_connector_id    = module.vpc.connector_id
  service_account_email = google_service_account.api.email

  env_vars = {
    DEBUG                 = "false"
    LOG_FORMAT            = "json"
    USE_REDIS_FOR_LIMITER = "true"
    STORAGE_BACKEND       = "gcs"
    GCS_BUCKET            = module.gcs.bucket_name
    BQ_DATASET_ID         = module.bigquery.dataset_id
    BQ_EXPORT_ENABLED     = "true"
    GCP_PROJECT_ID        = var.project_id
  }

  secret_env_vars = {
    DATABASE_URL = module.secrets.database_url_secret_id
    REDIS_URL    = module.secrets.redis_url_secret_id
    SECRET_KEY   = module.secrets.secret_key_secret_id
  }

  depends_on = [google_project_service.apis]
}

# ── Service Account for API ─────────────────

resource "google_service_account" "api" {
  account_id   = "meddiagnose-api"
  display_name = "MedDiagnose API Service Account"
}

resource "google_project_iam_member" "api_secret_accessor" {
  project = var.project_id
  role    = "roles/secretmanager.secretAccessor"
  member  = "serviceAccount:${google_service_account.api.email}"
}

resource "google_project_iam_member" "api_storage_admin" {
  project = var.project_id
  role    = "roles/storage.objectAdmin"
  member  = "serviceAccount:${google_service_account.api.email}"
}

resource "google_project_iam_member" "api_cloudsql_client" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = "serviceAccount:${google_service_account.api.email}"
}

resource "google_project_iam_member" "api_bigquery_editor" {
  project = var.project_id
  role    = "roles/bigquery.dataEditor"
  member  = "serviceAccount:${google_service_account.api.email}"
}

resource "google_project_iam_member" "api_bigquery_job_user" {
  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.api.email}"
}
