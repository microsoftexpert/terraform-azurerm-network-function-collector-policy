# ☁️ Azure **Network Function Collector Policy** Terraform Module

> The resource that makes a traffic collector actually collect — and the one whose destroy takes minutes after the resource is already gone. Targets `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D%201.12.0-7B42BC?style=flat-square&logo=terraform)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?style=flat-square&logo=microsoftazure)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB?style=flat-square)](#)
[![Type](https://img.shields.io/badge/type-standalone-8957E5?style=flat-square)](#)
[![Resources](https://img.shields.io/badge/resources-1-2E7D32?style=flat-square)](#)
[![Caveat](https://img.shields.io/badge/caveat-slow%20delete%20by%20design-004578?style=flat-square)](#)

---

## 🧩 Overview

- 🎯 Names the ExpressRoute circuits to ingest flow logs **from** and the destination type to emit them **to** — the resource that turns a billed, idle collector into a working one.
- 🧊 **Everything except `tags` is force-new**, including both nested blocks and every field inside them. Adding one circuit replaces the policy, with a collection gap in between.
- 🐌 **The delete polls for twenty consecutive absent reads, ten seconds apart**, working around a documented Azure consistency defect. A destroy that looks hung is almost certainly fine.
- 🔍 **The provider does not check the ingestion source's resource type** — only that it is a well-formed Resource ID. A wrong-but-valid ID applies cleanly and collects nothing.
- 📐 Both nested blocks permit exactly one entry, a limit absent from the published schema — so they are flat inputs here, not repeatable blocks.
- 📤 Emitting to Azure Monitor **is not the same as storing the logs**; a separate diagnostic setting decides destination, retention and access.

> 💡 **Why it matters:** the module's central judgement is what to do about ingestion sources. Refusing anything but an ExpressRoute circuit would reject a type Microsoft may add later — and because a failed validation blocks `terraform destroy`, it would strand anyone already using one. So this module refuses only what is certainly malformed and **reports** how many sources actually look like circuits.

---

## ❤️ Support this project

If this module saves you time:

- ⭐ **Star the repository** — it helps others find it.
- 💼 **Connect on LinkedIn** — [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee** — [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart TB
  ATC["Azure Traffic Collector<br/>the parent - billed while it exists"]
  THIS["THIS MODULE<br/>collector policy<br/>MAKES THE COLLECTOR COLLECT"]
  ERC["ExpressRoute circuits<br/>ingestion sources<br/>TYPE NOT CHECKED by the provider"]
  EMIT["emission type<br/>AzureMonitor - the only value"]
  DIAG["azurerm_monitor_diagnostic_setting<br/>chooses the real destination"]
  LAW["Log Analytics workspace<br/>retention and access live here"]

  ATC -->|"traffic_collector_id"| THIS
  ERC -->|"ingestion_source_resource_ids"| THIS
  THIS --> EMIT
  EMIT -.->|"a TYPE, not a destination"| DIAG
  DIAG -->|"forwards to"| LAW

  classDef me fill:#0078D4,stroke:#004578,color:#ffffff
  classDef keystone fill:#004578,stroke:#002B44,color:#ffffff
  classDef other fill:#F0F3F7,stroke:#B8C4D0,color:#1B1B1B
  class THIS me
  class ATC keystone
  class ERC,EMIT,DIAG,LAW other
```

The dotted edge is the gap most likely to be missed: choosing an emission **type** stores nothing. Where the
data lands, how long it is kept, and who can read it are decided by a resource this module does not create.

---

## 🧬 What this module builds

