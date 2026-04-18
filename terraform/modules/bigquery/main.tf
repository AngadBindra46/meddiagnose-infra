resource "google_bigquery_dataset" "analytics" {
  dataset_id    = var.dataset_id
  friendly_name = "MedDiagnose Analytics"
  description   = "Diagnosis feedback and model performance analytics"
  location      = var.location
  project       = var.project_id

  labels = {
    environment = var.environment
    managed_by  = "terraform"
  }
}

resource "google_bigquery_table" "diagnosis_feedback" {
  dataset_id          = google_bigquery_dataset.analytics.dataset_id
  table_id            = "diagnosis_feedback"
  project             = var.project_id
  deletion_protection = false

  time_partitioning {
    type  = "DAY"
    field = "created_at"
  }

  clustering = ["feedback_category", "ai_model_version_snapshot"]

  schema = jsonencode([
    { name = "id", type = "INTEGER", mode = "REQUIRED" },
    { name = "diagnosis_id", type = "INTEGER", mode = "REQUIRED" },
    { name = "reviewer_id", type = "INTEGER", mode = "REQUIRED" },
    { name = "ai_was_correct", type = "BOOLEAN", mode = "REQUIRED" },
    { name = "feedback_category", type = "STRING", mode = "REQUIRED" },
    { name = "confidence_appropriate", type = "BOOLEAN", mode = "NULLABLE" },
    { name = "severity_mismatch", type = "BOOLEAN", mode = "NULLABLE" },
    { name = "missed_diagnoses", type = "JSON", mode = "NULLABLE" },
    { name = "incorrect_medications", type = "JSON", mode = "NULLABLE" },
    { name = "feedback_notes", type = "STRING", mode = "NULLABLE" },
    { name = "ai_diagnosis_snapshot", type = "STRING", mode = "NULLABLE" },
    { name = "ai_confidence_snapshot", type = "FLOAT64", mode = "NULLABLE" },
    { name = "ai_severity_snapshot", type = "STRING", mode = "NULLABLE" },
    { name = "ai_model_version_snapshot", type = "STRING", mode = "NULLABLE" },
    { name = "final_diagnosis_snapshot", type = "STRING", mode = "NULLABLE" },
    { name = "created_at", type = "TIMESTAMP", mode = "NULLABLE" },
  ])
}
