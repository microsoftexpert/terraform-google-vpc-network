output "id" {
 description = "The network's Terraform-internal resource id (`projects/{{project}}/global/networks/{{name}}` format)."
 value = google_compute_network.this.id
}

output "self_link" {
 description = "The network's self_link (full GCP API URL form). Most compute/GKE modules that take a network-adjacent argument expect this form rather than `id`."
 value = google_compute_network.this.self_link
}

output "name" {
 description = "The network's name."
 value = google_compute_network.this.name
}

output "subnetwork_self_links" {
 description = "Map of subnetwork name => subnetwork self_link (full GCP API URL form)."
 value = { for k, v in google_compute_subnetwork.subnetworks: k => v.self_link }
}

output "subnetwork_ids" {
 description = "Map of subnetwork name => subnetwork Terraform-internal resource id."
 value = { for k, v in google_compute_subnetwork.subnetworks: k => v.id }
}
