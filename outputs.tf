###############################################################################
# Identity
###############################################################################

output "id" {
  description = "The Resource ID of the collector policy, of the form .../Microsoft.NetworkFunction/azureTrafficCollectors/<collector>/collectorPolicies/<policy>. Note the provider namespace: Microsoft.NetworkFunction, not Microsoft.Network."
  value       = azurerm_network_function_collector_policy.this.id
}

output "name" {
  description = "The policy name as configured. Force-new."
  value       = azurerm_network_function_collector_policy.this.name
}

output "traffic_collector_id" {
  description = "The Resource ID of the parent traffic collector, as supplied. Force-new."
  value       = azurerm_network_function_collector_policy.this.traffic_collector_id
}

output "traffic_collector_name" {
  description = "The collector's name, parsed from the END of its Resource ID rather than from a fixed index."
  value       = local.traffic_collector_name
}

output "resource_group_name" {
  description = "The resource group holding the collector, parsed from its Resource ID. The policy lives in the same one -- the provider builds this policy's ID from the collector's, so there is no separate resource group to supply."
  value       = local.resource_group_name
}

output "subscription_id" {
  description = "The subscription holding the collector, parsed from its Resource ID. Note this is where the POLICY lives, not necessarily where the circuits it reads from live -- that is reported separately."
  value       = local.subscription_id
}

output "location" {
  description = "The policy's region as stored by Azure. The provider normalises this value and suppresses diffs on it, so a configured \"East US\" reads back as \"eastus\" without producing a change."
  value       = azurerm_network_function_collector_policy.this.location
}

output "normalized_location" {
  description = "The configured region lowercased with spaces removed -- the same normalisation the provider applies. Emitted so a caller can compare this policy's region against its collector's, which is the one consistency check neither resource performs and neither module can make alone."
  value       = local.normalized_location
}

output "the_module_cannot_check_the_region_against_the_collectors" {
  description = "Constant true. The policy carries its own region, separate from its collector's, and nothing in either resource checks that the two agree. This module receives only the collector's Resource ID, which does not carry a region, so the comparison is impossible here. The collector module emits a matching `normalized_location` for exactly this purpose -- make the comparison in the calling configuration."
  value       = true
}

###############################################################################
# WHAT IS BEING COLLECTED -- and what the provider does not check
###############################################################################

output "ingestion_source_resource_ids" {
  description = "The Resource IDs this policy ingests flow logs from, as supplied and whitespace-trimmed. A SET on the input, mirroring the provider, so order is not significant and duplicates collapse silently rather than being rejected."
  value       = local.ingestion_source_ids
}

output "ingestion_source_count" {
  description = "How many distinct sources this policy reads from. Emitted because the figure a reviewer wants is a count, not a list -- and because duplicates in the input have already collapsed by the time it is computed."
  value       = local.ingestion_source_count
}

output "expressroute_circuit_count" {
  description = "How many of the ingestion sources are recognisably ExpressRoute circuit Resource IDs. THE PROVIDER DOES NOT CHECK THE RESOURCE TYPE AT ALL -- it validates only that each value is a well-formed Azure Resource ID -- so this is a report, not a guarantee, and the module deliberately does not refuse an unrecognised type that Microsoft may support later."
  value       = local.expressroute_circuit_count
}

output "all_sources_are_expressroute_circuits" {
  description = "Whether every ingestion source looks like an ExpressRoute circuit. When false, the policy still plans and applies cleanly: a well-formed Resource ID of the wrong type -- a virtual network, a storage account -- passes every check the provider makes. Assert on this if the intent is ExpressRoute-only collection, because nothing else will tell you."
  value       = local.all_sources_are_expressroute_circuits
}

output "non_circuit_source_ids" {
  description = "The ingestion sources that are well-formed Resource IDs but not ExpressRoute circuits. Empty in the ordinary case. Listed rather than merely counted, because the useful thing when the flag above is false is knowing WHICH entry is wrong."
  value       = local.non_circuit_source_ids
}