```mermaid
flowchart TB
  IN1["var.name"]
  IN2["var.traffic_collector_id<br/>Microsoft.NetworkFunction"]
  IN3["var.location<br/>INDEPENDENT of the collector's"]
  IN4["var.ingestion_source_resource_ids<br/>a SET, min one, type UNCHECKED"]
  IN5["var.emission_destination_types<br/>one value, one entry"]
  R["azurerm_network_function_collector_policy.this"]
  O1["id"]
  O2["expressroute_circuit_count<br/>all_sources_are_expressroute_circuits<br/>non_circuit_source_ids"]
  O3["the_delete_waits_for_twenty<br/>_consecutive_absent_reads"]
  O4["adding_a_circuit_stops<br/>_collection_while_it_replaces"]
  O5["emitting_to_azure_monitor_is_not<br/>_the_same_as_storing_the_logs"]

  IN1 --> R
  IN2 --> R
  IN3 --> R
  IN4 --> R
  IN5 --> R
  R --> O1
  R --> O2
  R --> O3
  R --> O4
  R --> O5

  classDef me fill:#0078D4,stroke:#004578,color:#ffffff
  classDef io fill:#F0F3F7,stroke:#B8C4D0,color:#1B1B1B
  class R me
  class IN1,IN2,IN3,IN4,IN5,O1,O2,O3,O4,O5 io
```

**Resource inventory**

| Resource | Count | Note |
|---|---|---|
| `azurerm_network_function_collector_policy` | 1 (`this`) | Two nested blocks, each capped at one entry. Only `tags` updates in place. |

---

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None in this module** — the caller configures the provider, its authentication, and its mandatory `features {}` block. |

**Schema notes that bite**

- 🔴 **The delete waits for twenty consecutive absent reads, at least ten seconds apart** — over three minutes
  of confirmation *after* the policy has gone. It works around a documented Azure API consistency defect.
- 🔴 **Both nested blocks permit exactly one entry, and the published schema does not say so.** Modelling them
  as repeatable would accept a second and fail only at apply.
- 🔴 **Ingestion sources are validated only as well-formed Resource IDs, not by type.** A valid ID of the wrong
  type applies cleanly and collects nothing, with no error.
- 🔴 **Every field except `tags` is force-new**, including both blocks and their contents.
- 🔴 **`location` is force-new via a shared provider helper** — invisible in this resource's own schema — and
  it is **independent of the collector's**. Nothing in either resource checks that they agree.
- ⚠️ **`emission_destination_types` has one legal value (`AzureMonitor`), capped at one item**, compared
  case-sensitively.
- ⚠️ **Ingestion sources are a Set, not a List.** Duplicates collapse silently rather than being rejected.
- ⚠️ **The minimum of one ingestion source is absent from the published schema.**
- ⚠️ **The provider namespace is `Microsoft.NetworkFunction`**, not `Microsoft.Network`.
- ⚠️ **The name pattern genuinely caps at 80**, unlike the network security perimeter resources in this
  library. Verified offline in both places against the same string.

---

## 🔑 Required Azure RBAC Roles / Permissions

| Permission | Scope | Why |
|---|---|---|
| `Microsoft.NetworkFunction/azureTrafficCollectors/collectorPolicies/write` | the traffic collector | Create and update. |
| `Microsoft.NetworkFunction/azureTrafficCollectors/collectorPolicies/read` | the traffic collector | Refresh and plan. |
| `Microsoft.NetworkFunction/azureTrafficCollectors/collectorPolicies/delete` | the traffic collector | Destroy — which stops collection. |
| `Network Contributor` | the traffic collector | The built-in role containing the above. |
| Read on each ExpressRoute circuit | each circuit | Azure resolves the ingestion sources; circuits may be in other subscriptions. |

> 🔒 **This is the permission that decides what network telemetry is captured.** Whoever can write a collector
> policy chooses whose flow logs are collected — records of which addresses and ports communicated across the
> named circuits. Those circuits may belong to other teams and other subscriptions, and creating the policy
> does not require permission to change them. `ingestion_source_subscription_ids` surfaces that spread.

---

## Azure Prerequisites

- The `Microsoft.NetworkFunction` resource provider registered — **separate** from `Microsoft.Network`.
- An existing Azure Traffic Collector.
- **At least one ExpressRoute Direct circuit** to ingest from. The provider requires one source and does not
  check its resource type.
- **A diagnostic setting to actually retain the logs.** Selecting `AzureMonitor` stores nothing by itself.
- The collector is billed whether or not this policy exists; this policy is what makes that cost useful.

---

## 📁 Module Structure

