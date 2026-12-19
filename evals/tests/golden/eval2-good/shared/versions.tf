# shared/versions.tf: the one place provider versions are pinned. Symlinked into every root
# (bootstrap, platform/envs/*, kubernetes/envs/*); never edit the symlinks.
# Upgrade: change a pin here, then run `terraform init -upgrade` and plan in every root.
terraform {
  required_version = ">= 1.10"

  required_providers {
    scaleway = {
      source  = "scaleway/scaleway"
      version = "= 2.57.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "= 3.6.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "= 3.3.0"
    }
  }
}
