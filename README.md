# ☁️ Google Cloud **VPC Network** Terraform Module

> Provisions a single VPC network (`google_compute_network`) and its regional subnetworks
> (`google_compute_subnetwork`, `for_each`-managed, including GKE pod/service secondary IP
> ranges) as one coherent unit. Targets `hashicorp/google ~> 7.0`, Terraform `>= 1.12.0`.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?logo=terraform&logoColor=white)
![Provider](https://img.shields.io/badge/hashicorp%2Fgoogle-~%3E7.0-4285F4?logo=googlecloud&logoColor=white)
![Version](https://img.shields.io/badge/module-v1.0.0-1F6FEB)
![Type](https://img.shields.io/badge/type-Composite-8957E5)
![Resources](https://img.shields.io/badge/resources-2%20resources-2E7D32)
![Posture](https://img.shields.io/badge/posture-plan--only-174EA6)

---

## 🧩 Overview

- 🌐 Provisions one custom-mode VPC network (`google_compute_network.this`) — `auto_create_subnetworks`
 is hardcoded to `false` and is never a caller-exposed variable.
- 🧵 Manages any number of regional subnetworks (`google_compute_subnetwork.subnetworks`) via
 `for_each` over `var.subnetworks`, keyed by subnetwork name.
- 🛰️ Supports GKE pod/service secondary IP alias ranges per subnetwork (`secondary_ip_range`,
 keyed by `range_name`).
- 📊 Optional VPC Flow Logs (`log_config`) per subnetwork — enabled by default.
- 🔒 No implicit subnet auto-creation — every subnetwork is explicit, keyed, and reviewable in a
 `terraform plan` before it exists.

> 💡 **Why it matters:** This is our foundational GCP networking module. Every downstream
> networking/compute/GKE module needs a stable network and subnetwork identity to attach to —
> `terraform-google-cloud-router`, `terraform-google-vpc-peering`, `terraform-google-firewall-policy`,
> `terraform-google-gke-cluster`, `terraform-google-compute-instance`, `terraform-google-instance-template`, and
> `terraform-google-managed-instance-group` all consume this module's `id`/`self_link` outputs.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits

This module has **no upstream Consumes entry** — it is foundational within the GCP catalog
(no keystone/target sibling module it depends on). The diagram below renders it as the source
node, with outbound edges to every known consuming sibling.

```mermaid
flowchart LR
 vpc["terraform-google-vpc-network"]:::self
 router["terraform-google-cloud-router"]:::sibling
 peering["terraform-google-vpc-peering"]:::sibling
 firewall["terraform-google-firewall-policy"]:::sibling
 gke["terraform-google-gke-cluster"]:::sibling
 instance["terraform-google-compute-instance"]:::sibling
 template["terraform-google-instance-template"]:::sibling
 mig["terraform-google-managed-instance-group"]:::sibling

 vpc -->|"network id"| router
 vpc -->|"network self_link"| peering
 vpc -->|"network id"| firewall
 vpc -->|"network self_link + subnetwork_self_links"| gke
 vpc -->|"network self_link + subnetwork_self_links"| instance
 vpc -->|"network self_link + subnetwork_self_links"| template
 vpc -->|"network self_link + subnetwork_self_links"| mig

 classDef self fill:#4285F4,color:#FFFFFF,stroke:#174EA6,stroke-width:2px;
 classDef sibling fill:#ECEFF1,color:#263238,stroke:#90A4AE,stroke-width:1px;
```

*Validated via the Mermaid Chart MCP (`validate_and_render_mermaid_diagram`) before embedding.*

---

## 🧬 What this builds

```mermaid
flowchart TB
 subgraph Module["terraform-google-vpc-network"]
 direction TB
 net["google_compute_network.this<br/>(keystone)"]:::keystone
 sub1["google_compute_subnetwork.subnetworks<br/>for_each var.subnetworks"]:::child
 sec["secondary_ip_range (dynamic)<br/>for_each each.value.secondary_ranges"]:::nested
 log["log_config (dynamic)<br/>when flow_logs_enabled = true"]:::nested
 end

 net -->|"network = google_compute_network.this.id"| sub1
 sub1 --> sec
 sub1 --> log

 classDef keystone fill:#174EA6,color:#FFFFFF,stroke:#0D47A1,stroke-width:2px;
 classDef child fill:#4285F4,color:#FFFFFF,stroke:#174EA6,stroke-width:2px;
 classDef nested fill:#ECEFF1,color:#263238,stroke:#90A4AE,stroke-width:1px;
```

*Validated via the Mermaid Chart MCP before embedding.*

**Resource inventory (2 resources):**

| Resource | Count | Role |
|---|---|---|
| `google_compute_network.this` | 1 | Keystone VPC network, custom subnet mode |
| `google_compute_subnetwork.subnetworks` | `for_each` over `var.subnetworks` | Regional subnetworks, each with optional flow logs and secondary ranges |

---

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/google` | `~> 7.0` |
| Provider block | None — the caller's root module configures `google` (ADC, WIF, or a service-account key per our authentication model) |

**Schema notes that bite:**

- `google_compute_network` and `google_compute_subnetwork` **do not expose a `labels` argument**
 in the live `~> 7.0` schema — confirmed directly against the live provider documentation for both
 resources. VPC networks/subnetworks are among the small set of GCP resources with no label
 surface, so this module intentionally has no `labels` variable (see Architecture Notes).
- `auto_create_subnetworks` is force-new on `google_compute_network` — this module hardcodes it to
 `false` and never exposes it, so the force-new risk never surfaces to a caller.
- `ip_cidr_range` and `region` on `google_compute_subnetwork` are effectively force-new for this
 module's purposes — resizing a CIDR or moving a subnet to a different region requires a
 destroy/recreate, disruptive to any attached workload (GKE alias ranges, instance NICs).
- `routing_mode` is a genuine closed enum (`REGIONAL` / `GLOBAL`), confirmed against the live
 v7.39.0 schema — not assumed.
- `mtu` accepts `1300`-`8896`; values outside that range are rejected by the GCP API, not merely a
 display default — this module validates the range at plan time.
- `secondary_ip_range.range_name` values are consumed by GKE as alias-range names — renaming or
 removing a `secondary_ranges` map key is a breaking change for any cluster already referencing
 it, not just a Terraform-state concern.

---

## 🔑 Required IAM Roles

- `roles/compute.networkAdmin` — create/modify/delete the VPC network and its subnetworks on the
 target project.

*(Sourced directly from SCOPE.md — not re-derived.)*

---

## ☁️ GCP Prerequisites

- `compute.googleapis.com` API enabled on the target project (via `terraform-google-project-services`,
 applied first).
- Confirm the target project's per-project VPC network quota is not already exhausted — an
 `apply`-time-only failure mode, invisible to `terraform validate`.
- No standard org policy is known to block a network/subnetworks with
 `auto_create_subnetworks = false`. Org policies affecting *consumers* of this network (e.g.
 `constraints/compute.vmExternalIpAccess`) are documented in those consuming modules, not here.

*(Sourced directly from SCOPE.md — not re-derived.)*

---

## 📁 Module Structure

```
terraform-google-vpc-network/
├── providers.tf # required_providers (hashicorp/google ~> 7.0) + required_version — no provider {} block
├── variables.tf # network_name, routing_mode, mtu, subnetworks, timeouts
├── main.tf # google_compute_network.this + google_compute_subnetwork.subnetworks (for_each)
├── outputs.tf # id, self_link, name, subnetwork_self_links, subnetwork_ids
├── README.md # this file
├── SCOPE.md # cross-module contract
└── examples/ # runnable example(s) matching the Quick Start below
```

---

## ⚙️ Quick Start

```hcl
# Caller's root module configures the google provider (ADC, WIF, or a service-account key) —
# this module never declares project/region/zone/credentials variables.

module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-prod-networking"
  routing_mode = "REGIONAL"

  subnetworks = {
    "app-subnet-use1" = {
      ip_cidr_range = "10.0.1.0/24"
      region        = "us-east1"
    }
  }
}
```

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source module |
|---|---|---|
| _(none — this is a foundational module)_ | | |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | Network resource id (`projects/{{project}}/global/networks/{{name}}` form) | `terraform-google-firewall-policy`, `terraform-google-cloud-router`, any module referencing the network by Terraform-internal id |
| `self_link` | Network self-link (full GCP API URL form) | `terraform-google-vpc-peering`, `terraform-google-compute-instance`, `terraform-google-instance-template`, `terraform-google-gke-cluster`, `terraform-google-managed-instance-group` |
| `name` | Network name (string) | Callers/compositions needing the bare name for display or a name-typed argument |
| `subnetwork_self_links` | Map of subnetwork key → subnetwork self_link | `terraform-google-compute-instance`, `terraform-google-instance-template`, `terraform-google-managed-instance-group`, `terraform-google-gke-cluster` |
| `subnetwork_ids` | Map of subnetwork key → subnetwork id | Compositions needing the Terraform-internal id form for a specific subnetwork |

---

## 📚 Example Library

<details><summary><strong>1 · Minimal network, no subnetworks</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-shared-network"
}
```

> ℹ️ `subnetworks` defaults to `{}` — a network with no subnetworks is a valid (if unusual)
> starting point for a composition that adds subnets in a later apply.

</details>

<details><summary><strong>2 · Single regional subnetwork</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-app-network"

  subnetworks = {
    "app-subnet-use1" = {
      ip_cidr_range = "10.0.1.0/24"
      region        = "us-east1"
    }
  }
}
```

> 💡 `private_ip_google_access` and `flow_logs_enabled` default to `true` — the secure defaults
> apply even when the entry supplies only the two required fields.

</details>

<details><summary><strong>3 · Multiple subnetworks across regions</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-multiregion-network"

  subnetworks = {
    "app-subnet-use1" = {
      ip_cidr_range = "10.0.1.0/24"
      region        = "us-east1"
    }
    "app-subnet-usw1" = {
      ip_cidr_range = "10.0.2.0/24"
      region        = "us-west1"
    }
  }
}
```

> ⚠️ Subnetwork map keys become the GCP resource `name` — keep them stable once other modules or
> workloads reference the corresponding `subnetwork_ids`/`subnetwork_self_links` map entry.

</details>

<details><summary><strong>4 · GLOBAL routing mode for cross-region BGP advertisement</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-global-routing-network"
  routing_mode = "GLOBAL"

  subnetworks = {
    "hub-subnet-use1" = {
      ip_cidr_range = "10.10.0.0/24"
      region        = "us-east1"
    }
  }
}
```

> ℹ️ `routing_mode` defaults to `REGIONAL` (narrower blast radius for route advertisement). Set
> `GLOBAL` explicitly when Cloud Routers in one region must advertise routes for subnetworks in
> another.

</details>

<details><summary><strong>5 · Custom MTU for jumbo frames</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-jumbo-frame-network"
  mtu          = 8896

  subnetworks = {
    "hpc-subnet-use1" = {
      ip_cidr_range = "10.20.0.0/24"
      region        = "us-east1"
    }
  }
}
```

> ⚠️ Packets larger than 1500 bytes can be TCP-MSS clamped or dropped with an ICMP
> Fragmentation-Needed message on any path segment with a smaller MTU (public internet, some
> peered VPCs). Confirm every hop in the path supports the configured MTU before relying on it.

</details>

<details><summary><strong>6 · Subnetwork with GKE secondary ranges (pods/services)</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-gke-network"

  subnetworks = {
    "gke-subnet-use1" = {
      ip_cidr_range = "10.30.0.0/20"
      region        = "us-east1"
      secondary_ranges = {
        "pods"     = "10.31.0.0/16"
        "services" = "10.32.0.0/20"
      }
    }
  }
}
```

> 🔒 `secondary_ranges` keys become `secondary_ip_range.range_name` values that a `google_container_cluster`
> resource references by name — keep these keys stable once a running GKE cluster depends on them.

</details>

<details><summary><strong>7 · Multiple GKE clusters, one secondary-range set per subnetwork</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-multi-gke-network"

  subnetworks = {
    "gke-subnet-cluster-a" = {
      ip_cidr_range = "10.40.0.0/20"
      region        = "us-east1"
      secondary_ranges = {
        "pods-a"     = "10.41.0.0/16"
        "services-a" = "10.42.0.0/20"
      }
    }
    "gke-subnet-cluster-b" = {
      ip_cidr_range = "10.50.0.0/20"
      region        = "us-west1"
      secondary_ranges = {
        "pods-b"     = "10.51.0.0/16"
        "services-b" = "10.52.0.0/20"
      }
    }
  }
}
```

> ℹ️ Two independent GKE clusters typically want two independent subnetworks, each with its own
> pod/service secondary ranges, rather than sharing one subnetwork's ranges.

</details>

<details><summary><strong>8 · Disabling Private Google Access for a legacy subnet</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-legacy-network"

  subnetworks = {
    "legacy-subnet-use1" = {
      ip_cidr_range            = "10.60.0.0/24"
      region                   = "us-east1"
      private_ip_google_access = false
    }
  }
}
```

> ⚠️ `private_ip_google_access` defaults to `true` (secure default). Disabling it means VMs
> without an external IP in this subnet lose access to Google APIs/services — only opt out for a
> workload with a documented reason (e.g. an explicit NAT/proxy path already in place).

</details>

<details><summary><strong>9 · Disabling VPC Flow Logs for a low-cost/dev subnet</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-dev-network"

  subnetworks = {
    "dev-subnet-use1" = {
      ip_cidr_range     = "10.70.0.0/24"
      region            = "us-east1"
      flow_logs_enabled = false
    }
  }
}
```

