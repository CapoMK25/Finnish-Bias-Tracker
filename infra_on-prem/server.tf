# On-prem there is no "create a server" API call: the Lian-Li is installed by hand
# (Ubuntu Server 24.04 LTS, OpenSSH enabled, one sudo user). Terraform then
# configures it over SSH, replacing hcloud_server + hcloud_firewall + hcloud_ssh_key.

locals {
  ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))

  cloud_init = templatefile("${path.module}/cloud-init.yml", {
    app_dir        = "/opt/fbt"
    ssh_public_key = local.ssh_public_key
    lan_cidr       = var.lan_cidr
    enable_gpu     = var.enable_gpu
    nvidia_driver  = var.nvidia_driver_package
  })
}

# Keep a copy of the rendered config for review (gitignored)
resource "local_file" "rendered_cloud_init" {
  content         = local.cloud_init
  filename        = "${path.module}/.rendered-cloud-init.yml"
  file_permission = "0600"
}

# Server configuration (replaces hcloud_server + hcloud_firewall)
resource "terraform_data" "fbt" {
  # Re-run bootstrap only if the host or the rendered config changes
  triggers_replace = [var.host, sha256(local.cloud_init)]

  connection {
    type        = "ssh"
    host        = var.host
    user        = var.ssh_user
    private_key = file(pathexpand(var.ssh_private_key_path))
  }

  provisioner "file" {
    content     = local.cloud_init
    destination = "/tmp/fbt-cloud-init.yml"
  }

  # Apply the cloud-config via cloud-init's NoCloud seed (works on bare metal)
  provisioner "remote-exec" {
    inline = [
      "set -e",
      "sudo mkdir -p /var/lib/cloud/seed/nocloud",
      "sudo install -m 0600 /tmp/fbt-cloud-init.yml /var/lib/cloud/seed/nocloud/user-data",
      "echo 'instance-id: fbt-onprem-${substr(sha256(local.cloud_init), 0, 8)}' | sudo tee /var/lib/cloud/seed/nocloud/meta-data >/dev/null",
      "rm -f /tmp/fbt-cloud-init.yml",
      "sudo cloud-init clean --logs",
      "sudo cloud-init init",
      "sudo cloud-init modules --mode=config",
      "sudo cloud-init modules --mode=final",
    ]
  }

  # Equivalent of the old ignore_changes lifecycle: don't wipe a working box
  # when only cosmetic variables change.
  lifecycle {
    ignore_changes = [input]
  }
}