```
terraform-azurerm-network-function-collector-policy/
├── providers.tf    # required_version + the pinned azurerm; no provider block
├── variables.tf    # seven inputs, seven validations
├── main.tf         # locals classifying the ingestion sources, and the resource
├── outputs.tf      # 38 outputs, led by what is collected and how the delete behaves
├── README.md       # this file
├── SCOPE.md        # the cross-module contract
├── LICENSE         # MIT
└── .gitignore
```

---

## ⚙️ Quick Start

```hcl
provider "azurerm" {
  features {}
}

module "collector_policy" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-network-function-collector-policy.git?ref=v1.0.0"

  name                 = "pol-expressroute"
  traffic_collector_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network-eastus/providers/Microsoft.NetworkFunction/azureTrafficCollectors/atc-corp"
  location             = "eastus"

  ingestion_source_resource_ids = [
    "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network-eastus/providers/Microsoft.Network/expressRouteCircuits/er-primary",
  ]
}
```

`emission_destination_types` defaults to `["AzureMonitor"]`, the only value the provider accepts.

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source |
|---|---|---|
| `traffic_collector_id` | `string` | `terraform-azurerm-network-function-azure-traffic-collector` (`id`) |
| `ingestion_source_resource_ids` | `set(string)` | ExpressRoute circuit Resource IDs |
| `location` | `string` | caller — **not** derived from the collector |
| `emission_destination_types` | `list(string)` | caller; defaults to the only legal value |
| `name`, `tags`, `timeouts` | — | caller |

**Emits**

| Output | Description |
|---|---|
| `id` | The policy's Resource ID. |
| `normalized_location` | For comparison against the collector's region. |
| `ingestion_source_count` | How many sources are collected from. |
| `all_sources_are_expressroute_circuits` | Whether every one looks like a circuit. |
| `non_circuit_source_ids` | Which ones do not. |
| `the_delete_waits_for_twenty_consecutive_absent_reads` | The key operational fact. |

---

## 📚 Example Library

<details><summary><strong>1 · The minimum call</strong></summary>

```hcl
module "policy" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-network-function-collector-policy.git?ref=v1.0.0"

  name                 = "pol-expressroute"
  traffic_collector_id = var.traffic_collector_id
  location             = "eastus"

  ingestion_source_resource_ids = [var.primary_circuit_id]
}
```

> ℹ️ The emission type defaults to `AzureMonitor` — the only value the provider accepts — so it need not be
> written.

</details>

<details><summary><strong>2 · Several circuits in one policy</strong></summary>

```hcl
module "policy" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-network-function-collector-policy.git?ref=v1.0.0"

  name                 = "pol-expressroute"
  traffic_collector_id = var.traffic_collector_id
  location             = "eastus"

  ingestion_source_resource_ids = [
    var.primary_circuit_id,
    var.secondary_circuit_id,
  ]
}
```

> ⚠️ Adding a third later **replaces** the policy — the field is force-new — and collection stops between the
> destroy and the create.

</details>

<details><summary><strong>3 · Asserting the sources really are circuits</strong></summary>

```hcl
check "sources_are_expressroute_circuits" {
  assert {
    condition     = module.policy.all_sources_are_expressroute_circuits
    error_message = "One or more ingestion sources is not an ExpressRoute circuit. The provider validates these only as well-formed Resource IDs, so a wrong type applies cleanly and collects nothing."
  }
}

output "which_ones_are_wrong" {
  value = module.policy.non_circuit_source_ids
}
```

> 🔒 The module reports rather than refuses, because restricting the type would reject anything Microsoft adds
> later — and a failed validation blocks `terraform destroy` as well as apply.

</details>

<details><summary><strong>4 · A wrong-but-valid source ID is accepted</strong></summary>

```hcl
module "wrong_type" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-network-function-collector-policy.git?ref=v1.0.0"

  name                 = "pol-mistake"
  traffic_collector_id = var.traffic_collector_id
  location             = "eastus"

  # A virtual network, not a circuit. Well-formed, so nothing objects.
  ingestion_source_resource_ids = [var.virtual_network_id]
}

output "the_quiet_failure" {
  value = module.wrong_type.the_provider_does_not_validate_the_source_resource_type
}
```

