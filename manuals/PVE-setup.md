# 🚀 Ultimate Proxmox VE & Talos Lab Guide
### High-Performance Nested Cluster: Hyper-V ➔ Proxmox ➔ Kubernetes (Talos)
**Optimized for:** Intel Ultra 9 285K | 96GB RAM | 5GbE Networking | Host CIDR: 10.0.0.0/24

---

## 🏗️ Phase 1: Hyper-V Preparation
Nested virtualization with Hyper-V requires specific settings to ensure Proxmox can run its own VMs with near-native performance. This guide uses PowerShell for a fast and repeatable setup.

### 1. Enable Hyper-V on Windows
First, ensure the Hyper-V role is enabled on your Windows machine.

Open PowerShell as an **Administrator** and run the following command:
```powershell
Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All
```
You will be prompted to restart your computer to complete the installation.

### 2. Create an External Virtual Switch
For the Proxmox nodes to be accessible on your local network, you need to create a virtual switch connected to your physical network adapter.

1.  **Find your network adapter name:** Run `Get-NetAdapter` to list your network adapters. Identify the one connected to your main network (e.g., "Ethernet", "Wi-Fi").
2.  **Create the switch:** Replace `"YOUR_ADAPTER_NAME"` with the name you found.

```powershell
New-VMSwitch -Name "ExternalSwitch" -NetAdapterName "YOUR_ADAPTER_NAME" -AllowManagementOS $true
```

### 3. VM Hardware Specifications

> **Note:** The VMs are created by running `scripts/create-pve-nodes.ps1` in Phase 2, after you choose your installation method. The script attaches the correct ISO automatically depending on whether you chose AIS or the manual installer.
The script creates VMs with the following recommended settings:

| Component | Setting | Reason |
| :--- | :--- | :--- |
| **Generation** | 2 | Modern firmware (UEFI) and features. |
| **Processors** | 16 Cores | Optimal for Ultra 9 P-core allocation. |
| **Virtualization** | **ExposeVirtualizationExtensions** | **MANDATORY** for nested KVM in Proxmox. |
| **Memory** | 16 GB | Sufficient for a capable home lab cluster. |
| **Network** | ExternalSwitch | Direct access to your 10.0.0.0/24 network. |
| **Disk** | 250 GB | High-performance dynamic VHDX. |
| **Secure Boot** | Off | Required for Proxmox installer. |

---

## � Phase 1.5: Generate SSH Key (Prerequisite for AIS)

Before generating the AIS ISOs, you need an SSH public key. The AIS answer files (`pve-ais/pve-node<N>.toml`) embed the public key under `root-ssh-keys` so that passwordless root access works from first boot — no manual key-copy step required after install.

**If you already have a key at `~/.ssh/id_ed25519.pub` (or `id_rsa.pub`), skip to the next step.**

### Windows (PowerShell)

```powershell copy
ssh-keygen -t ed25519 -C "your@email.com"
# Accept the default path. Optionally add a passphrase.

# Print the public key — you'll paste this into the .toml files
Get-Content "$env:USERPROFILE\.ssh\id_ed25519.pub"
```

### macOS & Linux

```bash copy
ssh-keygen -t ed25519 -C "your@email.com"
# Accept the default path. Optionally add a passphrase.

# Print the public key
cat ~/.ssh/id_ed25519.pub
```

### Update the answer files

Open each `pve-ais/pve-node<N>.toml` and replace (or add) the value under `root-ssh-keys` with your public key:

```toml
root-ssh-keys = [
    "ssh-ed25519 AAAA... your@email.com"
]
```

> The key is already present in the provided answer files with an example value. Replace it with your own before running `generate-ais-image.sh`.

---

## �💿 Phase 2: Proxmox VE Installation

There are two ways to install Proxmox VE on the nodes. **Option A (AIS)** is the recommended automated path — it uses a pre-generated answer-file ISO that installs without any user interaction. **Option B** covers the standard graphical installer if you prefer a manual setup.

---

### Option A: Automated Install (AIS) — Recommended

The Proxmox Auto Install Assistant (`proxmox-auto-install-assistant`) injects an answer file into the OEM ISO so the installer runs fully unattended. The per-node answer files live in `pve-ais/` and the generation script in `scripts/generate-ais-image.sh`.

#### Step 1 — Generate the AIS ISOs (run once from WSL or Linux)

