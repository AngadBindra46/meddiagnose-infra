output "dataset_id" {
  value = google_bigquery_dataset.analytics.dataset_id
}

output "feedback_table_id" {
  value = google_bigquery_table.diagnosis_feedback.table_id
}
