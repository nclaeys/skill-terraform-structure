# Reads the cluster and registry created by platform/envs/dev.
data "terraform_remote_state" "platform" {
  backend = "s3"
  config = {
    bucket                      = "acme-tfstate"
    key                         = "platform/dev.tfstate"
    region                      = "fr-par"
    endpoints                   = { s3 = "https://s3.fr-par.scw.cloud" }
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
  }
}

data "scaleway_k8s_cluster" "this" {
  cluster_id = data.terraform_remote_state.platform.outputs.cluster_id
}

locals {
  kubeconfig = data.scaleway_k8s_cluster.this.kubeconfig[0]
}