> ⚠️ It plans, applies, and appears in state. There is no error — only a policy that collects nothing while
> its collector continues to be billed.

</details>

<details><summary><strong>5 · Circuits in other subscriptions</strong></summary>

```hcl
output "collection_spread" {
  description = "Which subscriptions this policy reads telemetry from."
  value = {
    subscriptions = module.policy.ingestion_source_subscription_ids
    policy_lives_in = module.policy.subscription_id
  }
}
```

> 🔒 A policy may name circuits outside its own subscription, and creating it does not require permission to
> change them. Worth surfacing in a review: the permissions to write the policy and the ownership of the
> circuits it captures are not the same thing.

</details>

<details><summary><strong>6 · Duplicates collapse silently</strong></summary>

```hcl
module "policy" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-network-function-collector-policy.git?ref=v1.0.0"

  name                 = "pol-expressroute"
  traffic_collector_id = var.traffic_collector_id
  location             = "eastus"

  # A SET, mirroring the provider -- the repeat is dropped, not rejected.
  ingestion_source_resource_ids = [
    var.primary_circuit_id,
    var.primary_circuit_id,
  ]
}

output "count_after_dedup" {
  value = module.policy.ingestion_source_count # 1
}
```

> ℹ️ Order is not significant either. If a duplicate was meant to be a second, distinct circuit, the count is
> where that shows up.

</details>

<details><summary><strong>7 · Checking the region against the collector's</strong></summary>

```hcl
check "regions_match" {
  assert {
    condition     = module.collector.normalized_location == module.policy.normalized_location
    error_message = "The collector policy and its traffic collector are in different regions. Neither resource checks this."
  }
}

output "why_this_check_is_here" {
  value = module.policy.the_module_cannot_check_the_region_against_the_collectors
}
```

> ⚠️ The policy carries its own region and this module receives only the collector's Resource ID, which carries
> no region. Both modules emit a normalised region precisely so this comparison can be made by the caller.

</details>

<details><summary><strong>8 · The emission type is not a destination</strong></summary>

```hcl
output "logs_are_not_stored_by_this" {
  value = {
    type_selected     = module.policy.emission_destination_types
    not_a_destination = module.policy.emitting_to_azure_monitor_is_not_the_same_as_storing_the_logs
    retention_unknown = module.policy.the_module_cannot_see_where_the_logs_are_retained
  }
}
```

> 🔒 The provider's own documentation points at a separate diagnostic-settings resource for forwarding to a Log
> Analytics workspace. Destination, retention period and access controls all live there.

</details>

<details><summary><strong>9 · Why the inputs are flat rather than blocks</strong></summary>

```hcl
output "one_entry_only" {
  value = {
    blocks_capped   = module.policy.only_one_of_each_nested_block_is_permitted
    minimum_hidden  = module.policy.the_minimum_of_one_ingestion_source_is_invisible_in_the_published_schema
  }
}
```

> ℹ️ Both limits exist only in the provider's source. A module modelling repeatable blocks would accept a
> second entry, plan cleanly, and fail at apply.

</details>

<details><summary><strong>10 · A destroy that looks hung and is not</strong></summary>

```hcl
module "policy" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-network-function-collector-policy.git?ref=v1.0.0"

  name                 = "pol-expressroute"
  traffic_collector_id = var.traffic_collector_id
  location             = "eastus"

  ingestion_source_resource_ids = [var.primary_circuit_id]

  timeouts = {
    create = "30m"
    read   = "5m"
    update = "30m"
    delete = "90m" # the delete polls long after the resource is gone
  }
}

output "why_the_delete_is_slow" {
  value = module.policy.the_delete_waits_for_twenty_consecutive_absent_reads
}
```

> ⚠️ Twenty consecutive absent reads, at least ten seconds apart — over three minutes of confirmation after
> deletion. Raise the timeout rather than interrupting the operation.

</details>

<details><summary><strong>11 · Replacing a policy without a collection gap</strong></summary>

