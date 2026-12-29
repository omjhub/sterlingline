# Private DNS for private endpoints: inside the network, a storage or vault hostname
# resolves to a private IP, so traffic never leaves Azure's backbone.
resource "azurerm_private_dns_zone" "this" {
  for_each = toset(var.zones)

  name                = each.value
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

locals {
  links = {
    for pair in setproduct(var.zones, keys(var.vnet_ids)) :
    "${pair[0]}|${pair[1]}" => { zone = pair[0], vnet = pair[1] }
  }
}

resource "azurerm_private_dns_zone_virtual_network_link" "this" {
  for_each = local.links

  name                 = "link-${each.value.vnet}"
  private_dns_zone_id  = azurerm_private_dns_zone.this[each.value.zone].id
  virtual_network_id   = var.vnet_ids[each.value.vnet]
  registration_enabled = false
  tags                 = var.tags
}
