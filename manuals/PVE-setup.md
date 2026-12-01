<div align="center">

[⬅️ Overview](../README.md) &nbsp;·&nbsp; **Guide 1 of 2: Proxmox** &nbsp;·&nbsp; [Secrets](secrets-sops.md) &nbsp;·&nbsp; [Guide 2: Kubernetes ➡️](Talos-K8s-setup.md)

# 🖥️ Proxmox and infrastructure

</div>

| ⏱️ Takes | 🧰 You run | 🏁 You end with |
|---|---|---|
| ~1–2 hours | PowerShell (as admin) + WSL, or a Linux shell | A 3-node Proxmox cluster with Ceph, DNS, Harbor, a lab CA and Talos templates |

All commands run from the **repository root** unless a step says otherwise.

> [!NOTE]
> **Hyper-V or bare metal, both supported.** The steps below build the **Hyper-V lab**: three Proxmox VMs on one Windows machine. Have **three real Proxmox machines**? Follow the same steps with the changes in [Real Proxmox machines](#-real-proxmox-machines): you skip the Hyper-V scripts, boot the installer from USB, and bring your own network.
>
> Your **workstation** (where you run Terraform) can be Windows or Linux in either case. You tell Terraform which with `host_os` in Step 4. That setting only affects the workstation, not where Proxmox runs.

---

## 📋 Step 0 · Check the plan

1. Pick a size: [multi-node](minimal-multi-node.md) (the defaults) or [single node](minimal-single-node.md) (see its page for the settings to change).
2. Compare it with what the code creates today:

   | Item | Current code |
   |---|---|
   | Proxmox VMs | 3 × 16 vCPU, 16 GB RAM; disks: 64 GB OS, 300 GB Ceph OSD, 40 GB WAL/DB |
   | Talos | 3 control planes + 3 workers, 4 vCPU / 4096 MiB / 50 GB each |
   | DNS | dnsmasq LXC, 1 core, 256 MiB, 10 GB |
   | Harbor | 4 cores, 6144 MiB, 100 GB |

3. Set the node values for your size in [`create-pve-nodes.ps1`](../scripts/hyper-v/create-pve-nodes.ps1): `$vmProcessorCount`, `$vmMemory`, `$vmOSDiskSize`, `$vmCephDiskSize` and `$vmWalDbDiskSize`. The numbers are on the [multi-node](minimal-multi-node.md) and [single-node](minimal-single-node.md) pages. Also set the host paths `$vmPath` and `$vmCephPath`.

> [!CAUTION]
> **The scripts wipe disks.** The installer wipes the disk in the answer file's `disk-list` (`sda` in the lab). Terraform's Ceph setup partitions each node's `wal_db_disk` and zaps its `osd_disk` (defaults `/dev/sdc` and `/dev/sdb`, set in `pve_nodes`). It refuses disks that are mounted or hold other partitions, but use disposable disks only.

> [!WARNING]
> **WAL/DB disk too small by default:** Terraform creates 4 GiB + 36 GiB partitions, which don't fit the default 40 GB disk (the partition table needs a little space too). Set `$vmWalDbDiskSize = 48GB` before creating the VMs.

<details>
<summary><b>Why?</b> Ceph disks, multi-node and storage tips</summary>

- Three nodes spread the load, but they all run on one Windows host, so they don't protect against a host failure. Plan to rebuild from code, not to fail over.
- The WAL/DB disk carries latency-sensitive I/O, so put it on faster storage than the OSD data. In the script, `$vmPath` holds the WAL/DB VHDX and `$vmCephPath` the OSD VHDX. Check the **physical** disks behind those paths, not just drive letters.
- Changing the script doesn't resize existing VHDX files.

</details>

## 🧰 Step 1 · Tools and network

1. Hyper-V lab only: enable **Hyper-V** and reboot if asked.
2. Install the workstation tools. On Windows (elevated PowerShell):

   ```powershell
   .\scripts\workstation\windows\setup-lab-tools.ps1
   ```

   On Linux (Debian/Ubuntu or Fedora/RHEL; run as your user, it uses `sudo`):

   ```sh
   bash scripts/workstation/linux/setup-lab-tools.sh
   ```

   Both install jq, base64, grep, Terraform, Packer, kubectl, kubens/kubectx, kubecolor, talosctl, kubeconfig-merge, **sops** and **age**. They also create your SOPS key (see the [secrets guide](secrets-sops.md)) and set up your shell profile (PowerShell profile or `~/.bashrc`). Open a new terminal afterwards.

3. Keep the default lab addresses, or change them **everywhere** (answer files, VM script, `infrastructure/main.tf`, Packer variables, Talos inputs):

   | What | Address |
   |---|---|
   | Proxmox nodes 1–3 | `192.168.100.100` – `.102` |
   | DNS / Harbor | `192.168.100.53` / `.104` |
   | Management / Argo CD VMs | `192.168.100.106` / `.107` |
   | Talos API VIP | `192.168.100.240` |
   | Talos nodes / service pool | `.210–.230` / `.200–.209` |

4. Add the lab names to your hosts file. Terraform needs `prox.lab.local` to reach node 1, and you'll use the other names later. On Windows (it asks for elevation):

   ```powershell
   .\scripts\workstation\windows\add-hosts.ps1
   ```

   On Linux or macOS (it uses `sudo`):

   ```sh
   bash scripts/workstation/linux/add-hosts.sh
   ```

   Both scripts' defaults match [`infrastructure/main.tf`](../infrastructure/main.tf). If you changed names or addresses there, change the defaults at the top of [`add-hosts.ps1`](../scripts/workstation/windows/add-hosts.ps1) or [`add-hosts.sh`](../scripts/workstation/linux/add-hosts.sh) too. They back up the hosts file to `hosts.bak` the first time, only add or replace the lab entries, and are safe to run again.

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

3. In WSL (or on a Debian-based Linux workstation), from the repo root:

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

Real machines: skip the script and [boot each machine from USB](#-real-proxmox-machines) instead, then run the check below.

```powershell
.\scripts\hyper-v\create-pve-nodes.ps1
```

The VMs start right away and install unattended. When they're up, check each node:

```sh
ssh root@192.168.100.100 "hostname; lsblk; tail -n 100 /var/log/ais-first-boot.log"
ssh root@192.168.100.101 "hostname; lsblk; tail -n 100 /var/log/ais-first-boot.log"
ssh root@192.168.100.102 "hostname; lsblk; tail -n 100 /var/log/ais-first-boot.log"
```

> [!TIP]
> **✅ Check:** no errors in the log, Proxmox on the OS disk, and the Ceph OSD and WAL/DB disks present and empty. First boot leaves the Ceph disks alone; Terraform partitions them in Step 4.

<details>
<summary><b>Why?</b> If something looks wrong</summary>

- If a node's AIS ISO is missing, the script falls back to the plain ISO. Stop and fix it instead of clicking through the graphical installer.
- After install, make sure the VM boots the installed system and doesn't restart the installer from the ISO.
- Don't form the cluster or create Ceph by hand; Terraform does that in the next step.

</details>

## 🏗️ Step 4 · Build the infrastructure

1. Review [`infrastructure/main.tf`](../infrastructure/main.tf): node order, network, storage and versions. On real machines, also set each node's `osd_disk` and `wal_db_disk` ([how](#-real-proxmox-machines)).
2. Set `host_os` to your **workstation's** OS, `"windows"` (the default) or `"linux"`:

   | `host_os` | Trusts the lab CA with | Cleans `known_hosts` on destroy with |
   |---|---|---|
   | `"windows"` | [`import-ca.ps1`](../scripts/workstation/windows/import-ca.ps1) (`certutil`, elevation prompt) | PowerShell + `ssh-keygen -R` |
   | `"linux"` | [`import-ca.sh`](../scripts/workstation/linux/import-ca.sh) (`update-ca-certificates` / `update-ca-trust`, `sudo`) | sh + `ssh-keygen -R` |

   That's all it changes. It doesn't select Hyper-V or bare metal; Terraform talks to the Proxmox nodes the same way in both.
3. Make sure `prox.lab.local` (your `proxmox_host`) resolves to node 1 (see [Step 1](#-step-1--tools-and-network), item 4), and SSH works to every node.
4. Pass the root password through an environment variable (never in a file), then apply. PowerShell:

   ```powershell
   $env:TF_VAR_proxmox_root_password = "<root password>"
   ```

   Linux shell:

   ```sh
   export TF_VAR_proxmox_root_password="<root password>"
   ```

   ```sh
   terraform -chdir=infrastructure init
   terraform -chdir=infrastructure apply
   ```

5. **Approve the prompt that trusts the new lab CA** when it appears: the elevation prompt on Windows, or the `sudo` password on Linux. On Linux, run `sudo -v` just before `apply` so it doesn't stop there.

Terraform forms the cluster, sets up Ceph, creates DNS and Harbor, builds the Talos templates (110/111), generates the lab CA and the CAPMOX token, and writes `ssl/` and `kubernetes/management-cluster/capmox/clusterctl.yaml`.

## ✅ Step 5 · Check and collect credentials

```sh
ssh root@192.168.100.100 "pvecm status; ceph -s; ceph osd tree; pvesm status"
nslookup harbor.lab.local 192.168.100.53
curl -I https://harbor.lab.local
```

> [!TIP]
> **✅ Check:** Ceph healthy, storages `k8s-storage` and `shared-fs` present, templates 110/111 present, `clusterctl.yaml` written, and Harbor and the Proxmox UI open in the browser.

To see the stored passwords (private terminal only):

```sh
terraform -chdir=infrastructure output -raw proxmox_root_password
terraform -chdir=infrastructure output -raw harbor_password
```

If the `harbor_password` output is missing, for example after an apply that stopped partway, read the Harbor password straight from the state. It is the `new_admin_password` value under `triggers_replace`:

```sh
terraform -chdir=infrastructure state show module.infra.terraform_data.set_harbor_admin_password
```

> [!CAUTION]
> This prints the password in plain text. Run it only in a private terminal, and don't paste the output into chats, tickets or logs.

**➡️ Next:** [set up SOPS secrets](secrets-sops.md), then [Guide 2: Kubernetes](Talos-K8s-setup.md).

---

## 🔩 Real Proxmox machines

Use this instead of the Hyper-V VMs when you have three physical machines. On real machines, multi-node also gives you genuine HA, because each node is its own failure domain. Every step above still applies, with these changes:

| Step | Hyper-V lab | Real machines |
|---|---|---|
| 0 · Plan | Size the VMs in `create-pve-nodes.ps1` | Each machine needs at least the per-node numbers on the [multi-node page](minimal-multi-node.md), plus **two empty disks** for Ceph |
| 1 · Tools | Windows host for the Hyper-V scripts; Terraform from Windows or Linux | Windows or Linux workstation |
| 1 · Network | `192.168.100.0/24`, gateway `.1` (the NAT the VM script creates) | Your own LAN, meeting the [requirements below](#-network-requirements); change the addresses everywhere, as Step 1 lists |
| 4 · `host_os` | Your workstation's OS | Your workstation's OS (same meaning) |
| 2 · ISOs | Answer files as they are | Set the OS disk and NIC in each answer file (below) |
| 3 · Nodes | `create-pve-nodes.ps1` | Write each ISO to USB and boot its machine (below) |
| 4 · Terraform | Default Ceph disks | Set `osd_disk` and `wal_db_disk` per node (below) |
| Cleanup | `remove-pve-nodes.ps1` | Skip it; reinstall from USB |

### 🌐 Network requirements

On Hyper-V, `create-pve-nodes.ps1` builds the network for you. On bare metal there's nothing to create: the Proxmox installer puts the `vmbr0` bridge on the NIC from the answer file, and every guest (DNS, Harbor, the kind VMs, Talos) attaches to `vmbr0`. Your LAN just has to provide:

- [ ] **One flat subnet** (one Layer 2 network) for the nodes and all guests. The Talos VIP and the MetalLB pool answer ARP, so they must be in the nodes' broadcast domain. Ceph uses the same subnet; a separate Ceph network isn't supported.
- [ ] **Free static addresses outside your DHCP range:** 3 nodes, DNS, Harbor, the management and Argo CD VMs, the Talos VIP, the Talos node range and the service pool (the lab uses `.100–.107`, `.53`, `.200–.240`).
- [ ] **Internet access** through the gateway: the nodes and guests download Ceph packages, LXC templates, Harbor and the Talos image.
- [ ] **Your workstation can reach the nodes** on SSH (22) and the Proxmox API (8006), and later the guests. A different subnet is fine if it's routed.
- [ ] **The same addresses everywhere:** answer files, [`infrastructure/main.tf`](../infrastructure/main.tf) (`subnet`, `default_gateway`, `nameservers`, `pve_nodes`, the service IPs), the Packer variables, the Talos inputs and the `add-hosts` defaults. Replace the lab's `nameservers` with your own upstream DNS.

**1. Find each machine's disks and NIC.** Boot each machine from any live Linux USB stick and note the OS disk, the two Ceph disks and the NIC's MAC address:

```sh
lsblk -d -o NAME,SIZE,MODEL,SERIAL
ip -br link
```

**2. Edit each answer file** (`pve-ais/pve-node-<N>.toml`):

```toml
[network]
filter.ID_NET_NAME_MAC = "*a1b2c3d4e5f6"   # this machine's NIC MAC, no colons (replaces the hv_netvsc line)

[disk-setup]
disk-list = ["nvme0n1"]                   # this machine's OS disk only, never a Ceph disk
```

Then build the ISOs as in Step 2.

**3. Write each ISO to its own USB stick** and boot the matching machine from it (node 1's ISO on machine 1, and so on). On Windows, use Rufus in **DD image** mode or balenaEtcher. On Linux, find the stick with `lsblk` first, because `dd` overwrites whatever you point it at:

```sh
sudo dd if=pve-ais-image/pve-node-1_9.1-1.iso of=/dev/sdX bs=4M conv=fsync status=progress
```

Remove the stick after the install so the machine boots Proxmox, then run the check in Step 3.

**4. Set the Ceph disks per node** in [`infrastructure/main.tf`](../infrastructure/main.tf). Use stable `/dev/disk/by-id/` paths, because names like `sdb` or `nvme1n1` can change between boots. List them on each node:

```sh
ssh root@192.168.1.11 "ls -l /dev/disk/by-id/ | grep -v part"
```

```hcl
pve_nodes = [
  { name = "pve-node-1", ip = "192.168.1.11", osd_disk = "/dev/disk/by-id/nvme-Samsung_SSD_980_1TB_S1", wal_db_disk = "/dev/disk/by-id/nvme-Samsung_SSD_980_250GB_S2" },
  { name = "pve-node-2", ip = "192.168.1.12", osd_disk = "/dev/disk/by-id/nvme-...", wal_db_disk = "/dev/disk/by-id/nvme-..." },
  { name = "pve-node-3", ip = "192.168.1.13", osd_disk = "/dev/disk/by-id/nvme-...", wal_db_disk = "/dev/disk/by-id/nvme-..." },
]
```

The WAL/DB disk needs room for `ceph_wal_partition_size` + `ceph_db_partition_size` (40 GiB by default); use your fastest disk for it.

> [!CAUTION]
> **Both Ceph disks must be empty.** Terraform zaps `osd_disk` and repartitions `wal_db_disk`. It stops if either has mounted filesystems or partitions it didn't create, so it won't wipe your OS disk or a data disk by mistake. If a disk holds old data you really want to discard, wipe it yourself first, after checking it's the right one: `ssh root@192.168.1.11 "wipefs -a /dev/disk/by-id/<disk>"`.

**5. Run Step 4 and Step 5** as written. Set `host_os` to your **workstation's** OS, exactly as in the Hyper-V lab; there is no bare-metal value.

---

<details>
<summary><b>♻️ Recovery and cleanup</b></summary>

- Destroying infrastructure destroys the Ceph data, so copy off anything you want to keep from the guests first.
- Set the passwords Terraform needs:

  ```powershell
  $env:TF_VAR_proxmox_root_password = "<root password>"
  $env:ARGOCD_AUTH_PASSWORD="$(kubectl -n argocd get secret argocd-initial-admin-secret --context kind-argocd -o jsonpath="{.data.password}" | base64 -d)"
  ```

  Linux shell:

  ```sh
  export TF_VAR_proxmox_root_password="<root password>"
  export ARGOCD_AUTH_PASSWORD="$(kubectl -n argocd get secret argocd-initial-admin-secret --context kind-argocd -o jsonpath='{.data.password}' | base64 -d)"
  ```

- Destroy every root in reverse order (ecosystem → Talos → Argo CD → management → infrastructure), from the repo root, while the nodes are still reachable:

  ```sh
  terraform -chdir=kubernetes/talos-ecoysytem destroy -auto-approve
  terraform -chdir=kubernetes/talos-cluster destroy -auto-approve
  terraform -chdir=kubernetes/argocd-cluster/terraform destroy -auto-approve
  terraform -chdir=kubernetes/management-cluster/terraform destroy -auto-approve
  terraform -chdir=infrastructure destroy -auto-approve
  ```

  `-auto-approve` skips the confirmation prompt, so be sure you're in the right checkout before you start.
- Hyper-V lab only: to remove the Proxmox VMs, preview first:

  ```powershell
  .\scripts\hyper-v\remove-pve-nodes.ps1
  ```

  It deletes the VMs and disks only. It doesn't update Terraform state or remove the networking, so don't use it as a state reset.

</details>