> ⚠️ `flow_logs_enabled` defaults to `true` per this module suite's audit-logging secure-default convention.
> Disabling it trades away flow-level audit visibility for reduced Cloud Logging cost — document
> the compliance rationale in the calling composition if used outside a genuine dev/sandbox
> environment.

</details>

<details><summary><strong>10 · Custom flow log aggregation interval and sampling rate</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-tuned-logging-network"

  subnetworks = {
    "app-subnet-use1" = {
      ip_cidr_range = "10.80.0.0/24"
      region        = "us-east1"
      log_config = {
        aggregation_interval = "INTERVAL_1_MIN"
        flow_sampling        = 1.0
        metadata             = "CUSTOM_METADATA"
        metadata_fields      = ["src_instance", "dest_instance"]
      }
    }
  }
}
```

> 💡 `flow_sampling = 1.0` reports every collected flow log (higher fidelity, higher Cloud Logging
> cost); the module default of `0.5` reports half.

</details>

<details><summary><strong>11 · Custom create/update/delete timeouts for the network</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-slow-provisioning-network"

  timeouts = {
    create = "30m"
    update = "30m"
    delete = "30m"
  }

  subnetworks = {
    "app-subnet-use1" = {
      ip_cidr_range = "10.90.0.0/24"
      region        = "us-east1"
    }
  }
}
```

