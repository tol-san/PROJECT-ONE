variable "project_id" {
  type        = string
  description = "project-bd277efe-a49e-4d51-95f"
}

variable "region" {
  type    = string
  default = "asia-southeast2"
}

variable "zone" {
  type    = string
  default = "asia-southeast2-a"
}

variable "network" {
  type    = string
  default = "default"
}
variable "credentials_file" {
  description = "Path to the ADC / service account JSON file"
  type        = string
  default     = "./credentials/adc.json"
}