output "ingestion_source_subscription_ids" {
  description = "The distinct subscriptions the ingestion sources live in. A policy may read from circuits outside its own subscription, which is worth seeing in a plan -- the permissions needed to create the policy and the permissions over the circuits it names are not the same set."
  value       = local.ingestion_source_subscription_ids
}

output "the_provider_does_not_validate_the_source_resource_type" {
  description = "Constant true, and the quietest way to get this resource wrong. Ingestion sources are checked only as well-formed Azure Resource IDs. A syntactically valid ID of the wrong type is accepted at plan, accepted at apply, and stored -- after which the policy simply collects nothing from it. There is no error to find."
  value       = true
}

output "this_module_reports_the_source_types_rather_than_refusing_them" {
  description = "Constant true, and a deliberate choice. Restricting ingestion sources to ExpressRoute circuits would reject any resource type Microsoft adds later -- and because a failed validation blocks `terraform destroy` as well as apply, it would also strand anyone who had already used one. The module refuses only the shapes that are certainly wrong and reports the rest."
  value       = true
}

###############################################################################
# Emission -- choosing a type is not choosing a destination
###############################################################################

output "emission_destination_types" {
  description = "The emission destination types as configured. \"AzureMonitor\" is the only value the provider accepts at this version, and the list is capped at one item -- a list-shaped field that can currently express exactly one thing."
  value       = azurerm_network_function_collector_policy.this.ipfx_emission[0].destination_types
}

output "emitting_to_azure_monitor_is_not_the_same_as_storing_the_logs" {
  description = "Constant true, and the gap most likely to be missed when this resource is read as complete. The provider's own documentation says to use a separate diagnostic-settings resource to forward logs to a Log Analytics workspace. This policy chooses the emission TYPE; where the data lands, how long it is retained, and who can read it are decided by a resource this module does not create and cannot see."
  value       = true
}

output "the_module_cannot_see_where_the_logs_are_retained" {
  description = "Constant true, and it is a data-protection question rather than a networking one. Flow logs describe which addresses and ports communicated across the circuits named above. Their destination, retention period and access controls live on a diagnostic setting elsewhere, so nothing here can report them -- and a guessed answer would be exactly the one a reviewer relies on."
  value       = true
}

output "only_one_of_each_nested_block_is_permitted" {
  description = "Constant true, and the reason this module's emission and ingestion inputs are a plain list and a set rather than collections of blocks. The provider caps both `ipfx_emission` and `ipfx_ingestion` at one entry, a limit that does NOT appear in its published schema -- so a module modelling them as repeatable blocks would accept a second and fail only at apply."
  value       = true
}

output "the_minimum_of_one_ingestion_source_is_invisible_in_the_published_schema" {
  description = "Constant true. The ingestion source set carries a minimum of one item that exists only in the provider's source. A module permitting an empty set would plan cleanly, fail at apply, and in the meantime describe a policy that collects nothing while its collector is billed."
  value       = true
}

###############################################################################
# What this resource does
###############################################################################

output "this_policy_is_what_makes_the_collector_collect" {
  description = "Constant true. A traffic collector is billed while it exists and ingests nothing on its own. This policy is the resource that names the circuits and the emission destination -- it turns a standing cost into a working one, which is the opposite of the usual relationship between a parent and its child."
  value       = true
}

output "the_data_collected_is_network_telemetry" {
  description = "Constant true, and the reason this resource deserves a data-protection read despite having no security-relevant argument. ExpressRoute flow logs record source and destination addresses, ports and byte counts. That is not a secret, but it describes who communicated with whom, and where it is retained is governed entirely outside this module."
  value       = true
}

output "this_resource_has_no_security_relevant_argument" {
  description = "Constant true, stated deliberately rather than left as an absence. There is no public-access toggle, TLS floor, encryption switch or identity block here, so this suite's secure-by-default rule has nothing to apply -- there is no risky option a caller must type to enable. An empty hardening section on a networking resource usually indicates an oversight, so the absence is recorded as a finding."
  value       = true
}