```hcl
# Create the replacement alongside the original, then remove the old one in a
# second apply. Editing ingestion_source_resource_ids in place would destroy
# and recreate, leaving the collector with no policy in between.
module "policy_v2" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-network-function-collector-policy.git?ref=v1.0.0"

  name                 = "pol-expressroute-v2"
  traffic_collector_id = var.traffic_collector_id
  location             = "eastus"

  ingestion_source_resource_ids = [var.primary_circuit_id, var.secondary_circuit_id]
}

output "why_two_policies_temporarily" {
  value = module.policy_v2.adding_a_circuit_stops_collection_while_it_replaces
}
```

> 💡 The provider takes no lock on the collector, so two policies coexist safely.

</details>

<details><summary><strong>12 · Everything but tags replaces</strong></summary>

```hcl
output "change_surface" {
  value = {
    force_new = module.policy.force_new_fields                      # all but tags
    updatable = module.policy.fields_that_can_change_after_creation # ["tags"]
  }
}
```

> ⚠️ The update function exists but can change nothing except `tags`, which makes this resource effectively
> immutable in everything that matters.

</details>

<details><summary><strong>13 · Importing an existing policy</strong></summary>

```hcl
import {
  to = module.policy.azurerm_network_function_collector_policy.this
  id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network-eastus/providers/Microsoft.NetworkFunction/azureTrafficCollectors/atc-corp/collectorPolicies/pol-expressroute"
}
```

> ⚠️ Note `Microsoft.NetworkFunction` in the path — passing an ID under `Microsoft.Network` is the likeliest
> mistake and is refused offline.

</details>

<details><summary><strong>14 · 🏗️ End-to-end composition</strong></summary>

```hcl
provider "azurerm" {
  features {}
}

locals {
  location = "eastus"
}

# 1. The collector -- billed from the moment it exists.
module "collector" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-network-function-azure-traffic-collector.git?ref=v1.0.0"

  name                = "atc-corp"
  resource_group_name = var.resource_group_name
  location            = local.location

  tags = { cost-centre = "network-platform" }
}

# 2. THIS MODULE -- what makes that cost useful.
module "policy" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-network-function-collector-policy.git?ref=v1.0.0"

  name                 = "pol-expressroute"
  traffic_collector_id = module.collector.id
  location             = local.location # the SAME local, deliberately

  ingestion_source_resource_ids = [
    "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network-eastus/providers/Microsoft.Network/expressRouteCircuits/er-primary",
  ]

  tags = { cost-centre = "network-platform" }

  timeouts = {
    delete = "90m" # the slow half of any teardown
  }
}

# 3. Neither resource compares its region with the other's.
check "regions_match" {
  assert {
    condition     = module.collector.normalized_location == module.policy.normalized_location
    error_message = "The traffic collector and its policy are in different regions."
  }
}

check "sources_are_circuits" {
  assert {
    condition     = module.policy.all_sources_are_expressroute_circuits
    error_message = "An ingestion source is not an ExpressRoute circuit; the provider would accept it and collect nothing."
  }
}

output "collection_status" {
  description = "What is captured, and what still has to be configured elsewhere."
  value = {
    collector         = module.collector.id
    still_idle        = module.collector.collects_nothing_yet
    sources           = module.policy.ingestion_source_count
    circuits          = module.policy.expressroute_circuit_count
    spread            = module.policy.ingestion_source_subscription_ids
    logs_are_retained = false # An emission TYPE is not a destination.
  }
}
```

> ⚠️ The literal `false` is deliberate and is not a module output. Nothing in this composition retains a single
> log line — a diagnostic setting must forward what the policy emits, and it decides the destination,
> retention period and access controls.

</details>

---

## 📥 Inputs

| Input | Type | Required | Note |
|---|---|---|---|
| `name` | `string` | ✅ | Force-new. 1–80 chars, genuinely capped. |
| `traffic_collector_id` | `string` | ✅ | Force-new. **`Microsoft.NetworkFunction`**. |
| `location` | `string` | ✅ | **Force-new**, and independent of the collector's. |
| `ingestion_source_resource_ids` | `set(string)` | ✅ | Force-new. At least one; type unchecked by the provider. |
| `emission_destination_types` | `list(string)` | — | Defaults to `["AzureMonitor"]`, the only legal value. |
| `tags` | `map(string)` | — | The only in-place field. |
| `timeouts` | `object` | — | Four keys. **Raise `delete`.** |

