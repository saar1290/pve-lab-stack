# 1. Proxmox and infrastructure setup

Start at the [repository overview](../README.md). This guide uses Windows
PowerShell on the Hyper-V host and the automated Proxmox installer. Commands
assume the current directory is the `pve-lab-stack` repository root unless
otherwise stated. An administrator session is needed for Hyper-V, the hosts
file and the Windows certificate store.

## 1. Choose a topology and check capacity

Use the [single-node](minimal-single-node.md) or [HA](minimal-ha.md) tables
as planning references. **They are not a guarantee that the current defaults
implement either tier.**

| Setting | Current code | Capacity reference |
|---|---|---|
| Hyper-V PVE nodes | 3, 16 vCPU and 16 GB RAM each; 250 GB OS, 200 GB OSD and 40 GB WAL/DB disks | HA: 3 nodes, at least 24 GB RAM and 300 GB OSD each |
| Talos | 3 control planes and 3 workers, each 4 vCPU, 4096 MiB RAM and 50 GB disk | See the selected tier's guest table |
| DNS | dnsmasq LXC, 1 core, 256 MiB and 10 GB disk | Reference tables say BIND |
| Harbor | 4 cores, 6144 MiB and 100 GB disk | See the selected tier's guest table |

Current Ceph code fixes the pool at size 3 / min_size 2 and initializes Ceph
with those values. Although `pve_nodes` accepts one node, **the single-node
Ceph tier is not implemented by those defaults**. Do not select one node and
expect the single-node reference to work without a tested configuration
change. Three Proxmox nodes and three Talos control planes do not alone prove
HA: capacity, placement and failure recovery must also be tested.

Before creating VMs, review the actual disk and memory requirements, physical
capacity and host paths in
[`create-pve-nodes.ps1`](../scripts/proxmox/infra/create-pve-nodes.ps1).
Changes to that script do not automatically resize existing VHDX files.

For Ceph BlueStore, the separate WAL (write-ahead log) and DB devices carry
latency-sensitive journal and metadata I/O. In this lab the WAL/DB VHDX is
placed on faster NVMe-backed storage and the OSD data VHDX on SSD-backed
storage. This is a hardware example, not a requirement to use the same
devices: choose storage suited to your workload, and preferably use a faster,
low-latency device for WAL/DB than for OSD data. In
`create-pve-nodes.ps1`, `$vmPath` holds the WAL/DB VHDX and `$vmCephPath`
holds the OSD VHDX; verify their **physical backing devices**, not just the
drive letters. Capacity, endurance and performance depend on the host disks
and virtualization layer.

> **Disk safety:** first boot assumes `/dev/sda` is the installer disk,
> `/dev/sdb` is the Ceph data disk and `/dev/sdc` is the dedicated WAL/DB
> disk. It can wipe `/dev/sdc`; Ceph setup can zap `/dev/sdb`. Use only
> disposable lab disks and verify the device mapping before allowing these
> scripts to run. The VM creation script starts the VMs immediately, so check
> the VM disk configuration and installer assumptions before running it;
> do not point it at VMs or disks containing data. The first-boot script
> requests 4 GiB + 40 GiB on a default
> 40 GB disk; this cannot fit. Infrastructure also requests 4 GiB + 36 GiB,
> leaving no room for partition alignment. Increase the WAL/DB disk or
> adjust **both** partitioning paths to leave room for GPT/alignment before
> building the ISOs. Inspect the resulting partitions before applying Ceph.

## 2. Prepare Windows, networking and tools

1. Enable Hyper-V, reboot if required, and ensure hardware virtualization is
   available. The VM creation script enables nested virtualization and MAC
   spoofing.
2. From an elevated PowerShell at the repository root, optionally run the
   existing tool installer after reviewing it:

   ```powershell
   .\scripts\services\setup-lab-tools.ps1
   ```

   It installs or updates workstation software and changes the PowerShell
   profile and user environment. Open a new terminal afterward. Verify
   `terraform`, `packer`, `ssh`, `kubectl`, `talosctl` and
   `kubeconfig-merge.exe` are available. The services installer includes
   kubeconfig-merge but does not install Packer; install Packer separately
   using your approved method if needed.
3. Review the network settings and existing Hyper-V/Windows networking before
   running the VM script. It creates the **internal** `Proxmox-Lab` switch,
   host address `192.168.100.1/24`, NAT, port proxies and a firewall rule.
   An incompatible existing NetNat prevents the script from creating the
   lab NAT. It does not create an external switch.
4. Reserve non-conflicting addresses. Defaults include:

   | Purpose | Default |
   |---|---|
   | PVE nodes 1-3 | `192.168.100.100`-`102` |
   | dnsmasq / Harbor | `192.168.100.53` / `192.168.100.104` |
   | Management / Argo CD VMs | `192.168.100.106` / `192.168.100.107` |
   | Talos API VIP | `192.168.100.240` |
   | Talos node allocation / service pool | `192.168.100.210-230` / `192.168.100.200-209` |

   Keep answer files, VM script, infrastructure, Packer variables and Talos
   inputs consistent if changing the network. The VM script's Harbor port
   forward targets `192.168.100.50`, **not** the infrastructure default
   `.104`; correct it if LAN access through that forward is required.

## 3. Prepare the automated installer

1. Generate an SSH key if needed:

   ```powershell
   ssh-keygen -t ed25519
   ```

   The defaults use `~\.ssh\id_ed25519` and its `.pub` file. Install the same
   public key in each node's answer file. Keep the private key private.
