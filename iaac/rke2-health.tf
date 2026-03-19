# Check when the RKE2 is ready to use by continuously trying to get the nodes status using kubectl, this is needed for later provisioning steps that require access to the cluster, such as deploying kube-vip and other cluster components, and also for user access to the cluster after provisioning
resource "null_resource" "rke2_cluster_health_check" {
  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    command     = <<-EOT
      do {
        $out = kubectl get nodes -o custom-columns='NAME:.metadata.name,STATUS:.status.conditions[?(@.type==\"Ready\")].status' 2>$null
        $notReady = $out | Select-String -Pattern 'False|Unknown|<none>'
        $ready    = $out | Select-String -Pattern 'True'
        if ($out -and -not $notReady -and $ready) { break }
        Write-Host 'Waiting for RKE2 cluster nodes to be Ready...'
        Start-Sleep -Seconds 5
      } while ($true)
      Write-Host 'RKE2 cluster is ready 🩺'
    EOT
  }

  depends_on = [
    proxmox_virtual_environment_vm.rke2_node,
    null_resource.rke2_kubeconfig,
    null_resource.kubeconfig_update
  ]
}