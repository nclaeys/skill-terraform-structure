mock_provider "scaleway" {}

variables {
  context = {
    name_prefix = "acme-dev"
    env         = "dev"
    tags        = ["acme", "dev", "terraform"]
  }
}

run "namespace_is_private" {
  command = plan

  assert {
    condition     = scaleway_registry_namespace.this.is_public == false
    error_message = "The registry namespace must be private."
  }

  assert {
    condition     = scaleway_registry_namespace.this.name == "acme-dev"
    error_message = "The namespace is named after the env prefix."
  }
}
