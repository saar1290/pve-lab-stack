<div align="center">

[⬅️ Overview](../README.md) &nbsp;·&nbsp; **Guide 1 of 2: Proxmox** &nbsp;·&nbsp; [Secrets](secrets-sops.md) &nbsp;·&nbsp; [Guide 2: Kubernetes ➡️](Talos-K8s-setup.md)

# 🖥️ Proxmox and infrastructure

</div>

| ⏱️ Takes | 🧰 You run | 🏁 You end with |
|---|---|---|
| ~1–2 hours | PowerShell (as admin) + WSL | A 3-node Proxmox cluster with Ceph, DNS, Harbor, a lab CA and Talos templates |

All commands run from the **repository root** unless a step says otherwise.

---

## 📋 Step 0 · Check the plan

1. Pick a size: [HA](minimal-ha.md) (what the code builds) or [single node](minimal-single-node.md) (needs code changes).
2. Compare it with what the code creates today:

   | Item | Current code |
   |---|---|
   | Proxmox VMs | 3 × 16 vCPU, 16 GB RAM; disks: 250 GB OS, 200 GB OSD, 40 GB WAL/DB |
   | Talos | 3 control planes + 3 workers, 4 vCPU / 4096 MiB / 50 GB each |
   | DNS | dnsmasq LXC, 1 core, 256 MiB, 10 GB |
   | Harbor | 4 cores, 6144 MiB, 100 GB |

3. Adjust sizes and host paths in [`create-pve-nodes.ps1`](../scripts/proxmox/infra/create-pve-nodes.ps1) if needed.

> [!CAUTION]
> **The scripts wipe disks.** First boot expects `/dev/sda` = installer, `/dev/sdb` = Ceph data, `/dev/sdc` = WAL/DB. It can wipe `/dev/sdc`, and Ceph setup can wipe `/dev/sdb`. Use disposable lab disks only.

> [!WARNING]
> **Known size bug:** the WAL/DB partitioning asks for 4 GiB + 40 GiB (first boot) and 4 GiB + 36 GiB (Terraform) on a 40 GB disk. Make the WAL/DB disk bigger, or reduce **both** values, before building the ISOs.

<details>
<summary><b>Why?</b> Ceph disks, HA and storage tips</summary>

- Ceph is fixed at pool size 3 / min_size 2. Setting `pve_nodes` to one node is accepted but **won't** give you a working single-node Ceph.
- Three nodes and three control planes don't prove HA by themselves. Test placement and node failure.
- The WAL/DB disk carries latency-sensitive I/O, so put it on faster storage than the OSD data. In the script, `$vmPath` holds the WAL/DB VHDX and `$vmCephPath` the OSD VHDX. Check the **physical** disks behind those paths, not just drive letters.
- Changing the script doesn't resize existing VHDX files.

</details>

## 🧰 Step 1 · Tools and network

1. Enable **Hyper-V** and reboot if asked.
2. Install the workstation tools (elevated PowerShell):

   ```powershell
   .\scripts\services\setup-lab-tools.ps1
   ```

   It installs jq, Terraform, kubectl, kubens/kubectx, kubecolor, talosctl, kubeconfig-merge, **sops** and **age**. It also creates your SOPS key (see the [secrets guide](secrets-sops.md)) and sets up your PowerShell profile. Open a new terminal afterwards.

   > [!NOTE]
   > **Packer is not included.** Install it separately, for example with `choco install packer`.

3. Keep the default lab addresses, or change them **everywhere** (answer files, VM script, `infrastructure/main.tf`, Packer variables, Talos inputs):

   | What | Address |
   |---|---|
   | Proxmox nodes 1–3 | `192.168.100.100` – `.102` |
   | DNS / Harbor | `192.168.100.53` / `.104` |
   | Management / Argo CD VMs | `192.168.100.106` / `.107` |
   | Talos API VIP | `192.168.100.240` |
   | Talos nodes / service pool | `.210–.230` / `.200–.209` |

<details>
<summary><b>Why?</b> What the VM script changes on Windows</summary>

- It creates the **internal** switch `Proxmox-Lab`, host address `192.168.100.1/24`, NAT, port proxies and a firewall rule. It doesn't create an external switch.
- An existing, conflicting NetNat stops it from creating the lab NAT.
- It enables nested virtualization and MAC spoofing on the VMs.
- Its Harbor port forward points at `192.168.100.50`, **not** `.104`. Fix it if you need Harbor through that forward.

</details>

## 💿 Step 2 · Build the installer ISOs

1. Create an SSH key if you don't have one:

   ```powershell
   ssh-keygen -t ed25519
   ```

