variable "network_name" {
 description = <<-EOT
 Name of the VPC network (`google_compute_network.this`). Must be 1-63 characters, start with a
 lowercase letter, and contain only lowercase letters, numbers, and hyphens (no trailing
 hyphen) — RFC1035, matched against the live `google_compute_network` schema.

 This field is force-new: changing it destroys and recreates the network and, transitively,
 every subnetwork attached to it (see Architecture Notes).
 EOT
 type = string

 validation {
 condition = can(regex("^[a-z]([-a-z0-9]*[a-z0-9])?$", var.network_name)) && length(var.network_name) <= 63
 error_message = "network_name: must be 1-63 characters, start with a lowercase letter, and contain only lowercase letters, numbers, or hyphens (no trailing hyphen)."
 }
}

variable "routing_mode" {
 description = <<-EOT
 Network-wide dynamic routing mode used by Cloud Routers attached to this network.

 REGIONAL — Cloud Routers only advertise routes for subnetworks in their own region.
 GLOBAL — Cloud Routers advertise routes for all subnetworks in this network, across
 regions.

 Confirmed as a closed enum against the live `google_compute_network` schema (provider
 hashicorp/google ~> 7.0). Defaults to "REGIONAL" — the GCP API default and the narrower
 blast-radius choice for route advertisement.
 EOT
 type = string
 default = "REGIONAL"

 validation {
 condition = contains(["REGIONAL", "GLOBAL"], var.routing_mode)
 error_message = "routing_mode: must be one of \"REGIONAL\" or \"GLOBAL\"."
 }
}

variable "mtu" {
 description = <<-EOT
 Maximum Transmission Unit in bytes for the network. The GCP API accepts 1300-8896 (jumbo
 frames above 1500 bytes can be subject to TCP-MSS clamping or dropped with an ICMP
 Fragmentation-Needed message on paths with a smaller MTU — e.g. the public internet or peered
 VPCs with a different MTU). Defaults to 1460, matching the GCP API default.
 EOT
 type = number
 default = 1460

 validation {
 condition = var.mtu >= 1300 && var.mtu <= 8896
 error_message = "mtu: must be between 1300 and 8896 bytes (GCP-enforced range)."
 }
}