<details><summary><strong>Full schemas</strong></summary>

```hcl
variable "name" {
  type = string
  # ^[a-zA-Z0-9]([-._a-zA-Z0-9]{0,78}[a-zA-Z0-9_])?$ -- genuinely capped at 80.
}

variable "traffic_collector_id" {
  type = string
  # /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.NetworkFunction
  #   /azureTrafficCollectors/<collector>
  # NOTE the namespace: Microsoft.NetworkFunction, NOT Microsoft.Network.
}

variable "location" {
  type = string
  # Non-empty only. Independent of the collector's region -- nothing in either
  # resource checks that they agree. Compare normalized_location in the caller.
}

variable "ingestion_source_resource_ids" {
  type = set(string)
  # A SET: order is not significant, duplicates collapse silently.
  # At least one entry (a provider minimum absent from the published schema).
  # Checked only as a well-formed Azure Resource ID -- exactly what the
  # provider checks. The resource TYPE is REPORTED, never refused.
}

variable "emission_destination_types" {
  type    = list(string)
  default = ["AzureMonitor"]
  # Exactly one entry; "AzureMonitor" is the only value at this version and is
  # compared case-sensitively.
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
  # Provider defaults: create 30m, update 30m, read 5m, delete 30m.
  # The DELETE is the one to raise -- see the delete-poll note.
}
```

</details>

---

## 🧾 Outputs

| Output | Description | Note |
|---|---|---|
| `id` | The policy's Resource ID. | first |
| `name` | The policy name. | |
| `traffic_collector_id` / `traffic_collector_name` | The parent collector. | |
| `resource_group_name` / `subscription_id` | Parsed from the collector's ID. | |
| `location` / `normalized_location` | The policy's own region, and it normalised. | |
| `the_module_cannot_check_the_region_against_the_collectors` | The check neither module can make alone. | constant |
| `ingestion_source_resource_ids` / `ingestion_source_count` | What is collected, and how many. | derived |
| `expressroute_circuit_count` | How many look like circuits. | derived |
| `all_sources_are_expressroute_circuits` | Whether all do. | derived |
| `non_circuit_source_ids` | **Which** do not. | derived |
| `ingestion_source_subscription_ids` | The subscriptions involved. | derived |
| `the_provider_does_not_validate_the_source_resource_type` | The quiet failure. | constant |
| `this_module_reports_the_source_types_rather_than_refusing_them` | The design decision. | constant |
| `emission_destination_types` | The emission type. | |
| `emitting_to_azure_monitor_is_not_the_same_as_storing_the_logs` | The gap most likely missed. | constant |
| `the_module_cannot_see_where_the_logs_are_retained` | A data-protection question. | constant |
| `only_one_of_each_nested_block_is_permitted` | Why the inputs are flat. | constant |
| `the_minimum_of_one_ingestion_source_is_invisible_in_the_published_schema` | Source-only constraint. | constant |
| `this_policy_is_what_makes_the_collector_collect` | The inverted parent/child relationship. | constant |
| `the_data_collected_is_network_telemetry` | The data-protection read. | constant |
| `this_resource_has_no_security_relevant_argument` | Why there is no hardening table. | constant |
| `force_new_fields` | Everything but `tags`. | list |
| `fields_that_can_change_after_creation` | `tags` only. | list |
| `fields_azure_returns_on_read` | What a refresh repopulates. | list |
| `adding_a_circuit_stops_collection_while_it_replaces` | The cost of a force-new list. | constant |
| `the_delete_waits_for_twenty_consecutive_absent_reads` | **The key operational fact.** | constant |
| `this_delete_is_far_slower_than_the_collectors` | Which timeout to raise. | constant |
| `destroying_the_collector_destroys_this_policy_too` | Ownership. | constant |
| `the_import_guard_can_be_switched_off_by_the_caller` | A provider `features {}` flag. | constant |
| `lifecycle_prevent_destroy_is_not_available_to_a_module_caller` | Use a management lock. | constant |
| `this_is_a_real_azure_resource_not_a_composite` | Real ID, real delete. | constant |
| `the_provider_takes_no_lock_on_the_traffic_collector` | Concurrent policies are safe. | constant |
| `has_tags` | The only correctable field. | derived |
| `no_secret_is_accepted_or_emitted_by_this_module` | Nothing sensitive here. | constant |

