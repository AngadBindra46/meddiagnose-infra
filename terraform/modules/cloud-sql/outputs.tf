output "connection_name" {
  value = google_sql_database_instance.postgres.connection_name
}

output "connection_url" {
  value     = "postgresql+asyncpg://meddiagnose:${random_password.db_password.result}@/${google_sql_database.meddiagnose.name}?host=/cloudsql/${google_sql_database_instance.postgres.connection_name}"
  sensitive = true
}

output "instance_name" {
  value = google_sql_database_instance.postgres.name
}
