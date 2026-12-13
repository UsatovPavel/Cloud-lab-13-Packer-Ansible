packer {
  required_plugins {
    yandex = {
      version = "~> 1.1"
      source  = "github.com/hashicorp/yandex"
    }
    ansible = {
      version = "~> 1.1"
      source  = "github.com/hashicorp/ansible"
    }
  }
}

variable "subnet_id" {
  type = string
}

variable "security_group_id" {
  type = string
}

variable "zone" {
  type    = string
  default = "ru-central1-a"
}

locals {
  resource_name = "lab13-ami-usatov-${formatdate("YYYYMMDDhhmmss", timestamp())}"
}

source "yandex" "ubuntu" {
  zone                   = var.zone
  subnet_id              = var.subnet_id
  security_group_ids     = [var.security_group_id]
  use_ipv4_nat           = true
  platform_id            = "standard-v3"
  instance_cores         = 2
  instance_core_fraction = 20
  instance_mem_gb        = 2
  instance_name          = local.resource_name
  disk_name              = local.resource_name
  disk_type              = "network-ssd"
  disk_size_gb           = 10

  source_image_family    = "ubuntu-2404-lts"
  source_image_folder_id = "standard-images"
  image_name             = local.resource_name
  image_family           = "lab13-ami-usatov-ubuntu2404"
  image_description      = "Ubuntu 24.04 with Flask and Nginx, built with Packer and Ansible"
  labels                 = { lab = "lab13-ami-usatov" }
  disk_labels            = { lab = "lab13-ami-usatov" }
  image_labels           = { lab = "lab13-ami-usatov" }

  ssh_username = "ubuntu"
  ssh_timeout  = "5m"
}

build {
  sources = ["source.yandex.ubuntu"]

  provisioner "ansible" {
    playbook_file = "ansible/build.yml"
    user          = "ubuntu"
  }

  provisioner "shell" {
    inline = [
      "sudo rm -f /home/ubuntu/.ssh/authorized_keys /etc/ssh/ssh_host_*",
      "sudo cloud-init clean --logs --seed --machine-id",
      "sudo apt-get clean",
      "sudo sync",
    ]
  }
}