variable "subnetworks" {
 description = <<-EOT
 Map of subnetwork name => configuration. Each entry creates one regional
 `google_compute_subnetwork` attached to this module's network (`network =
 google_compute_network.this.id`). The map key becomes the subnetwork's `name` argument.

 {
 "app-subnet-use1" = {
 ip_cidr_range = "10.0.1.0/24" # required, force-new
 region = "us-east1" # required, force-new
 private_ip_google_access = true # default true — secure default
 flow_logs_enabled = true # default true — audit-logging secure default
 log_config = {
 aggregation_interval = "INTERVAL_5_SEC"
 flow_sampling = 0.5
 metadata = "INCLUDE_ALL_METADATA"
 metadata_fields = []
 filter_expr = "true"
 }
 secondary_ranges = {
 "pods" = "10.1.0.0/16"
 "services" = "10.2.0.0/20"
 }
 }
 "psc-nat-subnet-use1" = {
 ip_cidr_range = "10.0.9.0/24"
 region = "us-east1"
 purpose = "PRIVATE_SERVICE_CONNECT" # reserves the subnet for a PSC producer
 # service (terraform-google-service-attachment's
 # nat_subnets input) — closes the gap that
 # module's SCOPE.md documents
 }
 }

 `purpose` — force-new, defaults to unset (GCP API default: `"PRIVATE"`, a normal routable
 subnet). Confirmed closed set against the live schema: `PRIVATE`, `REGIONAL_MANAGED_PROXY`,
 `GLOBAL_MANAGED_PROXY`, `PRIVATE_SERVICE_CONNECT`, `PEER_MIGRATION`. (`PRIVATE_NAT` is
 Beta-launch-stage in the live schema and deliberately excluded per this module suite's GA-only policy.)
 A subnet with a non-`PRIVATE` purpose is reserved infrastructure for a specific GCP feature
 (Envoy-based regional/cross-regional load balancers, Private Service Connect, or network-peering
 migration) — it does not host ordinary workload VMs, and `secondary_ranges`/most other optional
 fields are not meaningful on it (the API will reject conflicting combinations at `apply`, not at
 this library's `plan`-time `validate`).

 `role` — only meaningful when `purpose = "REGIONAL_MANAGED_PROXY"` (`"ACTIVE"` or `"BACKUP"`,
 confirmed closed set); leave unset for every other purpose.

 `ip_cidr_range` and `region` are force-new — resizing a subnet's CIDR or moving it to a
 different region requires destroying and recreating the subnetwork, which is disruptive for
 any workload already attached (GKE alias IP ranges, instance network interfaces). Map keys
 (subnetwork names) must stay stable across applies for the same reason — renaming a key forces
 a destroy/recreate of that specific subnetwork rather than an in-place rename.

 `secondary_ranges` map keys become `secondary_ip_range.range_name` values (GKE pod/service
 alias-range names) — once a running GKE cluster references a secondary range name, renaming or
 removing that map key is a breaking change for that cluster's networking, not just this
 module's own state.

 `log_config` mirrors `google_compute_subnetwork`'s `log_config` nested block field-for-field,
 verified against the live schema; it is only emitted when `flow_logs_enabled = true`.
 EOT
 type = map(object({
 ip_cidr_range = string
 region = string
 private_ip_google_access = optional(bool, true)
 flow_logs_enabled = optional(bool, true)
 log_config = optional(object({
 aggregation_interval = optional(string, "INTERVAL_5_SEC")
 flow_sampling = optional(number, 0.5)
 metadata = optional(string, "INCLUDE_ALL_METADATA")
 metadata_fields = optional(list(string), [])
 filter_expr = optional(string, "true")
 }), {})
 secondary_ranges = optional(map(string), {})
 purpose = optional(string)
 role = optional(string)
 }))
 default = {}

 validation {
 condition = alltrue([
 for k, v in var.subnetworks: can(regex("^[a-z]([-a-z0-9]*[a-z0-9])?$", k)) && length(k) <= 63
 ])
 error_message = "subnetworks: each map key (subnetwork name) must be 1-63 characters, start with a lowercase letter, and contain only lowercase letters, numbers, or hyphens (no trailing hyphen)."
 }

 validation {
 condition = alltrue([
 for k, v in var.subnetworks: contains(["INTERVAL_5_SEC", "INTERVAL_30_SEC", "INTERVAL_1_MIN", "INTERVAL_5_MIN", "INTERVAL_10_MIN", "INTERVAL_15_MIN"],
 v.log_config.aggregation_interval)
 ])
 error_message = "subnetworks: log_config.aggregation_interval must be one of INTERVAL_5_SEC, INTERVAL_30_SEC, INTERVAL_1_MIN, INTERVAL_5_MIN, INTERVAL_10_MIN, INTERVAL_15_MIN."
 }

 validation {
 condition = alltrue([
 for k, v in var.subnetworks: contains(["EXCLUDE_ALL_METADATA", "INCLUDE_ALL_METADATA", "CUSTOM_METADATA"], v.log_config.metadata)
 ])
 error_message = "subnetworks: log_config.metadata must be one of EXCLUDE_ALL_METADATA, INCLUDE_ALL_METADATA, CUSTOM_METADATA."
 }

 validation {
 condition = alltrue([
 for k, v in var.subnetworks: v.log_config.flow_sampling >= 0 && v.log_config.flow_sampling <= 1
 ])
 error_message = "subnetworks: log_config.flow_sampling must be between 0 and 1."
 }

 validation {
 condition = alltrue([
 for k, v in var.subnetworks: v.purpose == null || contains(["PRIVATE", "REGIONAL_MANAGED_PROXY", "GLOBAL_MANAGED_PROXY", "PRIVATE_SERVICE_CONNECT", "PEER_MIGRATION"],
 v.purpose)
 ])
 error_message = "subnetworks: purpose must be one of PRIVATE, REGIONAL_MANAGED_PROXY, GLOBAL_MANAGED_PROXY, PRIVATE_SERVICE_CONNECT, PEER_MIGRATION (PRIVATE_NAT is Beta-only and excluded from this GA-only module)."
 }

 validation {
 condition = alltrue([
 for k, v in var.subnetworks: v.role == null || contains(["ACTIVE", "BACKUP"], v.role)
 ])
 error_message = "subnetworks: role must be \"ACTIVE\" or \"BACKUP\" when set."
 }

 validation {
 condition = alltrue([
 for k, v in var.subnetworks: v.role == null || v.purpose == "REGIONAL_MANAGED_PROXY"
 ])
 error_message = "subnetworks: role is only meaningful when purpose = \"REGIONAL_MANAGED_PROXY\" — leave it unset for every other purpose."
 }
}

variable "timeouts" {
 description = <<-EOT
 Optional create/update/delete timeouts for `google_compute_network.this`. All three actions
 are supported by the provider (20 minutes default each, per the live schema) — override only
 if network provisioning in the target project routinely exceeds the default.

 Applies to the network only. Subnetworks use the provider's own default timeouts (also 20
 minutes each) — see Architecture Notes for why per-subnetwork timeouts are not exposed in this
 version.
 EOT
 type = object({
 create = optional(string)
 update = optional(string)
 delete = optional(string)
 })
 default = null
}
