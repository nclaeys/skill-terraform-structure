output "namespace" {
  description = "Namespace ingress-nginx runs in"
  value       = helm_release.this.namespace
}
