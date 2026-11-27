terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}



# config the provider in order to create resources from the provide
provider "google" {
  credentials = file(var.credentials_file)
  project     = var.project_id
  zone        = var.zone
  region      = var.region
}

resource "tls_private_key" "automation_ssh" {
  algorithm = "ED25519"
}

resource "google_compute_instance" "vms" {
  for_each     = var.instances
  name         = each.key
  machine_type = each.value.machine_type
  zone         = var.zone

  # need to add this in order allow updates when resources changes 
  allow_stopping_for_update = true
  boot_disk {
    initialize_params {
      image = each.value.image
      size  = each.value.disk_size
      type  = each.value.disk_type
    }
  }

  network_interface {
    network = var.network
    access_config {
      # Assign ephemeral public IP 
    }
  }

  metadata = {
    ssh-keys = join("\n", [
      "${var.ssh_user}:${trimspace(file(pathexpand(var.local_ssh_pub_key_path)))}",
      "${var.ssh_user}:${trimspace(tls_private_key.automation_ssh.public_key_openssh)}"
    ])
  }

  provisioner "file" {
    content     = tls_private_key.automation_ssh.private_key_openssh
    destination = "/home/${var.ssh_user}/.ssh/id_ed25519"

    connection {
      type        = "ssh"
      user        = var.ssh_user
      private_key = file(pathexpand(replace(var.local_ssh_pub_key_path, ".pub", "")))
      host        = self.network_interface[0].access_config[0].nat_ip
    }
  }
  provisioner "remote-exec" {
    inline = [
      "chmod 700 /home/${var.ssh_user}/.ssh",
      "chmod 600 /home/${var.ssh_user}/.ssh/id_ed25519",
      "chown -R ${var.ssh_user}:${var.ssh_user} /home/${var.ssh_user}/.ssh"
    ]

    connection {
      type        = "ssh"
      user        = var.ssh_user
      private_key = file(pathexpand(replace(var.local_ssh_pub_key_path, ".pub", "")))
      host        = self.network_interface[0].access_config[0].nat_ip
    }
  }

  labels = {
    environment = "dev"
    managed_by  = "terraform"
  }

}

resource "google_compute_instance_group" "workers_ig" {
  name = "workers-instance-group"
  zone = var.zone
  instances = [
    google_compute_instance.vms["sonarqube-svr-02"].id,
    google_compute_instance.vms["nexus-svr-03"].id
  ]
  named_port {
    name = "http"
    port = 80
  }
}

resource "google_compute_firewall" "allow_ssh" {
  name    = "allow-ssh-project-one"
  network = var.network

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["ssh-enabled"]
}


resource "google_compute_firewall" "allow_lb_and_health_checks" {
  name    = "allow-lb-health-checks-workers"
  network = var.network

  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }

  # Google Cloud health check and load balancer proxy ranges
  source_ranges = ["35.191.0.0/16", "130.211.0.0/22"]
  target_tags   = ["worker-node"]
}

# 4. Google Cloud HTTP Load Balancer for Machine 2 & Machine 3
resource "google_compute_health_check" "workers_http_hc" {
  name                = "workers-http-health-check"
  check_interval_sec  = 10
  timeout_sec         = 5
  healthy_threshold   = 2
  unhealthy_threshold = 2

  http_health_check {
    port = 80
    request_path = "/"
  }
}

resource "google_compute_backend_service" "workers_backend" {
  name                  = "workers-backend-service"
  protocol              = "HTTP"
  port_name             = "http"
  timeout_sec           = 30
  health_checks         = [google_compute_health_check.workers_http_hc.id]
  load_balancing_scheme = "EXTERNAL_MANAGED"

  backend {
    group           = google_compute_instance_group.workers_ig.id
    balancing_mode  = "UTILIZATION"
    capacity_scaler = 1.0
  }
}

resource "google_compute_url_map" "workers_url_map" {
  name            = "workers-url-map"
  default_service = google_compute_backend_service.workers_backend.id
}

resource "google_compute_target_http_proxy" "workers_http_proxy" {
  name    = "workers-http-proxy"
  url_map = google_compute_url_map.workers_url_map.id
}

resource "google_compute_global_forwarding_rule" "workers_http_forwarding_rule" {
  name                  = "workers-http-forwarding-rule"
  target                = google_compute_target_http_proxy.workers_http_proxy.id
  port_range            = "80"
  load_balancing_scheme = "EXTERNAL_MANAGED"
}