```bash
# From the pve-lab-stack/ directory
bash scripts/generate-ais-image.sh 9.1-1
```

`generate-ais-image.sh` now requires the Proxmox version as a positional argument.

Examples:

```bash
# Known-stable nested Hyper-V path
bash scripts/generate-ais-image.sh 9.1-1

# Newer release (use with Hyper-V generation guidance below)
bash scripts/generate-ais-image.sh 9.2-1
```

The script will:
1. Install `proxmox-auto-install-assistant` from the Proxmox apt repo (if not already present).
2. Download the OEM ISO to `pve-ais-image/` (if not already present).
3. Produce one ISO per node: `pve-ais-image/pve-node1_<version>.iso`, `pve-node2_…`, `pve-node3_…`.

#### Step 2 — Create the Hyper-V VMs

Now run the PowerShell script. It will create each VM and automatically attach the per-node AIS ISO from `pve-ais-image/`. If no AIS ISO is found for a node it falls back to the OEM ISO.

Open PowerShell as an **Administrator** from the `pve-lab-stack/` directory:
```powershell
.\scripts\create-pve-nodes.ps1
```

Before running, verify these variables at the top of `scripts/create-pve-nodes.ps1`:
- `$proxmoxVersion` must match the version used when generating AIS ISOs.
- `$vmGeneration` controls Hyper-V generation:
    - `2` for UEFI Gen2 (recommended for Proxmox 9.1 in this lab).
    - `1` for compatibility when Proxmox 9.2 installer media is not detected on Gen2.
- Paths and switch names: `$vmPath`, `$vmCephPath`, `$aisImageDir`, `$switchName`.

#### Step 3 — Boot and wait

Start each VM. The installer runs silently with the settings from the answer file:

| Node | FQDN | IP |
|:---|:---|:---|
| pve-node1 | `pve-node1.lab.local` | `10.0.0.100` |
| pve-node2 | `pve-node2.lab.local` | `10.0.0.101` |
| pve-node3 | `pve-node3.lab.local` | `10.0.0.102` |

The node will reboot automatically when done. Access the Web UI at `https://10.0.0.10<N>:8006`.

#### Monitor the first-boot script

After the nodes are reachable over SSH, run one command per PowerShell window
on the Hyper-V host:

```powershell
ssh root@192.168.100.100 "tail -n 100 -F /var/log/ais-first-boot.log"
ssh root@192.168.100.101 "tail -n 100 -F /var/log/ais-first-boot.log"
ssh root@192.168.100.102 "tail -n 100 -F /var/log/ais-first-boot.log"
```

Use the addresses from your answer files if different. Press **Ctrl+C** to
stop monitoring; reconnect after any reboot. If SSH or the log is not yet
available, wait for installation and first boot to start, then retry.

Before running IaC, check all three logs for errors and confirm the nodes are
reachable after any kernel-update reboot. The `AIS first-boot partition script
complete` message only marks the end of the partition section; it does **not**
guarantee the script succeeded or that its later reboot has completed.

> **Known issue:** The current first-boot script requests 4 GiB for WAL plus
> 40 GiB for DB on the default 40 GiB WAL/DB disk. This cannot fit; check the
> partitioning output and resolve it before enabling Ceph in IaC.

> **Customising the answer files:** Edit `pve-ais/pve-node<N>.toml` before running the generation script. Re-run the script after any change to rebuild the ISOs — changes to `ais-first-on-boot.sh` also require a regeneration since the script is baked into the ISO at generation time.

---

### Option B: Manual Graphical Install

> See the **[Manual Install Supplement](./PVE-manual-install.md)** for full step-by-step instructions — VM creation, graphical installer wizard, SSH key setup, and repository configuration.

---


## 📸 Phase 2.1: Local Hosts File

> **Fully automated — no manual steps required.**
>
> The Stage 1 Terraform infra apply runs `scripts/add-hosts.ps1` as a provisioner, which automatically adds all lab hostnames to your local `C:\Windows\System32\drivers\etc\hosts` file:
>
> - `pve-node1.lab.local`, `pve-node1`
> - `pve-node2.lab.local`, `pve-node2`
> - `pve-node3.lab.local`, `pve-node3`
> - `harbor.lab.local`
> - `talos-node1`, `talos-node2`, `talos-node3`
> - `talos-worker1`, `talos-worker2`, `talos-worker3`
> - `argocd.lab.local`, `argocd-grpc.lab.local`
> - `vault.lab.local`
>
> The script is idempotent — re-running Terraform will skip entries that already exist.

