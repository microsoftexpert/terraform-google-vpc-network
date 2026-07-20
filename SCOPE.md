# SCOPE.md — terraform-google-vpc-network

## Design intent
Provisions a single VPC network (`google_compute_network.this`) and its regional subnetworks
(`google_compute_subnetwork`, `for_each` over `var.subnetworks`) as one coherent unit, since
subnetworks have no independent lifecycle meaning without a parent network and every downstream
Casey's networking/compute/GKE module needs a stable network + subnetwork identity to attach to.
`auto_create_subnetworks` is fixed to `false` (never a caller-exposed variable) so subnetwork
creation stays explicit and `for_each`-managed rather than left to GCP's implicit per-region
auto-subnet behavior — this is a deliberate secure/predictable-by-default choice, not an oversight.

## In scope
- `google_compute_network.this` (single)
- `google_compute_subnetwork.subnetworks` (`for_each` over `var.subnetworks`)

## Out of scope / consumed by id
- Firewall rules (owned by `terraform-google-firewall-policy`, references this module's network id/self_link)
- Cloud Router + Cloud NAT (owned by `terraform-google-cloud-router`, references this module's network id)
- VPC peering connections (owned by `terraform-google-vpc-peering`, references this module's network self_link)
- Compute instances, instance templates, managed instance groups, GKE clusters (owned by their own
  modules; reference this module's network id/self_link and subnetwork self_links)

## Consumes
| Input | Type | Source module |
|---|---|---|
| _(none — this is a foundational module)_ | | |

## 🔑 Required IAM Roles
- `roles/compute.networkAdmin` — create/modify/delete the VPC network and its subnetworks on the target project

## ☁️ GCP Prerequisites
- `compute.googleapis.com` API enabled on the target project (via `terraform-google-project-services`)
- Confirm the target project's per-project VPC network quota is not already exhausted (GCP default
  quota is rarely hit but occasionally significant in projects with many pre-existing networks) —
  this is an `apply`-time-only failure mode, invisible to `terraform validate`
- No standard org policy is known to block a network/subnetworks with
  `auto_create_subnetworks = false`; org policies affecting *consumers* of this network (e.g.
  `constraints/compute.vmExternalIpAccess`) are documented in those consuming modules, not here

## Emits
| Output | Description | Consumed by |
|---|---|---|
| `id` | Network resource id (`projects/{{project}}/global/networks/{{name}}` form) | `terraform-google-firewall-policy`, `terraform-google-cloud-router`, any module referencing the network by Terraform-internal id |
| `self_link` | Network self-link (full GCP API URL form) | `terraform-google-vpc-peering`, `terraform-google-compute-instance`, `terraform-google-instance-template`, `terraform-google-gke-cluster`, `terraform-google-managed-instance-group` — most compute/GKE network-adjacent arguments want the self_link form |
| `name` | Network name (string) | Callers/compositions needing the bare name for display or a name-typed argument |
| `subnetwork_self_links` | Map of subnetwork key → subnetwork self_link | `terraform-google-compute-instance`, `terraform-google-instance-template`, `terraform-google-managed-instance-group`, `terraform-google-gke-cluster` — modules needing a specific subnet's self_link |
| `subnetwork_ids` | Map of subnetwork key → subnetwork id | Compositions needing the Terraform-internal id form for a specific subnetwork |

## Provider gotchas
- `auto_create_subnetworks` is force-new on `google_compute_network` — changing it destroys and
  recreates the network. This module hardcodes it to `false` (never exposed as a variable) so
  subnetwork creation stays explicit and `for_each`-managed.
- `google_compute_subnetwork`'s `ip_cidr_range` and `region` are both force-new — resizing a
  subnet's CIDR or moving it to a different region requires destroying and recreating the
  subnetwork, disruptive for any workload already attached (GKE alias IP ranges, instance
  network interfaces).
- Subnetwork `for_each` keys (names) must stay stable across applies — renaming a map key forces a
  destroy/recreate of that specific subnetwork rather than an in-place rename.
- `secondary_ip_range` names (GKE pod/service alias ranges) are keyed by `range_name`; once a
  running GKE cluster references a secondary range name, renaming or removing that map key is a
  breaking change for that cluster's networking, not just this module's own state.
- IAM propagation delay: not applicable to this module directly (it grants no IAM), but a
  composition that grants `roles/compute.networkAdmin` immediately before this module's apply may
  see a transient permission-denied error for up to ~60 seconds after the grant.

## Design decisions
- `auto_create_subnetworks` is fixed to `false` and never exposed as a variable — the house
  standard requires subnetworks to be explicit, `for_each`-managed, keyed resources; auto-created
  subnets would bypass the module's own child-collection contract.
- Subnetwork `region` is not validated against a hardcoded region allow-list (GCP adds regions over
  time; a hardcoded list would go stale) — an invalid region string is caught by the GCP API at
  apply time instead.
- Secondary IP ranges are modeled as `map(string)` (range name → CIDR) rather than a list, since
  GKE and other consumers reference secondary ranges by stable name.
- `flow_logs_enabled`/`log_config` default to enabled (see README Design Principles) — favoring
  audit-log visibility over reduced Cloud Logging cost, consistent with this module suite's
  audit-logging secure-default convention.
- **No `labels` variable.** Verified against the live `hashicorp/google ~> 7.0` schema
  (confirmed against the live provider schema for both `google_compute_network` and
  `google_compute_subnetwork`): neither resource exposes a `labels` argument — VPC networks and
  subnetworks are among the small set of GCP resources with no label surface (the closest analog,
  `params.resource_manager_tags`, is a materially different mechanism and out of scope for
  v1.0.0). This module suite's Rule 6 explicitly
  allows omitting the universal-tail `labels` variable when "the resource genuinely does not
  support one" provided the reason is documented — this is that case. Do not add a `labels`
  variable in a future revision without first re-confirming the schema still lacks the argument.
- **`timeouts` applies to `google_compute_network.this` only**, not to individual subnetworks.
  Both resources support `create`/`update`/`delete` (20 minutes default each, per the live
  schema), but subnetwork provisioning is fast and rarely needs an override; a per-subnetwork
  `timeouts` override was judged unnecessary complexity for v1.0.0 and can be added later without
  a breaking change (it would be a new optional field on the `subnetworks` object).