No output is sensitive.

---

## 🧠 Architecture Notes

**The module's central judgement is what to do about ingestion sources.** The provider checks them only as
well-formed Azure Resource IDs — not as ExpressRoute circuits — so a syntactically valid ID of the wrong type
plans, applies, sits in state, and then collects nothing. There is no error at any stage. Restricting the type
would catch that, and would also reject any resource type Microsoft supports later; because a failed
`validation {}` blocks `terraform destroy` as well as apply, it would strand anyone who had already used one.
So the module refuses only what is certainly malformed — a bare name, a partial path, an empty set — and
reports `expressroute_circuit_count`, `all_sources_are_expressroute_circuits` and the offending IDs
themselves, so a `check` block can enforce the intent where the module cannot.

**Almost nothing here can be corrected without replacement.** Every field except `tags` is force-new,
including both nested blocks and every field inside them. Extending a policy to a second circuit destroys it
and creates a new one, and between the two the collector has no policy attached — so it gathers nothing while
continuing to be billed. Where that gap is unacceptable, create the replacement alongside the original and
remove the old one afterwards; the provider takes no lock on the collector, so the two coexist safely.

**The delete is the slowest thing in this pair by a wide margin, and by design.** The provider treats the
policy's deletion as eventually consistent — a documented Azure API defect — and after issuing the delete it
polls until the resource reads as absent on twenty consecutive checks, at least ten seconds apart. That is
over three minutes of confirmation after the resource has already gone. A destroy that appears to hang is
almost always healthy, and the fix is a larger `timeouts.delete` rather than an interrupt. In a teardown of a
collector and its policies, this is the slow half.

**Both nested blocks are flattened deliberately.** `ipfx_emission` and `ipfx_ingestion` each permit exactly one
entry, a limit that exists only in the provider's source and appears nowhere in its published schema. A module
modelling them as repeatable blocks would accept a second entry, plan cleanly, and fail at apply. Flattening
them to a list and a set moves that failure to parse time. `emission_destination_types` is stranger still: a
list capped at one item whose only legal value is `AzureMonitor` — a list-shaped field that can currently
express exactly one thing — so this module defaults it while still validating the set, so a future addition
fails loudly here rather than being silently accepted.

**Choosing an emission type is not choosing a destination.** The provider's own documentation is explicit that
forwarding to a Log Analytics workspace requires a separate diagnostic-settings resource. This policy selects
the type; where flow logs land, how long they are kept and who can read them are decided elsewhere entirely.
That matters more than it sounds, because the data is network telemetry — which addresses and ports
communicated across the named circuits — and its retention is a data-protection question this module cannot
answer.

---

## 🧱 Design Principles

| Concern | This module's position | Opt-out |
|---|---|---|
| Secure by default | **Nothing to apply.** No argument here gates exposure; the absence is emitted as a finding. | — |
| Rejecting legal input | Source resource types are reported, never refused — the provider does not check them either. | — |
| Invisible constraints | The one-entry block caps and the one-item source minimum are mirrored from the provider's source. | — |
| Unverifiable facts | The collector's region, and where logs are retained, are stated as uncheckable here. | — |
| Operational surprises | The twenty-read delete poll is an output, not a footnote. | — |
| Secrets | None accepted, none emitted. | — |
| Destroy protection | `lifecycle` is unavailable to a module caller; a `CanNotDelete` lock prevents deletion, not replacement. | — |
| Region enums | Not enforced — the provider validates and normalises regions itself. | — |

---

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin the source at `?ref=v1.0.0`, never a branch. This module is plan-only; a human applies from CI.

---

## 🧪 Testing

