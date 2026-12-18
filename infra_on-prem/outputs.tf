output "server_ip" {
  description = "LAN address of the on-prem server"
  value       = var.host
}

output "ssh_command" {
  description = "SSH command to connect"
  value       = "ssh deploy@${var.host}"
}

output "app_dir" {
  description = "Application directory on the server"
  value       = "/opt/fbt"
}

output "gpu_check" {
  description = "Verify the RTX 3080 is visible to Docker after bootstrap (and a reboot, if the driver was just installed)"
  value       = var.enable_gpu ? "ssh deploy@${var.host} docker run --rm --gpus all nvidia/cuda:12.4.1-base-ubuntu22.04 nvidia-smi" : "GPU disabled"
}
