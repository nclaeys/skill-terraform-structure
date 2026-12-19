variable "registry" {
  description = "The registry namespace: endpoint is rg.<region>.scw.cloud/<namespace>"
  type = object({
    endpoint = string
  })
}

variable "lake" {
  description = "The lake: its region and the bucket name of each zone"
  type = object({
    region  = string
    buckets = map(string)
  })
}

variable "image_tag" {
  description = "Tag of the api-jobs image"
  type        = string
}

variable "schedule" {
  description = "Cron (UTC) of the job"
  type        = string
}
