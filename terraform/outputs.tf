output "api_url" {
  description = "Cloud Run API URL"
  value       = module.api.service_url
}

output "docker_registry" {
  description = "Artifact Registry URL for pushing images"
  value       = module.artifact_registry.repository_url
}

output "database_connection" {
  description = "Cloud SQL connection name (for Cloud SQL Proxy)"
  value       = module.cloud_sql.connection_name
  sensitive   = true
}

output "redis_host" {
  description = "Memorystore Redis host"
  value       = module.redis.host
}

output "gcs_bucket" {
  description = "GCS bucket for uploads"
  value       = module.gcs.bucket_name
}

output "bigquery_dataset" {
  description = "BigQuery dataset for analytics"
  value       = module.bigquery.dataset_id
}
