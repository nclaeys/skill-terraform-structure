output "namespace" {
  description = "Namespace the controller runs in"
  value       = kubernetes_namespace_v1.this.metadata[0].name
}

output "ingress_class_name" {
  description = "IngressClass to put on Ingress resources"
  value       = "nginx"
}
