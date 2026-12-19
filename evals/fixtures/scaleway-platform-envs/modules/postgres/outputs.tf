output "instance_id" {
  description = "ID of the RDB instance"
  value       = scaleway_rdb_instance.this.id
}
