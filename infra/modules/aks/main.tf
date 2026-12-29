# Private AKS cluster for SterlingLine (planned in every environment, applied nowhere in
# the lab; see ADR-0003). Every security setting is fixed here, not left to callers.
resource "azurerm_kubernetes_cluster" "this" {
  count = var.enabled ? 1 : 0

  #checkov:skip=CKV_AZURE_117:Host encryption is on; a customer-managed disk encryption set comes with the Phase 3 cluster build
  #checkov:skip=CKV_AZURE_170:sku_tier is Standard (paid SLA) for prod and dr; Free for dev and staging by decision (infra/README.md)

  name                = "aks-${var.name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  dns_prefix          = "aks-${var.name}"
  sku_tier            = var.sku_tier

  # The API server has no public endpoint; it is reached from inside the network.
  private_cluster_enabled = true

  # Sign-in only with Entra ID and Azure RBAC; the static admin kubeconfig is disabled.
  local_account_disabled            = true
  role_based_access_control_enabled = true
  azure_active_directory_role_based_access_control {
    tenant_id              = var.tenant_id
    azure_rbac_enabled     = true
    admin_group_object_ids = var.admin_group_object_ids
  }

  # Pods get Azure identities through workload identity: no secrets in the cluster.
  oidc_issuer_enabled       = true
  workload_identity_enabled = true

  # Security patches arrive automatically.
  automatic_upgrade_channel = "patch"
  node_os_upgrade_channel   = "NodeImage"

  azure_policy_enabled         = true # admission control from Azure Policy (Phase 3)
  image_cleaner_enabled        = true
  image_cleaner_interval_hours = 48

  default_node_pool {
    name                         = "system"
    vm_size                      = var.node_vm_size
    vnet_subnet_id               = var.subnet_id
    auto_scaling_enabled         = true
    min_count                    = var.node_min_count
    max_count                    = var.node_max_count
    only_critical_addons_enabled = true
    host_encryption_enabled      = true        # temp and cache disks encrypted on the host
    os_disk_type                 = "Ephemeral" # OS disk on local storage: faster, nothing persists
    os_disk_size_gb              = 64
    node_public_ip_enabled       = false
    os_sku                       = "AzureLinux"
    max_pods                     = 50
    zones                        = ["1", "2", "3"]
    temporary_name_for_rotation  = "systemtmp"
    tags                         = var.tags
  }

  # Node pools are defined here (Manual), not created on demand by Node Auto Provisioning.
  node_provisioning_profile {
    mode = "Manual"
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_data_plane  = "cilium"
    network_policy      = "cilium" # default-deny policies per namespace (k8s-namespace)
    load_balancer_sku   = "standard"
    outbound_type       = "loadBalancer"
  }

  oms_agent {
    log_analytics_workspace_id      = var.log_analytics_workspace_id
    msi_auth_for_monitoring_enabled = true
  }

  key_vault_secrets_provider {
    secret_rotation_enabled = true
  }

  tags = var.tags
}
