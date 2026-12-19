# Versions for the kubernetes/envs/* roots: the platform pins plus the providers
# that talk to the Kapsule cluster. Keep the scaleway pin equal to versions.tf.
terraform {
  required_version = ">= 1.10"

  required_providers {
    scaleway = {
      source  = "scaleway/scaleway"
      version = "= 2.57.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "= 3.0.2"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "= 2.38.0"
    }
  }
}