2. Prepare `pve-ais/pve-node-1.toml` through `pve-node-3.toml` from
   [`pve-template.toml`](../pve-ais/pve-template.toml), if not already present.
   Set each FQDN, unique IP/CIDR, gateway, DNS, root password, timezone and
   SSH public key. The names and IPs must match the ordered `pve_nodes` in
   [`infrastructure/main.tf`](../infrastructure/main.tf); node 1 is the
   bootstrap node. These local answer files contain credentials.
3. Review [`generate-ais-image.sh`](../scripts/proxmox/infra/generate-ais-image.sh)
   and [`ais-first-on-boot.sh`](../scripts/proxmox/infra/ais-first-on-boot.sh).
   The generator changes apt repositories and installs packages on the Linux
   environment in which it runs. From the repository root in an appropriate
   Debian-compatible WSL/Linux environment, run:

   ```bash
   bash scripts/proxmox/infra/generate-ais-image.sh 9.1-1
   ```

   It downloads and checksum-checks the OEM ISO and creates one AIS ISO per
   answer file in `pve-ais-image/`. Regenerate after changing an answer file
   or first-boot script. Confirm the ISOs are visible to Windows. The VM
   script chooses the lexicographically last matching per-node ISO, not
   necessarily `$proxmoxVersion`; remove ambiguity before proceeding.

## 4. Create and check the Proxmox nodes

From an elevated PowerShell at the repository root:

```powershell
.\scripts\proxmox\infra\create-pve-nodes.ps1
```

The script creates and starts the configured VMs. It falls back to an OEM ISO
if a node's AIS ISO is missing; stop and correct this rather than following a
graphical installer. The automated installer writes to the selected disk.
After installation, ensure subsequent boots use the installed OS rather than
restarting the unattended installer from the attached ISO.

After installation and any reboot, check SSH and the entire first-boot log on
each node, using the addresses from your answer files:

```powershell
ssh root@192.168.100.100 "hostname; lsblk; tail -n 100 /var/log/ais-first-boot.log"
ssh root@192.168.100.101 "hostname; lsblk; tail -n 100 /var/log/ais-first-boot.log"
ssh root@192.168.100.102 "hostname; lsblk; tail -n 100 /var/log/ais-first-boot.log"
```

Check for errors, correct disk identities and usable WAL/DB partitions. The
partition-complete log line does not prove the script succeeded. If anything
is wrong, stop and investigate before applying infrastructure; do not manually
form the PVE cluster or create Ceph resources alongside Terraform.

## 5. Configure and apply infrastructure

1. Review [`infrastructure/main.tf`](../infrastructure/main.tf), including
   the ordered node/IP pairs, network, storage, versions and credentials.
   Supply the root password to the root variable
   `proxmox_root_password` through `TF_VAR_proxmox_root_password` in the
   Terraform process environment, using your approved secret-handling process.
   Do not commit the password. The provider uses the root API password
   **and** the SSH key.
2. Before the first apply, ensure `prox.lab.local` (or your configured
   `proxmox_host`) resolves to the bootstrap node on the workstation. The
   provider needs this name before Terraform's hosts-file provisioner can
   complete. Verify SSH to every node and connectivity to the Proxmox API.
3. From an elevated PowerShell:

   ```powershell
   Set-Location .\infrastructure
   terraform init
   terraform validate
   terraform plan
   terraform apply
   ```

   Review the plan before approval. Terraform forms the cluster, configures
   Ceph, creates DNS/Harbor and Talos templates, generates a CA and CAPMOX
   token, and writes local CA and clusterctl files. Approve the Windows CA
   import prompt and verify it completed; the import runs in a separate
   elevated process. State and outputs contain secrets; protect them.
4. **Post-provisioning checks:** from the Windows host, confirm the cluster,
   Ceph and storage are healthy; use the actual node address if different.

   ```powershell
   ssh root@192.168.100.100 "pvecm status; ceph -s; ceph osd tree; pvesm status"
   Test-NetConnection harbor.lab.local -Port 443
   Test-NetConnection dns.lab.local -Port 53
   ```

   Port 53 here tests TCP only. Also check DNS resolution using the lab DNS
   server, Harbor's HTTPS endpoint and the PVE UI. Verify `k8s-storage`,
   `shared-fs`, Talos templates 110/111 and the generated CA and
   `kubernetes/management-cluster/capmox/clusterctl.yaml` exist. Do not
   proceed on unhealthy Ceph, DNS or Harbor.

### Retrieve stored credentials

After a successful apply has saved the outputs, run from `infrastructure/`:

```powershell
terraform output -raw proxmox_root_password; Write-Host ""
terraform output -raw harbor_password; Write-Host ""
```

These commands explicitly reveal the sensitive values from state. Run them
only in a private terminal; do not share the output or save it in logs.
`terraform state show` displays resource attributes and redacts sensitive
values; use `terraform output` for these root outputs.

Continue with [management, Argo CD and Talos setup](Talos-K8s-setup.md).

## Recovery and cleanup

Take protected backups of state, CA material and important data first.
Destroying infrastructure can destroy Ceph data and uses SSH provisioners;
work backward through dependent stages while nodes are reachable, and inspect
every plan. To remove the Hyper-V VMs separately, review
[`remove-pve-nodes.ps1`](../scripts/proxmox/infra/remove-pve-nodes.ps1) and
run `.\scripts\proxmox\infra\remove-pve-nodes.ps1 -WhatIf` first. Actual
removal deletes the selected VMs and disks but does not reconcile Terraform
state or remove networking. Never use it as an automatic state reset.
