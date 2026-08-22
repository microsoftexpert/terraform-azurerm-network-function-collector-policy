# SCOPE — `terraform-azurerm-network-function-collector-policy`

## Design intent

A collector policy is the resource that makes an Azure Traffic Collector actually collect. It names the
ExpressRoute circuits to ingest flow logs **from** and the type of destination to emit them **to**. Its
parent is billed while it exists and gathers nothing without one, so this child is what turns a standing cost
into a working one — the reverse of the usual relationship between a parent and its children.

Almost everything about it is immutable. Every argument except `tags` is force-new, including both nested
blocks and every field inside them, so adding one circuit to an existing policy is a destroy and a create
with a collection gap in between. Both blocks permit exactly one entry — a limit that appears nowhere in the
provider's published schema — so they are modelled here as a plain set and a plain list rather than as
repeatable blocks.

The module's judgement call is what to do about ingestion sources. The provider validates them only as
well-formed Azure Resource IDs, not as ExpressRoute circuits, so a syntactically valid ID of the wrong type
applies cleanly and then collects nothing. Refusing anything but a circuit would reject a resource type
Microsoft may support later — and because a failed validation blocks `terraform destroy`, it would strand
anyone who had already used one. The module therefore refuses only what is certainly malformed and **reports**
how many sources actually look like circuits.

## In scope

| Resource | Cardinality |
|---|---|
| `azurerm_network_function_collector_policy` | single (`this`) |

## Out of scope / consumed by id

| Resource | Why |
|---|---|
| `azurerm_network_function_azure_traffic_collector` | Consumed by `id`. The parent, owned by its own module. |
| `azurerm_express_route_circuit` | Consumed by `id` as an ingestion source. Never read or modified — the module cannot confirm a source is a circuit. |
| `azurerm_monitor_diagnostic_setting` | **Where the logs actually land.** This policy selects an emission *type*; the destination, retention and access controls live on a diagnostic setting. |
| `azurerm_log_analytics_workspace` | The eventual destination, reached via that diagnostic setting. |

## Consumes

| Input | Type | Source module |
|---|---|---|
| `traffic_collector_id` | `string` | `terraform-azurerm-network-function-azure-traffic-collector` (`id`) |
| `ingestion_source_resource_ids` | `set(string)` | ExpressRoute circuit Resource IDs |
| `location` | `string` | caller — **not derived from the collector**, see gotchas |
| `emission_destination_types` | `list(string)` | caller; defaults to the only legal value |
| `name` | `string` | caller |
| `tags` | `map(string)`, optional | caller |
| `timeouts` | `object` (four keys) | caller |

## 🔑 Required Azure RBAC Roles / Permissions

| Permission | Scope | Why |
|---|---|---|
| `Microsoft.NetworkFunction/azureTrafficCollectors/collectorPolicies/write` | the traffic collector | Create and update the policy. |
| `Microsoft.NetworkFunction/azureTrafficCollectors/collectorPolicies/read` | the traffic collector | Refresh and plan. |
| `Microsoft.NetworkFunction/azureTrafficCollectors/collectorPolicies/delete` | the traffic collector | Destroy — which stops collection. |
| `Network Contributor` | the traffic collector | The built-in role containing the above. |
| Read on each named ExpressRoute circuit | each circuit | Azure resolves the ingestion sources; the circuits may be in other subscriptions. |

Note the provider namespace: **`Microsoft.NetworkFunction`**, not `Microsoft.Network`.

**This is the permission that decides what network telemetry is captured.** Whoever can write a collector
policy chooses which circuits' flow logs are collected — records of which addresses and ports communicated
across them. The circuits themselves may belong to other teams and other subscriptions, and creating the
policy does not require permission to change them. That asymmetry belongs in a permissions review rather than
being discovered later.

## Azure Prerequisites

- The `Microsoft.NetworkFunction` resource provider registered. It is separate from `Microsoft.Network`.
- An existing Azure Traffic Collector.
- **At least one ExpressRoute Direct circuit** to ingest from. The provider requires at least one ingestion
  source and does not check its resource type.
- **A diagnostic setting to actually retain the logs.** Selecting `AzureMonitor` as the emission type does not
  store anything by itself; the provider's own documentation points at a separate diagnostic-settings
  resource for forwarding to a Log Analytics workspace.