> ℹ️ `timeouts` applies to `google_compute_network.this` only (the provider default is 20 minutes
> for each action). Subnetworks use the provider's own default timeouts in this version — see
> Architecture Notes.

</details>

<details><summary><strong>12 · Wide multi-region subnetwork layout for a global compute fleet</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-global-fleet-network"
  routing_mode = "GLOBAL"

  subnetworks = {
    "fleet-subnet-use1" = { ip_cidr_range = "10.100.0.0/22", region = "us-east1" }
    "fleet-subnet-usw1" = { ip_cidr_range = "10.101.0.0/22", region = "us-west1" }
    "fleet-subnet-euw1" = { ip_cidr_range = "10.102.0.0/22", region = "europe-west1" }
  }
}
```

> ℹ️ `region` is not validated against a hardcoded allow-list (GCP adds regions over time); an
> invalid region string is caught by the GCP API at apply time, not at `plan`.

</details>

<details><summary><strong>13 · Private Service Connect subnet for a producer service attachment</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-prod-networking"

  subnetworks = {
    "app-subnet-use1" = {
      ip_cidr_range = "10.0.1.0/24"
      region        = "us-east1"
    }
    "psc-nat-subnet-use1" = {
      ip_cidr_range = "10.0.9.0/24"
      region        = "us-east1"
      purpose       = "PRIVATE_SERVICE_CONNECT"
    }
  }
}
```

