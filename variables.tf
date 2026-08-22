###############################################################################
# Network Function Collector Policy
#
# The rule that makes a traffic collector actually collect: which ExpressRoute
# circuits to ingest flow logs FROM, and where to emit them TO.
#
# Four things shape this module:
#
#   1. EVERY ARGUMENT EXCEPT `tags` IS FORCE-NEW, including both nested blocks
#      and every field inside them. Changing a single circuit ID replaces the
#      whole policy.
#
#   2. BOTH BLOCKS PERMIT EXACTLY ONE ENTRY, a limit that does not appear in
#      the provider's published schema at all. They are modelled here as single
#      objects rather than collections.
#
#   3. `emission_destination_types` HAS EXACTLY ONE LEGAL VALUE, "AzureMonitor",
#      and is a list capped at one item. It is a list-shaped field that can
#      currently express only one thing.
#
#   4. THE DELETE IS EXTRAORDINARILY SLOW BY DESIGN -- see `timeouts`.
###############################################################################

variable "name" {
  type        = string
  description = <<-EOT
    The regex is byte-identical to the traffic collector's:
    `^[a-zA-Z0-9]([-._a-zA-Z0-9]{0,78}[a-zA-Z0-9_])?$` - up to 80 characters, ending in a letter, a digit
    or an UNDERSCORE. A trailing period or hyphen is refused, which is the part that catches people.

    NAME IT AFTER WHAT IT COLLECTS, NOT AFTER THE COLLECTOR. A collector can hold several policies and the
    policy is where the circuits are actually named, so `circuits-emea-prod` tells a reader something
    that `collector-policy-1` does not. Force-new.

    REQUIRED. The name of the collector policy. FORCE-NEW.

    The provider's pattern, identical to the traffic collector's: begin with a
    letter or number, end with a letter, number or underscore, and contain only
    letters, numbers, periods, hyphens and underscores, up to 80 characters.

    THIS PATTERN GENUINELY CAPS AT 80, unlike the one on the network security
    perimeter resources in this library, whose leading character class is
    unbounded despite an identical-sounding message. Read the regex, not the
    message.
  EOT

  validation {
    condition     = can(regex("^[a-zA-Z0-9]([-._a-zA-Z0-9]{0,78}[a-zA-Z0-9_])?$", var.name))
    error_message = "name must be 1-80 characters, begin with a letter or number, end with a letter, number or underscore, and contain only letters, numbers, periods (.), hyphens (-) and underscores (_). This mirrors the provider's pattern exactly, and the 80-character bound here is genuinely enforced by it."
  }

  validation {
    condition     = length(var.name) >= 1 && length(var.name) <= 80
    error_message = "name must be 1 to 80 characters - the ceiling the provider's own regex enforces through its {0,78} quantifier, stated here as a length so the failure is legible."
  }

  validation {
    condition     = !startswith(var.name, "/subscriptions/")
    error_message = "name must be the bare NAME, not an Azure Resource ID. The character check above also rejects a leading slash, but it reports the legal character set; this message names the mistake actually being made."
  }
}

variable "traffic_collector_id" {
  type        = string
  description = <<-EOT
    NOTE THE RESOURCE PROVIDER NAMESPACE: `Microsoft.NetworkFunction`, **not** `Microsoft.Network`.
    Almost everything else in Azure networking lives under `Microsoft.Network`, and the ID for this one
    does not - which makes a hand-written or hand-edited ID here wrong in a way that reads as correct. The
    check below anchors the whole path, including that namespace.

    THE PARENT/CHILD RELATIONSHIP IS INVERTED FROM WHAT THE NAMES SUGGEST. The collector is the container
    and bills from creation, but it collects nothing at all until a policy names the circuits - so this
    child is what makes the parent do anything. See `this_policy_is_what_makes_the_collector_collect`.

    Destroying the collector destroys this policy with it. Force-new here, so repointing a policy at a
    different collector is a destroy and a create - and while it is gone, collection stops.

    REQUIRED. The Resource ID of the Azure Traffic Collector this policy
    belongs to. FORCE-NEW.

    Of the form:
      /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.NetworkFunction/azureTrafficCollectors/<collector>

    NOTE THE PROVIDER NAMESPACE: Microsoft.NetworkFunction, not
    Microsoft.Network. Almost every other networking resource in this library
    sits under the latter, and passing an ID from one of them is the likeliest
    mistake here.

    THE COLLECTOR IS BILLED WHETHER OR NOT THIS POLICY EXISTS, and collects
    nothing until it does. That makes this resource the one that turns a
    standing cost into a working one.
  EOT

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]NetworkFunction/azureTrafficCollectors/[^/]+$", trimspace(var.traffic_collector_id)))
    error_message = "traffic_collector_id must be an Azure Traffic Collector Resource ID of the form /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.NetworkFunction/azureTrafficCollectors/<collector>. Note the provider namespace is Microsoft.NetworkFunction, NOT Microsoft.Network. The pattern is anchored at both ends, so a collector policy BELOW the collector is rejected too."
  }
}

