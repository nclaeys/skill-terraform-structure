# ---------------------------------------------------------------------------
# The prod environment: the foundation once, then one module per app.
#
#   foundation  private network, lake buckets, registry namespace
#   weather     hourly API pull into the raw bucket
# ---------------------------------------------------------------------------

module "foundation" {
  source      = "../../modules/foundation"
  name_prefix = "acme-prod"
}

module "weather" {
  source    = "../../modules/weather"
  registry  = module.foundation.registry
  lake      = module.foundation.lake
  image_tag = var.api_jobs_image_tag
  schedule  = var.weather_schedule
}

module "holidays" {
  source    = "../../modules/holidays"
  registry  = module.foundation.registry
  lake      = module.foundation.lake
  image_tag = var.api_jobs_image_tag
  schedule  = "0 2 * * *"
}
