# The network every SterlingLine workload in one environment sits in. Nothing here is
# reachable from the internet: there are no public IPs, and every subnet has an NSG.

resource "azurerm_resource_group" "this" {
  name     = "rg-${var.name}"
  location = var.location
  tags     = var.tags
}

resource "azurerm_virtual_network" "this" {
  name                = "vnet-${var.name}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  address_space       = [var.address_space]
  tags                = var.tags
}

locals {
  # /20 for workloads (AKS nodes, later), /24 for private endpoints.
  subnets = {
    workloads         = cidrsubnet(var.address_space, 4, 0)
    private-endpoints = cidrsubnet(var.address_space, 8, 16)
  }
}

resource "azurerm_subnet" "this" {
  for_each = local.subnets

  name                            = "snet-${each.key}"
  resource_group_name             = azurerm_resource_group.this.name
  virtual_network_name            = azurerm_virtual_network.this.name
  address_prefixes                = [each.value]
  default_outbound_access_enabled = false # no implicit internet egress (SR-15)

  # Network policies stay on for the private endpoint subnet, so NSG rules apply to it.
  private_endpoint_network_policies = "Enabled"
}

resource "azurerm_network_security_group" "this" {
  for_each = local.subnets

  name                = "nsg-${var.name}-${each.key}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = var.tags

  # Azure's default rules already deny inbound internet traffic. This rule makes the
  # intent explicit and shows up in reviews and in Checkov.
  security_rule {
    name                       = "deny-internet-inbound"
    priority                   = 4000
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "this" {
  for_each = local.subnets

  subnet_id                 = azurerm_subnet.this[each.key].id
  network_security_group_id = azurerm_network_security_group.this[each.key].id
}