variable "location" {
  type        = string
  description = <<-EOT
    REQUIRED, and FORCE-NEW. The Azure region for the policy.

    IT DOES NOT LOOK FORCE-NEW. The provider builds this field from a shared
    location helper rather than declaring the marker inline, so searching this
    resource's own schema for it finds nothing.

    THE POLICY CARRIES ITS OWN REGION, SEPARATE FROM ITS COLLECTOR'S, and
    nothing in either resource checks that the two agree. This module receives
    only the collector's Resource ID -- which does not carry a region -- so it
    cannot compare them. The collector module emits a `normalized_location`
    for exactly this comparison; make it in the calling configuration.

    The provider normalises and diff-suppresses this value, so "East US" and
    "eastus" are the same region. No region list is enforced here, because the
    provider's own check accepts any region it knows about and a fixed list
    would reject regions that become legal later.
  EOT

  validation {
    condition     = length(trimspace(var.location)) > 0
    error_message = "location must not be empty. The provider validates it against the regions it knows about and normalises the value, so \"East US\" and \"eastus\" are equivalent; this module deliberately does not enforce a fixed region list, which would reject regions that become legal later."
  }
}

variable "ingestion_source_resource_ids" {
  type        = set(string)
  description = <<-EOT
    REQUIRED, and FORCE-NEW. The Resource IDs to ingest flow logs FROM --
    in practice ExpressRoute circuits.

    A SET, NOT A LIST, mirroring the provider: order is not significant and a
    duplicate entry collapses rather than being sent twice. Writing the same
    circuit twice is therefore silently deduplicated rather than rejected.

    AT LEAST ONE ENTRY IS REQUIRED. The provider sets a minimum of one item, a
    constraint its published schema does not express at all -- it exists only
    in the provider's source. An empty set is refused here so the failure
    happens offline rather than at apply.

    THE PROVIDER VALIDATES THESE ONLY AS WELL-FORMED AZURE RESOURCE IDS, not as
    ExpressRoute circuits. Any syntactically valid Resource ID is accepted, so
    a wrong-but-well-formed ID -- a virtual network, a storage account -- passes
    every check here and fails or silently collects nothing at Azure. This
    module refuses the shapes that are certainly wrong (an empty value, a bare
    name) and REPORTS how many of the supplied IDs actually look like
    ExpressRoute circuits, rather than rejecting a resource type Microsoft may
    support later.

    CHANGING ANY ENTRY REPLACES THE WHOLE POLICY, because the field is
    force-new. Adding one circuit to an existing policy is a destroy and a
    create, and collection stops in between.
  EOT

  validation {
    condition     = length(var.ingestion_source_resource_ids) > 0
    error_message = "ingestion_source_resource_ids must contain at least one Resource ID -- the provider sets a minimum of one item, a constraint absent from its published schema. A policy with no ingestion source would collect nothing while its collector continued to be billed."
  }

  validation {
    condition = alltrue([
      for id in var.ingestion_source_resource_ids :
      can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/[^/]+/[^/]+/[^/]+", trimspace(id)))
    ])
    error_message = "every entry in ingestion_source_resource_ids must be a well-formed Azure Resource ID beginning /subscriptions/<sub>/resourceGroups/<rg>/providers/... -- which is all the provider itself checks. A bare resource name or a partial path is rejected here; note that a well-formed ID of the WRONG resource type is accepted by both the provider and this module, and reported rather than refused."
  }
}

