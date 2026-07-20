# google_compute_network does not expose a `labels` argument in the live provider schema
# (hashicorp/google ~> 7.0) — VPC networks are one of the few GCP resources with no label surface.
# google_compute_subnetwork likewise has no `labels` argument. Per this module suite's Rule 6 escape
# clause ("unless the resource genuinely does not support one — document why"), this module omits
# the universal-tail `labels` variable entirely rather than declaring a variable main.tf could
# never wire to either resource. See README Architecture Notes / SCOPE.md for the full note.

resource "google_compute_network" "this" {
 name = var.network_name
 auto_create_subnetworks = false
 routing_mode = var.routing_mode
 mtu = var.mtu

 dynamic "timeouts" {
 for_each = var.timeouts != null ? [var.timeouts]: []
 content {
 create = try(timeouts.value.create, null)
 update = try(timeouts.value.update, null)
 delete = try(timeouts.value.delete, null)
 }
 }
}

resource "google_compute_subnetwork" "subnetworks" {
 for_each = var.subnetworks

 name = each.key
 ip_cidr_range = each.value.ip_cidr_range
 region = each.value.region
 network = google_compute_network.this.id

 private_ip_google_access = try(each.value.private_ip_google_access, true)
 purpose = try(each.value.purpose, null)
 role = try(each.value.role, null)

 dynamic "log_config" {
 for_each = try(each.value.flow_logs_enabled, true) ? [each.value.log_config]: []
 content {
 aggregation_interval = try(log_config.value.aggregation_interval, "INTERVAL_5_SEC")
 flow_sampling = try(log_config.value.flow_sampling, 0.5)
 metadata = try(log_config.value.metadata, "INCLUDE_ALL_METADATA")
 metadata_fields = try(log_config.value.metadata_fields, [])
 filter_expr = try(log_config.value.filter_expr, "true")
 }
 }

 dynamic "secondary_ip_range" {
 for_each = each.value.secondary_ranges
 content {
 range_name = secondary_ip_range.key
 ip_cidr_range = secondary_ip_range.value
 }
 }
}
