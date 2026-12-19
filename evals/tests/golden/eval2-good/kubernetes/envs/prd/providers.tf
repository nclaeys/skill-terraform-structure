provider "scaleway" {
  region     = "fr-par"
  zone       = "fr-par-1"
  project_id = var.project_id
}

# The cluster is created in platform/envs/<env>. Looked up by name, so this state never reads
# platform's state file, and platform can always be planned even when the cluster is unreachable.
data "scaleway_k8s_cluster" "this" {
  name = local.cluster_name
}

provider "kubernetes" {
  host                   = data.scaleway_k8s_cluster.this.kubeconfig[0].host
  token                  = data.scaleway_k8s_cluster.this.kubeconfig[0].token
  cluster_ca_certificate = base64decode(data.scaleway_k8s_cluster.this.kubeconfig[0].cluster_ca_certificate)
}

provider "helm" {
  kubernetes = {
    host                   = data.scaleway_k8s_cluster.this.kubeconfig[0].host
    token                  = data.scaleway_k8s_cluster.this.kubeconfig[0].token
    cluster_ca_certificate = base64decode(data.scaleway_k8s_cluster.this.kubeconfig[0].cluster_ca_certificate)
  }
}
