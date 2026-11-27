variable "project_id" {
  type        = string
  description = "GCP Project ID"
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

variable "ssh_user" {
  description = "Linux user name used for SSH access"
  type        = string
  default     = "redmit999w"
}

variable "local_ssh_pub_key_path" {
  type    = string
  default = "~/.ssh/id_ed25519.pub"
}

variable "instances" {
  description = "Configuration for each VM"
  type = map(object({
    machine_type = string
    disk_size    = number
    disk_type    = string
    image        = string
  }))

  default = {
    "jenkins-svr-01" = {
      machine_type = "e2-standard-2"
      disk_size    = 50
      disk_type    = "pd-balanced"
      image        = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
    }

    "sonarqube-svr-02" = {
      machine_type = "e2-standard-2"
      disk_size    = 50
      disk_type    = "pd-balanced"
      image        = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
    }

    "nexus-svr-03" = {
      machine_type = "e2-standard-2"
      disk_size    = 50
      disk_type    = "pd-balanced"
      image        = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
    }
  }
}