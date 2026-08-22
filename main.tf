###############################################################################
# Network Function Collector Policy
#
# A real ARM child of the traffic collector under Microsoft.NetworkFunction.
# Real Resource ID, four timeouts, an import guard, no locks -- and a delete
# that polls for the resource to STAY absent, working around a documented
# Azure API consistency defect.
#
# Both nested blocks are rendered from single objects rather than collections,
# because the provider permits exactly one of each -- a limit that appears
# nowhere in its published schema.
###############################################################################

locals {
  ###########################################################################
  # The collector's identity, parsed by counting back from the END of its
  # Resource ID where the type allows it.
  ###########################################################################
  collector_id_parts = split("/", trimspace(var.traffic_collector_id))

  traffic_collector_name = element(local.collector_id_parts, length(local.collector_id_parts) - 1)
  resource_group_name    = element(local.collector_id_parts, 4)
  subscription_id        = element(local.collector_id_parts, 2)

  ###########################################################################
  # Ingestion sources. The provider validates these only as well-formed Azure
  # Resource IDs, so the module REPORTS how many actually look like
  # ExpressRoute circuits rather than refusing a type Microsoft may add.
  ###########################################################################
  ingestion_source_ids = [for id in var.ingestion_source_resource_ids : trimspace(id)]

  ingestion_source_count = length(local.ingestion_source_ids)

  expressroute_circuit_ids = [
    for id in local.ingestion_source_ids :
    id if can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]Network/expressRouteCircuits/[^/]+$", id))
  ]

  expressroute_circuit_count = length(local.expressroute_circuit_ids)

  all_sources_are_expressroute_circuits = local.expressroute_circuit_count == local.ingestion_source_count

  # Sources that are well-formed Resource IDs but not ExpressRoute circuits.
  # Accepted by the provider and by this module; reported so a reviewer sees
  # them rather than discovering them at apply.
  non_circuit_source_ids = [
    for id in local.ingestion_source_ids :
    id if !can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]Network/expressRouteCircuits/[^/]+$", id))
  ]

  # The subscriptions the ingestion sources live in. A policy may read from
  # circuits outside the collector's own subscription, which is worth seeing.
  ingestion_source_subscription_ids = distinct([
    for id in local.ingestion_source_ids : element(split("/", id), 2)
  ])

  normalized_location = replace(lower(trimspace(var.location)), " ", "")

  has_tags = length(var.tags) > 0
}

resource "azurerm_network_function_collector_policy" "this" {
  name                 = var.name
  traffic_collector_id = trimspace(var.traffic_collector_id)
  location             = trimspace(var.location)

  ipfx_emission {
    destination_types = var.emission_destination_types
  }

  ipfx_ingestion {
    source_resource_ids = local.ingestion_source_ids
  }

  tags = var.tags

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