- The collector is billed whether or not this policy exists. This policy is what makes that cost useful.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | The policy's Resource ID. | imports, references |
| `name` | The policy name. | reporting |
| `traffic_collector_id`, `traffic_collector_name` | The parent collector. | compositions |
| `resource_group_name`, `subscription_id` | Parsed from the collector's ID. | reporting |
| `location`, `normalized_location` | The policy's own region, and it normalised. | comparison against the collector's |
| `the_module_cannot_check_the_region_against_the_collectors` | Constant. The check neither module can make alone. | review |
| `ingestion_source_resource_ids`, `ingestion_source_count` | What is being collected, and how many. | review |
| `expressroute_circuit_count` | How many sources look like circuits. | assertions |
| `all_sources_are_expressroute_circuits` | Whether every one does. | assertions |
| `non_circuit_source_ids` | **Which** ones do not. | review |
| `ingestion_source_subscription_ids` | The subscriptions the sources live in. | review |
| `the_provider_does_not_validate_the_source_resource_type` | Constant. The quiet failure. | review |
| `this_module_reports_the_source_types_rather_than_refusing_them` | Constant. The design decision. | review |
| `emission_destination_types` | The emission type as configured. | review |
| `emitting_to_azure_monitor_is_not_the_same_as_storing_the_logs` | Constant. The gap most likely missed. | review |
| `the_module_cannot_see_where_the_logs_are_retained` | Constant. A data-protection question. | review |
| `only_one_of_each_nested_block_is_permitted` | Constant. Why the inputs are flat. | review |
| `the_minimum_of_one_ingestion_source_is_invisible_in_the_published_schema` | Constant. | review |
| `this_policy_is_what_makes_the_collector_collect` | Constant. | review |
| `the_data_collected_is_network_telemetry` | Constant. | review |
| `this_resource_has_no_security_relevant_argument` | Constant. Why there is no hardening table. | review |
| `force_new_fields`, `fields_that_can_change_after_creation`, `fields_azure_returns_on_read` | The change surface. | review |
| `adding_a_circuit_stops_collection_while_it_replaces` | Constant. The cost of a force-new list. | operations |
| `the_delete_waits_for_twenty_consecutive_absent_reads` | Constant. **The key operational fact.** | operations |
| `this_delete_is_far_slower_than_the_collectors` | Constant. Which timeout to raise. | operations |
| `has_tags` | The only correctable field. | review |

No secret is accepted or emitted.

## Provider gotchas

Verified in the provider source at the pinned version, not inferred from the schema.

- 🔴 **The delete waits for twenty consecutive absent reads, at least ten seconds apart.** The provider treats
  this resource's deletion as eventually consistent — a documented Azure API defect — so a destroy continues
  polling for over three minutes *after* the policy has already gone. A destroy that appears to hang is almost
  always proceeding normally. This is by far the slowest operation in the pair.
- 🔴 **Both nested blocks permit exactly one entry, and the published schema does not say so.** A module
  modelling them as repeatable blocks would accept a second and fail only at apply.
- 🔴 **Ingestion sources are validated only as well-formed Azure Resource IDs, not by resource type.** A valid
  ID of the wrong type is accepted at plan, accepted at apply, and then collects nothing, with no error.
- 🔴 **Every field except `tags` is force-new**, including both blocks and their contents. Adding a circuit
  replaces the policy and collection stops in between.
- 🔴 **`location` is force-new via a shared provider helper**, invisible in this resource's own schema — and
  it is **independent of the collector's**. Nothing in either resource checks that the two agree.
- ⚠️ **`emission_destination_types` has exactly one legal value (`AzureMonitor`) and is capped at one item** —
  a list-shaped field that can currently express one thing. The value is compared case-sensitively.
- ⚠️ **The ingestion sources are a Set, not a List.** Order is not significant and a duplicate collapses
  silently rather than being rejected.
- ⚠️ **The minimum of one ingestion source is absent from the published schema.**
- ⚠️ **The provider namespace is `Microsoft.NetworkFunction`.**
- ⚠️ **The name pattern genuinely caps at 80 characters**, unlike the network security perimeter resources in
  this library. Verified offline in both directions.

## Design decisions

- **Ingestion source types are reported, not refused.** Restricting them to ExpressRoute circuits would reject
  any type Microsoft adds later and, because a failed validation blocks destroy, would strand existing users.
  The module refuses only what is certainly malformed and emits the count, the flag, and the offending IDs.
- **Both nested blocks are flattened to a set and a list**, mirroring a one-entry limit that exists only in
  the provider's source, so a second entry fails at parse time rather than at apply.
- **`emission_destination_types` is defaulted rather than required.** One legal value exists, so defaulting
  costs the caller nothing and removes an argument that could only be written one way — while the value set is
  still validated, so a future addition fails loudly here instead of silently at Azure.
- **The region comparison is enabled, not performed.** The policy's region is independent of its collector's
  and this module receives only an ID, which carries no region. Both modules emit a matching
  `normalized_location` so the calling configuration can make the comparison neither can make alone.
- **The delete behaviour is emitted rather than only documented**, because the operational consequence — a
  destroy that looks hung but is not — is the most likely reason someone interrupts a healthy operation.
- **The absence of a security surface is stated as a finding**, since an empty hardening section on a
  networking resource usually reads as an oversight.