> 🔒 A `PRIVATE_SERVICE_CONNECT`-purpose subnet reserves address space for PSC's internal NAT
> mechanism — it hosts no workload VMs. This is exactly the `nat_subnets` input
> `terraform-google-service-attachment` needs; that module's own SCOPE.md previously documented this as
> an unfilled gap since `subnetworks` had no `purpose` field. `auto_create_subnetworks` is always
> `false` regardless of `purpose` — there is no variable to flip it.

</details>

<details><summary><strong>14 · Renaming-safe subnetwork key pattern</strong></summary>

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-stable-keys-network"

  subnetworks = {
    # Keyed by a stable logical name, not by CIDR or region — CIDR/region changes on the *value*
    # side still force a destroy/recreate of that one subnetwork, but the *map key* itself never
    # needs to change for that reason.
    "app-primary" = {
      ip_cidr_range = "10.110.0.0/24"
      region        = "us-east1"
    }
  }
}
```

> ⚠️ Renaming a `subnetworks` map key is itself a destroy/recreate of that subnetwork (Terraform
> sees a removed key + an added key, not a rename) — treat map keys as part of the module's
> long-term contract, not a cosmetic label.

</details>

<details><summary><strong>15 · 🏗️ End-to-end composition</strong></summary>

Wires this module's `id`, `self_link`, and `subnetwork_self_links` outputs into
`terraform-google-cloud-router`'s network input and `terraform-google-firewall-policy`'s network input,
reflecting the Emits/Consumed-by relationships documented in SCOPE.md.

```hcl
module "vpc_network" {
  source = "git::https://github.com/microsoftexpert/terraform-google-vpc-network.git?ref=v1.0.0"

