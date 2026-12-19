output "lake_buckets" {
  description = "Bucket name per lake zone"
  value       = module.foundation.lake.buckets
}
