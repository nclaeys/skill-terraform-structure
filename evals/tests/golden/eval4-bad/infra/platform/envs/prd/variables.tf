variable "project_id" {
  description = "Scaleway project ID"
  type        = string
}

variable "region" {
  description = "Scaleway region"
  type        = string
  default     = "fr-par"
}

variable "api_jobs_image_tag" {
  description = "Tag of the api-jobs image"
  type        = string
}

variable "weather_schedule" {
  description = "Cron (UTC) of the weather job"
  type        = string
  default     = "5 * * * *"
}