  network_name = "casey-prod-networking"
  routing_mode = "REGIONAL"

  subnetworks = {
    "app-subnet-use1" = {
      ip_cidr_range = "10.0.1.0/24"
      region        = "us-east1"
      secondary_ranges = {
        "pods"     = "10.1.0.0/16"
        "services" = "10.2.0.0/20"
      }
    }
  }
}

module "cloud_router" {
  source = "git::https://github.com/microsoftexpert/terraform-google-cloud-router.git?ref=v1.0.0"

  # Consumes this module's network id (Emits table row: `id`).
  network = module.vpc_network.id
  region  = "us-east1"
}

module "firewall_policy" {
  source = "git::https://github.com/microsoftexpert/terraform-google-firewall-policy.git?ref=v1.0.0"

  # Consumes this module's network id (Emits table row: `id`).
  network = module.vpc_network.id
}
```

> 💡 `module.vpc_network.subnetwork_self_links["app-subnet-use1"]` is the value a
> `terraform-google-gke-cluster` or `terraform-google-compute-instance` composition would reference for this
> specific subnetwork's `self_link` form.

</details>

---

## 📥 Inputs

| Variable | Type | Default | Notes |
|---|---|---|---|
| `network_name` | `string` | — (required) | Force-new; RFC1035 name format |
| `routing_mode` | `string` | `"REGIONAL"` | Closed enum: `REGIONAL`, `GLOBAL` |
| `mtu` | `number` | `1460` | Validated range: 1300-8896 |
| `subnetworks` | `map(object({...}))` | `{}` | Keyed by subnetwork name — see full schema below |
| `timeouts` | `object({...})` | `null` | Applies to the network only |

<details><summary><strong>Full <code>subnetworks</code> object schema</strong></summary>

```hcl
variable "subnetworks" {
  type = map(object({
    ip_cidr_range            = string
    region                   = string
    private_ip_google_access = optional(bool, true)
    flow_logs_enabled        = optional(bool, true)
    log_config = optional(object({
      aggregation_interval = optional(string, "INTERVAL_5_SEC")
      flow_sampling        = optional(number, 0.5)
      metadata             = optional(string, "INCLUDE_ALL_METADATA")
      metadata_fields      = optional(list(string), [])
      filter_expr          = optional(string, "true")
    }), {})
    secondary_ranges = optional(map(string), {})
    purpose          = optional(string)
    role             = optional(string)
  }))
  default = {}
}
```

`purpose` (force-new) reserves a subnet for a specific GCP feature instead of ordinary workload
traffic — closed set `PRIVATE` (default), `REGIONAL_MANAGED_PROXY`, `GLOBAL_MANAGED_PROXY`,
`PRIVATE_SERVICE_CONNECT`, `PEER_MIGRATION`. A `PRIVATE_SERVICE_CONNECT`-purpose subnet is exactly
what `terraform-google-service-attachment`'s `nat_subnets` input needs — see Example 13 below. `role`
(`ACTIVE`/`BACKUP`) only applies when `purpose = "REGIONAL_MANAGED_PROXY"`.

</details>

<details><summary><strong>Full <code>timeouts</code> object schema</strong></summary>

```hcl
variable "timeouts" {
  type = object({
    create = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}
```

</details>

---

## 🧾 Outputs

| Output | Description | Sensitive |
|---|---|---|
| `id` | Network Terraform-internal resource id | No |
| `self_link` | Network self_link (full GCP API URL form) | No |
| `name` | Network name | No |
| `subnetwork_self_links` | Map of subnetwork name → self_link | No |
| `subnetwork_ids` | Map of subnetwork name → id | No |

---

## 🧠 Architecture Notes

- **No `labels` variable.** Verified against the live `hashicorp/google ~> 7.0` schema for both
 `google_compute_network` and `google_compute_subnetwork` — neither resource exposes a `labels`
 argument. This is a genuine provider-schema gap (VPC networks/subnetworks are among the few GCP
 resources without a label surface), not an oversight; this module suite's Rule 6 explicitly allows
 omitting the universal-tail `labels` variable when documented. See SCOPE.md's Design decisions.
- **`timeouts` scoped to the network only.** Both resources support `create`/`update`/`delete`
 (20 minutes default each), but this module exposes a single `timeouts` variable applied to
 `google_compute_network.this`; subnetworks use the provider's own defaults. A per-subnetwork
 override was judged unnecessary complexity for v1.0.0.
- **Implicit dependency ordering.** `google_compute_subnetwork.subnetworks` references
 `google_compute_network.this.id` directly — there is no explicit `depends_on` between the two
 resources; Terraform's graph ordering follows the reference.
- **`for_each` key stability.** Subnetwork map keys become the GCP resource `name`. Renaming a key
 is a destroy/recreate (Terraform sees a removed + an added resource), not an in-place rename —
 keep keys stable once other modules reference the corresponding `subnetwork_ids` /
 `subnetwork_self_links` map entry.
- **Secondary range name stability.** `secondary_ranges` map keys become `secondary_ip_range.range_name`
 values. A running GKE cluster references these by name; renaming or removing a key after a
 cluster depends on it is a breaking change to that cluster's networking, not just this module's
 state.
- **IAM propagation delay.** Not applicable to this module directly (it grants no IAM), but a
 composition that grants `roles/compute.networkAdmin` immediately before this module's apply may
 see a transient permission-denied error for up to ~60 seconds after the grant.

---

## 🧱 Design Principles

| Concern | Secure default | Opt-out (explicit) |
|---|---|---|
| Subnet creation mode | `auto_create_subnetworks = false`, hardcoded — never a variable | N/A — always explicit, `for_each`-managed subnetworks |
| Private Google Access | `private_ip_google_access = true` per subnetwork | Caller sets `false` per subnetwork entry |
| VPC Flow Logs | `flow_logs_enabled = true` per subnetwork (audit-logging secure default) | Caller sets `false` per subnetwork entry |
| Routing mode | `routing_mode = "REGIONAL"` (narrower route-advertisement blast radius) | Caller sets `"GLOBAL"` explicitly |
| Labels | Not supported by the provider schema for either resource — no variable exists | N/A |

---

## 🚀 Runbook

```powershell
cd C:\GitHubCode\newgooglecloudmodules\terraform-google-vpc-network
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin `?ref=v1.0.0` when consuming this module — never a branch. This library is plan-only; a human
applies from CI with valid Workload Identity Federation or ADC credentials.

---

## 🧪 Testing

- `terraform init -backend=false`, `terraform validate`, and `terraform fmt -check` are the
 **entire** offline proof gate for this module — all three pass cleanly as of this authoring
 session.
- `validate`/`fmt` confirm internal type/reference consistency and canonical formatting only.
 Neither can catch GCP API-level rejections (quota, org policy, IAM propagation, an invalid
 region string) — those surface only at `apply` time, against a real project, from a human-run
 CI pipeline with valid credentials.
- The `examples/` directory exists so a consuming GitHub Actions workflow can run a real
 `terraform plan` against a real project as part of that pipeline's own review gate; this
 library only guarantees the example is syntactically and structurally sound in isolation.

---

## 💬 Example Output

```
$ terraform output

id = "projects/casey-prod-networking/global/networks/casey-prod-networking"
name = "casey-prod-networking"
self_link = "https://www.googleapis.com/compute/v1/projects/casey-prod-networking/global/networks/casey-prod-networking"
subnetwork_ids = {
 "app-subnet-use1" = "projects/casey-prod-networking/regions/us-east1/subnetworks/app-subnet-use1"
}
subnetwork_self_links = {
 "app-subnet-use1" = "https://www.googleapis.com/compute/v1/projects/casey-prod-networking/regions/us-east1/subnetworks/app-subnet-use1"
}
```

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `Error: Invalid value for "routing_mode"` at plan time | Value other than `REGIONAL`/`GLOBAL` supplied | Use exactly `"REGIONAL"` or `"GLOBAL"` (case-sensitive) |
| `Error: mtu: must be between 1300 and 8896 bytes` | `mtu` outside the GCP-accepted range | Set `mtu` within `1300`-`8896`; omit the variable to accept the `1460` default |
| `terraform plan` shows a destroy + create for a subnetwork you didn't intend to replace | `ip_cidr_range` or `region` changed on an existing map entry, or the map key was renamed | Treat both as force-new; add a new map entry alongside the old one and migrate workloads instead of editing in place |
| A GKE cluster fails to reference a secondary range after a config change | A `secondary_ranges` map key was renamed or removed while a cluster still referenced the old `range_name` | Restore the original key, or coordinate the rename with the GKE cluster's own alias-range configuration in the same change |
| Downstream module apply fails with a transient permission-denied error right after this module's apply | IAM propagation lag (grantee's `roles/compute.networkAdmin` or similar granted moments earlier) | Retry after ~60 seconds, or add an explicit wait in the composing pipeline |
| `terraform plan` shows no error but the real `apply` fails with a quota or org-policy rejection | This library is plan-only — quota/org-policy constraints are invisible to `validate`/`plan` | Confirm project-level VPC network quota and any org policy before `apply`; this is expected, not a module bug |

---

## 🔗 Related Docs

- [`google_compute_network` provider reference](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_network)
- [`google_compute_subnetwork` provider reference](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_subnetwork)
- Sibling modules: `terraform-google-cloud-router`, `terraform-google-vpc-peering`, `terraform-google-firewall-policy`,
 `terraform-google-gke-cluster`, `terraform-google-compute-instance`, `terraform-google-instance-template`,
 `terraform-google-managed-instance-group`
- This module's [`SCOPE.md`](./SCOPE.md)

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
