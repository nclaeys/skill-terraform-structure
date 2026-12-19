output "job_definition_id" {
  description = "ID of the weather job definition"
  value       = scaleway_job_definition.this.id
}
