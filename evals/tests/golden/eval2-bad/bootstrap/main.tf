resource "scaleway_object_bucket" "tfstate" {
  name = "acme-tfstate"
  versioning {
    enabled = true
  }
  lifecycle {
    prevent_destroy = true
  }
}