---

## 📸 Phase 2.2: Configure Host SSH Access

> **AIS users:** Your SSH public key was embedded in the answer files during Phase 1.5 — root access works from first boot. Skip straight to [Verify Access](#verify-access) to confirm.
>
> **Manual install users:** See [Manual Install Supplement → Step 3](./PVE-manual-install.md#step-3--configure-ssh-access) for key-copy steps.

### Verify Access
You should now be able to SSH into the Proxmox node from your host machine without a password.
```bash copy
ssh root@pve-node<#>
```

---

## ⚙️ Phase 2.3: System & Repository Configuration *(Manual install only)*

> **AIS users:** The first-boot script already handles repository configuration automatically. Skip this phase.
>
> **Manual install users:** See [Manual Install Supplement → Step 4](./PVE-manual-install.md#step-4--system--repository-configuration).

---

## 🛠️ Phase 2.4: Cluster Formation & Optimization
*   **Create Cluster:** Node 1 UI > `Datacenter` > `Cluster` > `Create Cluster` (Name: `PROX-LAB`).
*   **Join Cluster:** Copy `Join Information` from Node 1. On Node 2 & 3 UI > `Join Cluster` > Paste the info and pve password.

---

## 🗄️ Phase 3 (Optional): Proxmox Shared Storage (Ceph)

Manual shared-storage configuration has moved to the manual installer supplement.

- **Manual install users:** Follow [Manual Install Supplement → Step 7: Proxmox Shared Storage (Ceph)](./PVE-manual-install.md#step-7--proxmox-shared-storage-ceph).
- **AIS / Terraform-driven users:** Skip this phase unless you want to inspect or manage Ceph manually from the Proxmox UI.

---

## 🤖 Phase 2.5: Terraform Provider Credentials

Configure `pve_nodes` in `infrastructure/main.tf` as an ordered list of name/IP pairs:

```hcl
pve_nodes = [
  { name = "pve-node-1", ip = "192.168.100.100" }, # bootstrap
  { name = "pve-node-2", ip = "192.168.100.101" },
  { name = "pve-node-3", ip = "192.168.100.102" },
]
```

Define one to three nodes, with a unique name and IP for each. The first entry
is the bootstrap node. Verify each IP belongs to its named node before applying;
Terraform cannot infer that association from the values. If upgrading an
existing configuration, replace the separate `pve_nodes` and `pve_ips` inputs
with these pairs in the same order. The `pve_nodes` and `pve_ips` Terraform
outputs remain separate lists for downstream consumers. Review `terraform plan`
before applying to an existing lab.

The Terraform provider used here is [`bpg/proxmox`](https://registry.terraform.io/providers/bpg/proxmox/latest/docs), which authenticates via **SSH as root** rather than an API token. No dedicated Proxmox user or API token creation is needed.

The provider requires:

| Credential | Where it comes from |
| :--- | :--- |
| Proxmox root SSH private key | `~/.ssh/id_ed25519` (same key embedded in the AIS ISOs) |
| `PROXMOX_VE_PASSWORD` env var | Root password for the Proxmox API endpoint |

Export the password before running Terraform (or add it to your shell profile):

```powershell
[System.Environment]::SetEnvironmentVariable("PROXMOX_VE_PASSWORD", "your-root-password", "User")
$env:PROXMOX_VE_PASSWORD = "your-root-password"
[System.Environment]::SetEnvironmentVariable("TF_VAR_proxmox_root_password", "your-root-password", "User")
$env:TF_VAR_proxmox_root_password = "your-root-password"
```

The first line makes it permanent for future terminals, and the second line makes it available immediately in the current terminal.

> The SSH key at `~/.ssh/id_ed25519` must be the same key that was embedded in the AIS answer files (or copied to the nodes during manual install). The Terraform provider uses it for SSH-based file uploads and `remote-exec` provisioners.

This is the final mandatory phase of this setup guide.

The remaining phases in this document are optional operational references.

---

## Next Steps: Kubernetes Setup
With the Proxmox VE cluster configured through Phase 2.5, the infrastructure is ready for a Kubernetes deployment.

Please proceed to the [Talos & Kubernetes Deployment Guide](./Talos-K8s-setup.md) for instructions on running the two-stage Terraform apply that provisions the Talos cluster, the full Kubernetes ecosystem, and all supporting services.

---

## 🧹 Phase 4 (Optional): pve Cluster Cleanup
### Remove the Hyper-V lab VMs

To delete the PVE VMs and their OS, Ceph OSD, and WAL/DB VHDX files, run the
following from the repository root in PowerShell on the Hyper-V host. If
needed, the script requests elevation in a new PowerShell window; approve the
Windows prompt and review the confirmation in that window. Press Enter there
when the script finishes to return to the original window. Errors are shown
before this pause. This permanently deletes the VMs and all data on these disks.

```powershell
.\scripts\proxmox\infra\remove-pve-nodes.ps1 -WhatIf
.\scripts\proxmox\infra\remove-pve-nodes.ps1
```

The script asks for confirmation and defaults to `pve-node-1` through
`pve-node-3`, `D:\VMs\proxmox`, and `E:\proxmox-ceph`, matching the VM
creation script. If those settings were changed, provide matching `-NodeNames`,
`-VmPath`, and `-CephPath` arguments. After confirmation, it removes target VM
checkpoints and lets Hyper-V merge their disks before deleting each VM. Merging
may take time and requires free disk space. The script stops if disks are
unexpected or shared with another VM. It waits up to 30 minutes per VM for
checkpoint disks to merge; adjust this with `-MergeTimeoutSeconds` if needed.
If the wait times out, check Hyper-V and retry. Missing
VMs are skipped, but matching leftover VHDX files are still removed. ISOs,
Hyper-V networking, and Terraform state are not deleted.

Deleting the VMs does not reset Terraform state. Back up and deliberately
reconcile the infrastructure and downstream Terraform states before a fresh
apply; otherwise Terraform may still believe the old resources exist. Avoid
destroy provisioners that require SSH to nodes that have already been deleted.

### Remove a PVE cluster configuration

If you need to reset or troubleshoot a broken pve cluster, these commands will force-remove the cluster configuration from a node, allowing it to be re-initialized.

**Run these commands on the node you want to remove from the cluster:**
```bash copy
systemctl stop pve-cluster corosync
pmxcfs -l
rm /etc/corosync/*
rm /etc/pve/corosync.conf
killall pmxcfs
systemctl start pve-cluster
```

---

## 🩺 Phase 5 (Optional): Ceph Troubleshooting

### Problem: `HEALTH_WARN` with "pgs inactive"
After creating your first pool, it's common to see a health warning like `Reduced data availability: XXX pgs inactive`. This happens because the pool requires a minimum number of OSDs to be active (defined by `min_size`, default is 2), and there aren't enough OSDs available yet to meet this requirement.

**Run these diagnostic commands on a Proxmox node shell:**

```bash copy
# 1. Check the overall Ceph status
ceph status

# 2. Verify that your OSDs are up and in the cluster
# You should see one OSD for each of your nodes, and the status should be "up".
ceph osd tree

# 3. Check the replica size of your pool
# The 'size' is the total number of replicas (e.g., 3).
# The 'min_size' is the minimum required to allow I/O (e.g., 2).
ceph osd pool get k8s-storage size
ceph osd pool get k8s-storage min_size
```

### Solution: Adjust Pool Size for Your Cluster
If you only have one or two OSDs running, you must tell the pool it's okay to run with fewer replicas.

**⚠️ WARNING:** Reducing the replica count lowers data redundancy. This is acceptable for a temporary lab setup but not for production.

```bash
# --- If you have only ONE OSD running ---
# This allows the cluster to become active with a single copy of the data.
ceph osd pool set k8s-storage size 1
ceph osd pool set k8s-storage min_size 1

# --- If you have only TWO OSDs running ---
# This allows the cluster to become active with two copies of the data.
ceph osd pool set k8s-storage size 2
ceph osd pool set k8s-storage min_size 1 # min_size must be less than size
```

After running the appropriate command, the Ceph status should transition from `HEALTH_WARN` to `HEALTH_OK` within a minute or two as the placement groups become active. Once you add more OSDs to the cluster, you should set the size back to 3.

```bash
# Set back to default after adding a third OSD
ceph osd pool set k8s-storage size 3
ceph osd pool set k8s-storage min_size 2
```