###############################################################################
# The change surface
###############################################################################

output "force_new_fields" {
  description = "Everything except `tags` -- including both nested blocks and every field inside them. Adding a single circuit to an existing policy is a destroy and a create, not an update. Note `location` is on this list: the provider builds that field from a shared helper rather than declaring the marker inline, so searching this resource's own schema for it finds nothing."
  value       = ["name", "traffic_collector_id", "location", "ipfx_emission", "ipfx_ingestion"]
}

output "fields_that_can_change_after_creation" {
  description = "Only `tags`. The update function exists but can change nothing else, which makes this resource effectively immutable in everything that matters."
  value       = ["tags"]
}

output "fields_azure_returns_on_read" {
  description = "The fields the provider populates from the Azure response. `name` and the collector reference are rebuilt from the Resource ID instead, which is why a rename is detected as a replacement rather than as drift."
  value       = ["location", "tags", "ipfx_emission", "ipfx_ingestion"]
}

output "adding_a_circuit_stops_collection_while_it_replaces" {
  description = "Constant true, and the practical cost of a force-new collection list. Extending a policy to a second circuit destroys the policy and creates a new one; between the two, the collector has no policy attached and gathers nothing -- while continuing to be billed. Where a gap is unacceptable, create the replacement policy alongside the original and remove the old one afterwards."
  value       = true
}

###############################################################################
# Lifecycle and posture
###############################################################################

output "the_delete_waits_for_twenty_consecutive_absent_reads" {
  description = "Constant true, and the single most useful operational fact about this resource. The provider treats its deletion as eventually consistent -- a documented Azure API defect -- and after issuing the delete it polls until the policy reads as absent on TWENTY CONSECUTIVE checks, at least ten seconds apart. That is over three minutes of confirmation AFTER the resource has already gone. A destroy that appears to hang is almost certainly proceeding normally; raise `timeouts.delete` rather than interrupting it."
  value       = true
}

output "this_delete_is_far_slower_than_the_collectors" {
  description = "Constant true, and it decides which timeout to raise when a teardown runs long. The parent traffic collector's delete completes normally; this one polls for minutes after the fact. In a stack of a collector and its policies, the policy is the slow half."
  value       = true
}

output "destroying_the_collector_destroys_this_policy_too" {
  description = "Constant true. The policy is a child of the traffic collector and shares its lifecycle -- and because the collector's `location`, name and resource group are all force-new, editing any of them takes this policy with it."
  value       = true
}

output "the_import_guard_can_be_switched_off_by_the_caller" {
  description = "Constant true, and it is NOT a setting on this module. The provider checks for an existing policy of this name and fails with a requires-import error -- UNLESS the caller's provider block enables the feature that skips that check and permits overwriting existing resources. That switch lives in the caller's `provider` block, where this module cannot see or influence it."
  value       = true
}

output "lifecycle_prevent_destroy_is_not_available_to_a_module_caller" {
  description = "Constant true. `lifecycle` is not valid inside a module block, so a caller cannot add prevent_destroy or ignore_changes here. Where destroy protection matters, apply a CanNotDelete management lock -- which prevents deletion and does NOT prevent the replacement that editing any non-tag field would cause."
  value       = true
}

output "this_is_a_real_azure_resource_not_a_composite" {
  description = "Constant true. The Resource ID is returned by Azure, the delete is a real delete, and the resource can be imported directly."
  value       = true
}

output "the_provider_takes_no_lock_on_the_traffic_collector" {
  description = "Constant true. Several policies on one collector are created concurrently and safely, because each is its own ARM record."
  value       = true
}

output "has_tags" {
  description = "Whether any tag was set. The only field on this resource that can be corrected without replacing it, which makes it the only one worth getting wrong."
  value       = local.has_tags
}

output "no_secret_is_accepted_or_emitted_by_this_module" {
  description = "Constant true. The resource declares no sensitive field and takes no credential."
  value       = true
}