2. Create `pve-ais/pve-node-1.toml` … `pve-node-3.toml` from [`pve-template.toml`](../pve-ais/pve-template.toml). Set each node's FQDN, IP/CIDR, gateway, DNS, root password, timezone and SSH public key.

   > [!IMPORTANT]
   > Names and IPs must match the **ordered** `pve_nodes` in [`infrastructure/main.tf`](../infrastructure/main.tf). Node 1 is the bootstrap node. These files hold passwords and are git-ignored.

3. In WSL, from the repo root:

   ```bash
   bash scripts/proxmox/infra/generate-ais-image.sh 9.1-1
   ```

   This downloads and verifies the Proxmox ISO and writes one ISO per node to `pve-ais-image/`. Rebuild after changing an answer file or the first-boot script.

<details>
<summary><b>Why?</b> Things that trip people up</summary>

- The generator changes apt sources and installs packages in the WSL distribution it runs in.
- The VM script picks the alphabetically **last** matching ISO per node, not necessarily the version you just built. Delete old ISOs.

</details>

## ⚙️ Step 3 · Create the Proxmox nodes

```powershell
.\scripts\proxmox\infra\create-pve-nodes.ps1
```

The VMs start right away and install unattended. When they're up, check each node:

```powershell
100..102 | ForEach-Object { ssh root@192.168.100.$_ "hostname; lsblk; tail -n 100 /var/log/ais-first-boot.log" }
```

> [!TIP]
> **✅ Check:** no errors in the log, the right disks, and usable WAL/DB partitions. The "partition complete" line alone doesn't prove success.

<details>
<summary><b>Why?</b> If something looks wrong</summary>

- If a node's AIS ISO is missing, the script falls back to the plain ISO. Stop and fix it instead of clicking through the graphical installer.
- After install, make sure the VM boots the installed system and doesn't restart the installer from the ISO.
- Don't form the cluster or create Ceph by hand; Terraform does that in the next step.

</details>

## 🏗️ Step 4 · Build the infrastructure

1. Review [`infrastructure/main.tf`](../infrastructure/main.tf): node order, network, storage and versions.
2. Make sure `prox.lab.local` (your `proxmox_host`) resolves to node 1 on Windows, and SSH works to every node.
3. Pass the root password through an environment variable (never in a file):

   ```powershell
   $env:TF_VAR_proxmox_root_password = Read-Host "Proxmox root password" -MaskInput
   Set-Location .\infrastructure
   terraform init
   terraform plan
   terraform apply
   ```

   `-MaskInput` needs PowerShell 7. In Windows PowerShell 5.1, use `Read-Host -AsSecureString` and convert it, or set the variable another way that keeps it out of your history.

4. **Approve the Windows certificate prompt** when it appears. It imports the new lab CA.

Terraform forms the cluster, sets up Ceph, creates DNS and Harbor, builds the Talos templates (110/111), generates the lab CA and the CAPMOX token, and writes `ssl/` and `kubernetes/management-cluster/capmox/clusterctl.yaml`.

## ✅ Step 5 · Check and collect credentials

```powershell
ssh root@192.168.100.100 "pvecm status; ceph -s; ceph osd tree; pvesm status"
Test-NetConnection harbor.lab.local -Port 443
Test-NetConnection dns.lab.local -Port 53
```

> [!TIP]
> **✅ Check:** Ceph healthy, storages `k8s-storage` and `shared-fs` present, templates 110/111 present, `clusterctl.yaml` written, Harbor and the Proxmox UI open in the browser. Port 53 above tests TCP only; also try a DNS lookup against `192.168.100.53`.

To see the stored passwords (private terminal only), from `infrastructure/`:

```powershell
terraform output -raw proxmox_root_password; Write-Host ""
terraform output -raw harbor_password; Write-Host ""
```

**➡️ Next:** [set up SOPS secrets](secrets-sops.md), then [Guide 2: Kubernetes](Talos-K8s-setup.md).

---

<details>
<summary><b>♻️ Recovery and cleanup</b></summary>

- Back up Terraform state, `ssl/` and anything important first. Destroying infrastructure can destroy Ceph data.
- Destroy in reverse order (ecosystem → Talos → Argo CD → management → infrastructure) while the nodes are still reachable, and read every destroy plan.
- To remove the Hyper-V VMs, preview first:

  ```powershell
  .\scripts\proxmox\infra\remove-pve-nodes.ps1 -WhatIf
  ```

  It deletes the VMs and disks only. It doesn't update Terraform state or remove the networking, so don't use it as a state reset.

</details>
