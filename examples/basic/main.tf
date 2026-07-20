# Basic example — matches the README Quick Start.
#
# The caller's root module is responsible for configuring the `google` provider (ADC, WIF, or a
# service-account key per our authentication model); this example intentionally omits a
# `provider "google" {}` block for the same reason the module itself omits one.

terraform {
 required_version = ">= 1.12.0"

 required_providers {
 google = {
 source = "hashicorp/google"
 version = "~> 7.0"
 }
 }
}

module "vpc_network" {
 source = "../../"

 network_name = "casey-prod-networking"
 routing_mode = "REGIONAL"

 subnetworks = {
 "app-subnet-use1" = {
 ip_cidr_range = "10.0.1.0/24"
 region = "us-east1"
 }
 }
}

output "network_id" {
 value = module.vpc_network.id
}

output "network_self_link" {
 value = module.vpc_network.self_link
}

output "subnetwork_self_links" {
 value = module.vpc_network.subnetwork_self_links
}
