# ---------------------------------------------------------------------------
# weather: hourly Serverless Job that pulls the weather API into the raw bucket
# (api-jobs `python main.py weather`).
# ---------------------------------------------------------------------------

resource "scaleway_job_definition" "this" {
  name                   = "weather"
  image_uri              = "${var.registry.endpoint}/api-jobs:${var.image_tag}"
  startup_command        = ["python", "main.py"]
  args                   = ["weather"]
  cpu_limit              = 140
  memory_limit           = 256
  local_storage_capacity = 1000
  timeout                = "10m"

  env = {
    S3_ENDPOINT     = "https://s3.${var.lake.region}.scw.cloud"
    LAKE_BUCKET_RAW = var.lake.buckets["raw"]
  }

  cron {
    schedule = var.schedule
    timezone = "UTC"
  }
}
