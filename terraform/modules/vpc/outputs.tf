output "network_id" {
  value = google_compute_network.vpc.id
}

output "subnet_id" {
  value = google_compute_subnetwork.private.id
}

output "connector_id" {
  value = google_vpc_access_connector.connector.id
}