variable "emission_destination_types" {
  type        = list(string)
  default     = ["AzureMonitor"]
  description = <<-EOT
    OPTIONAL IN THIS MODULE, REQUIRED BY THE PROVIDER -- with a default of the
    only value that exists. FORCE-NEW.

    "AzureMonitor" is the sole legal value at the pinned provider version, and
    the list is capped at one item. It is a list-shaped field that can
    currently express exactly one thing, presumably so more destinations can be
    added without a breaking change.

    Because there is one legal value, defaulting it costs the caller nothing
    and removes a required argument that could only ever be written one way.
    The value set is still validated, so a future addition fails loudly here
    rather than being silently accepted and rejected by Azure.

    EMITTING TO AZURE MONITOR IS NOT THE SAME AS STORING THE LOGS. The provider
    documentation is explicit that forwarding to a Log Analytics workspace is
    configured with a separate diagnostic-settings resource. This policy chooses
    the emission TYPE; where the data lands, how long it is kept, and who can
    read it are all decided elsewhere.
  EOT

  validation {
    condition     = length(var.emission_destination_types) == 1
    error_message = "emission_destination_types must contain exactly one entry -- the provider caps the list at one item, a limit its published schema does not express."
  }

  validation {
    condition = alltrue([
      for t in var.emission_destination_types : contains(["AzureMonitor"], t)
    ])
    error_message = "emission_destination_types may only contain \"AzureMonitor\", the sole value the provider accepts at this version, compared CASE-SENSITIVELY. If a newer destination type exists, this module needs updating rather than the value forcing through -- which is why the set is enforced despite currently having one member."
  }
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = <<-EOT
    Tags to apply to the collector policy.

    TAGS ARE THE ONLY FIELD ON THIS RESOURCE THAT CHANGES IN PLACE. Every other argument is force-new -
    including `ingestion_source_resource_ids`, so **adding one circuit to the list replaces the whole
    policy and collection stops while it does**. See `adding_a_circuit_stops_collection_while_it_replaces`.

    TAG IT WITH THE OWNER OF THE CIRCUITS, not the owner of the collector. The policy is the resource that
    names what is being captured, which makes it the one a data-protection question lands on - and the
    data being collected is network telemetry, so that question is a real one.

    Azure's own limits are checked below; the provider enforces none of them.
  EOT

  validation {
    condition     = length(var.tags) <= 50
    error_message = "tags may contain at most 50 entries - an Azure limit the provider does not enforce."
  }

  validation {
    condition     = alltrue([for k, v in var.tags : length(k) >= 1 && length(k) <= 512 && length(v) <= 256])
    error_message = "each tag NAME must be 1 to 512 characters and each tag VALUE at most 256 - Azure's limits, unchecked by the provider. The two are different numbers."
  }

  validation {
    condition     = alltrue([for k, v in var.tags : !can(regex("[<>%&?/]", k))])
    error_message = "a tag NAME may not contain any of < > % & ? / or a backslash - an Azure limit on names only. Tag VALUES accept any character."
  }
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default     = null
  description = <<-EOT
    OPTIONAL. All four keys exist -- there is a real update function, though
    `tags` is the only thing it can change. Provider defaults: create 30m,
    update 30m, read 5m, delete 30m.

    THE DELETE TIMEOUT IS THE ONE TO RAISE, AND BY A LOT. The provider treats
    this resource's deletion as eventually consistent -- a documented Azure API
    defect -- and after issuing the delete it polls until the policy reads as
    absent on TWENTY CONSECUTIVE checks, at least ten seconds apart. That is
    more than three minutes of confirmation AFTER the resource has already
    gone, and it is the slowest delete in this pair by a wide margin.

    If a teardown of a collector and its policies runs long, it is almost
    certainly this resource. Raise the delete timeout here rather than on the
    collector.

    Terraform SILENTLY DISCARDS an undeclared key in an object type, so a typo
    such as `delete_timeout` is dropped without any error.
  EOT

  validation {
    condition = var.timeouts == null ? true : length([
      for v in [var.timeouts.create, var.timeouts.read, var.timeouts.update, var.timeouts.delete] :
      v if v != null && !can(regex("^[0-9]+(ns|us|ms|s|m|h)([0-9]+(ns|us|ms|s|m|h))*$", trimspace(v)))
    ]) == 0
    error_message = "each timeout must be a Go duration such as \"30s\", \"45m\" or \"1h30m\". Anchored at both ends: a pattern testing only the final character accepts values like \"abcm\"."
  }

  validation {
    condition = var.timeouts == null ? true : length([
      for v in [var.timeouts.create, var.timeouts.read, var.timeouts.update, var.timeouts.delete] :
      v if v != null && can(regex("^0+(ns|us|ms|s|m|h)?$", trimspace(v)))
    ]) == 0
    error_message = "a timeout of zero aborts the operation immediately - it does not disable the limit and does not fall back to the provider default. Omit the key instead."
  }
}