`terraform validate` and `terraform fmt -check` cover the module's structure and all seven `validation {}`
blocks: the name pattern, the `Microsoft.NetworkFunction` collector ID, the non-empty region, the one-item
source minimum, the well-formed-Resource-ID rule, the exactly-one emission entry, and the case-sensitive
emission value. All fire offline with no credentials.

`terraform console` against a root module is the harness that actually exercises them, because `validate` on a
*calling* configuration does not fire them. Terraform also skips a validation whose referenced variable has
already failed, so a short error list is not evidence a check is missing.

Two things are worth testing in the **accepting** direction rather than the rejecting one. A well-formed
Resource ID of the wrong type must be accepted and counted as a non-circuit — if it is refused, the module has
quietly become stricter than the provider. And the name pattern should be exercised against the same over-long
string used for the network security perimeter modules in this library: accepted there, refused here. A
contrast asserted in prose and never executed is exactly the claim that becomes false without anyone noticing.

What only a real apply can reach: whether the collector exists, whether the named circuits exist or are
ExpressRoute at all, whether `Microsoft.NetworkFunction` is registered, and the delete's true duration.

---

## 💬 Example Output

```
id                            = "/subscriptions/00000000-.../azureTrafficCollectors/atc-corp/collectorPolicies/pol-expressroute"
name                          = "pol-expressroute"
traffic_collector_name        = "atc-corp"
resource_group_name           = "rg-network-eastus"
location                      = "eastus"
normalized_location           = "eastus"
ingestion_source_count        = 2
expressroute_circuit_count    = 2
all_sources_are_expressroute_circuits = true
non_circuit_source_ids        = []
ingestion_source_subscription_ids = ["00000000-0000-0000-0000-000000000000"]
emission_destination_types    = ["AzureMonitor"]
fields_that_can_change_after_creation = ["tags"]
the_delete_waits_for_twenty_consecutive_absent_reads = true
```

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `terraform destroy` appears to hang for minutes | The delete polls for twenty consecutive absent reads, ten seconds apart, working around a documented Azure consistency defect. | Wait, and raise `timeouts.delete`. Interrupting it leaves state inconsistent for no benefit. |
| The policy applied but no flow logs are collected | Most likely an ingestion source that is not an ExpressRoute circuit — the provider does not check the type. | Check `all_sources_are_expressroute_circuits` and `non_circuit_source_ids`. |
| Flow logs are emitted but nothing is stored anywhere | An emission type is not a destination. | Create a diagnostic setting to forward to a Log Analytics workspace or storage account. |
| Adding a circuit shows a destroy and create | The ingestion source set is force-new. | Expected. To avoid a collection gap, create a second policy first and remove the old one afterwards. |
| The collector ID is rejected | The namespace must be `Microsoft.NetworkFunction`, not `Microsoft.Network`. | Use the collector module's `id` output, which is always correct. |
| `emission_destination_types = ["azuremonitor"]` fails | The value is compared case-sensitively. | Use `AzureMonitor`, or omit the argument to take the default. |
| An empty ingestion set fails validation | The provider requires at least one source, a minimum absent from the published schema. | Supply at least one Resource ID. |
| Two identical circuit IDs produce a count of one | The input is a Set — duplicates collapse silently. | Expected. If a second, distinct circuit was intended, the count is where it shows. |
| The policy and collector are in different regions and nothing complained | Neither resource checks it, and neither module can alone. | Compare `normalized_location` from both modules in a `check` block. |
| A custom RBAC role does not permit creating this | The role was written against `Microsoft.Network`. | Grant `Microsoft.NetworkFunction/azureTrafficCollectors/collectorPolicies/*`. |

---

## 🔗 Related Docs

- [`azurerm_network_function_collector_policy`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/network_function_collector_policy)
- [`azurerm_monitor_diagnostic_setting`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/monitor_diagnostic_setting)
- [Configure Azure Traffic Collector for ExpressRoute Direct](https://learn.microsoft.com/azure/expressroute/how-to-configure-traffic-collector)
- Sibling modules: `terraform-azurerm-network-function-azure-traffic-collector`,
  `terraform-azurerm-monitor-diagnostic-setting`, `terraform-azurerm-log-analytics-workspace`
- This module's [`SCOPE.md`](./SCOPE.md)

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
