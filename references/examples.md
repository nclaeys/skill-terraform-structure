# Examples

Use these patterns as a guide; they aren't templates to copy word for word. Use the client's cloud, backend and naming.

## shared/versions.tf and the symlinks

```hcl
# shared/versions.tf: the one place provider versions are pinned. Symlinked into every root.
# Upgrade: change a pin here, then `make tf-upgrade` (terraform init -upgrade + plan in every root).
terraform {
  required_version = ">= 1.10"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.38.1"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "= 2.38.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "= 3.0.2"
    }
  }
}
```

```sh
cd platform/envs/prd && ln -s ../../../shared/versions.tf versions.tf
cd bootstrap         && ln -s ../shared/versions.tf versions.tf
```

```hcl
# modules/postgres/versions.tf: a minimum only; the root's pin decides the version
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0"
    }
  }
}
```

## bootstrap/

```hcl
# bootstrap/main.tf
# Tier 0: only the state store for platform/ and the configured layers. Applied once, by hand
# (README.md). Its own state starts local and is then migrated into the bucket it creates.
resource "azurerm_resource_group" "state" {
  name     = "rg-${var.client}-tfstate"
  location = var.location
}

resource "azurerm_storage_account" "state" {
  name                     = "st${var.client}tfstate"
  resource_group_name      = azurerm_resource_group.state.name
  location                 = azurerm_resource_group.state.location
  account_tier             = "Standard"
  account_replication_type = "ZRS"

  blob_properties {
    versioning_enabled = true
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_storage_container" "state" {
  name               = "tfstate"
  storage_account_id = azurerm_storage_account.state.id
}
```

```hcl
# bootstrap/backend.tf: add after the first apply, then `terraform init -migrate-state`
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-acme-tfstate"
    storage_account_name = "stacmetfstate"
    container_name       = "tfstate"
    key                  = "bootstrap.tfstate"
  }
}
```

## platform/envs/prd/

```hcl
# platform/envs/prd/backend.tf
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-acme-tfstate"
    storage_account_name = "stacmetfstate"
    container_name       = "tfstate"
    key                  = "platform/prd.tfstate"
  }
}
```

```hcl
# platform/envs/prd/main.tf
locals {
  context = {
    name_prefix = "acme-prd"
    env         = "prd"
    location    = "westeurope"
    tags        = { env = "prd", managed_by = "terraform", repo = "acme-infra" }
  }
}
```

```hcl
# platform/envs/prd/modules.tf
# ---------------------------------------------------------------------------
# prd: the network and shared services once, then one module per component.
#
#   network     VNet, subnets, private DNS
#   postgres    Flexible Server (HA in prd), private only
#   lake        storage account with bronze/silver/gold containers
#   aks         cluster and node pools; what runs on it is in kubernetes/envs/prd
#   ingest_api  the partner API, with its alerts
# ---------------------------------------------------------------------------

module "network" {
  source        = "../../../modules/network"
  context       = local.context
  address_space = "10.30.0.0/16"
}

module "postgres" {
  source     = "../../../modules/postgres"
  context    = local.context
  subnet_id  = module.network.subnet_ids["data"]
  sku_name   = "GP_Standard_D4ds_v5" # dev: B_Standard_B2s
  ha_enabled = true                  # dev: false
}

module "aks" {
  source     = "../../../modules/aks"
  context    = local.context
  subnet_id  = module.network.subnet_ids["aks"]
  node_count = 3
}
```

```hcl
# platform/envs/prd/outputs.tf: the contract for kubernetes/envs/prd
output "aks_cluster_name" {
  description = "Name of the AKS cluster, read by kubernetes/envs/prd"
  value       = module.aks.cluster_name
}

output "aks_resource_group" {
  description = "Resource group of the AKS cluster"
  value       = module.aks.resource_group_name
}
```

## kubernetes/envs/prd/: the configured layer

```hcl
# kubernetes/envs/prd/providers.tf
# The cluster is created in platform/envs/prd. Looked up by name, so this state never depends on
# platform's state file, and platform can always be planned even when the cluster is unreachable.
data "azurerm_kubernetes_cluster" "this" {
  name                = "aks-acme-prd"
  resource_group_name = "rg-acme-prd-aks"
}

provider "kubernetes" {
  host                   = data.azurerm_kubernetes_cluster.this.kube_config[0].host
  cluster_ca_certificate = base64decode(data.azurerm_kubernetes_cluster.this.kube_config[0].cluster_ca_certificate)
  # use exec with kubelogin for Entra-enabled clusters instead of client certificates
}

provider "helm" {
  kubernetes = {
    host                   = data.azurerm_kubernetes_cluster.this.kube_config[0].host
    cluster_ca_certificate = base64decode(data.azurerm_kubernetes_cluster.this.kube_config[0].cluster_ca_certificate)
  }
}
```

```hcl
# kubernetes/envs/prd/modules.tf
module "ingress" {
  source = "../../../modules/ingress-nginx"
}

module "argocd" {
  source   = "../../../modules/argocd"
  hostname = "argocd.acme.example"
}
```

`terraform_remote_state` works too, when there is no data source to look the thing up by name:

```hcl
data "terraform_remote_state" "platform" {
  backend = "azurerm"
  config = {
    resource_group_name  = "rg-acme-tfstate"
    storage_account_name = "stacmetfstate"
    container_name       = "tfstate"
    key                  = "platform/prd.tfstate"
  }
}
```

## A module: header in main.tf, access in rbac.tf

```hcl
# modules/postgres/main.tf
# ---------------------------------------------------------------------------
# postgres: the Flexible Server every workload shares, reachable only from the VNet.
#
# - One server, one database per workload. The roles and grants are not here: they need the
#   postgresql provider, which talks to this server, so they live in databases/envs/<env>.
# - HA (zone-redundant) only where ha_enabled: dev runs without it to halve the cost.
# - Entra admin only, no password admin (ADR 0007).
# ---------------------------------------------------------------------------
```

```hcl
# modules/postgres/rbac.tf
resource "azurerm_postgresql_flexible_server_active_directory_administrator" "this" {
  server_name         = azurerm_postgresql_flexible_server.this.name
  resource_group_name = azurerm_postgresql_flexible_server.this.resource_group_name
  tenant_id           = var.tenant_id
  object_id           = var.admin_group_object_id
  principal_name      = var.admin_group_name
  principal_type      = "Group"
}
```

## Wrong: provider and its target in one state

```hcl
# platform/envs/prd/modules.tf: don't do this
module "aks" { ... }

provider "kubernetes" {
  host = module.aks.host # unknown on the first apply, stale after a replace
}

resource "kubernetes_namespace" "apps" { ... } # breaks the plan whenever the cluster is down
```

Move the provider and everything that uses it to `kubernetes/envs/prd`.
