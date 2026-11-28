<div align="center">

[⬅️ Overview](../README.md) &nbsp;·&nbsp; [Guide 1: Proxmox](PVE-setup.md) &nbsp;·&nbsp; [Secrets](secrets-sops.md) &nbsp;·&nbsp; **Guide 2 of 2: Kubernetes**

# ☸️ Management, Argo CD and Talos

</div>

| ⏱️ Takes | 🧰 You run | 🏁 You end with |
|---|---|---|
| ~1–2 hours | PowerShell on the same Windows host | Two kind clusters (management + Argo CD) and a Talos cluster with MetalLB, cert-manager, NGINX Gateway Fabric and Proxmox CSI |

> [!IMPORTANT]
> **Before you start:** [Guide 1](PVE-setup.md) is done and healthy, and your SOPS key exists ([secrets guide](secrets-sops.md), Step 1). Each stage reads the Terraform state of the stages before it, so keep using the **same checkout**.

Set these once per PowerShell session, from the repo root:

```powershell
$Repo       = (Get-Location).Path
$KubeDir    = "$env:USERPROFILE\.kube"
$MainConfig = "$KubeDir\config.yaml"

# Fetches a kubeconfig over SSH and merges it into $MainConfig (context name = $Name)
function Import-LabKubeconfig {
    param($Name, $SshHost, $Command)
    $config = ssh "ubuntu@$SshHost" $Command
    if ($LASTEXITCODE -ne 0 -or -not $config) { throw "Could not get the kubeconfig for $Name" }
    [IO.File]::WriteAllText("$KubeDir\$Name.yaml", ($config -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
    kubeconfig-merge.exe --kubeconfig $MainConfig --file "$KubeDir\$Name.yaml" --override
    if ($LASTEXITCODE -ne 0) { throw "Merging the kubeconfig for $Name failed" }
}
```

---

# 🅰️ Part A · Management and Argo CD

## 🔧 A1 · Prepare the inputs

1. **Packer variables.** Review both `variables.pkrvars.hcl` files in [`managment-cluster`](../kubernetes/packer/managment-cluster) and [`argocd-cluster`](../kubernetes/packer/argocd-cluster) (the `managment` spelling is the real path). Check node, storage, IPs, DNS, SSH key paths and `packer_host_ip`. VM IDs 102 and 104 must be free.
2. **Packer credentials.** Copy [`template-credentials.pkr.hcl`](../kubernetes/packer/template-credentials.pkr.hcl) to `kubernetes/packer/credentials.pkr.hcl` and set the Proxmox API URL, user and password. The file is git-ignored.
3. **kube folder.**

   ```powershell
   New-Item -ItemType Directory -Force $KubeDir | Out-Null
   if (-not (Test-Path $MainConfig)) {
       [IO.File]::WriteAllText($MainConfig, "apiVersion: v1`nkind: Config`n", [Text.UTF8Encoding]::new($false))
   }
   ```

<details>
<summary><b>Why?</b> Packer details</summary>

- `packer_host_ip` must be reachable from the installer VM on TCP 8336; Packer serves cloud-init from there.
- The management variables also contain an API URL. Keep it consistent with `credentials.pkr.hcl`.
- The build embeds the CA and credentials in cloud-init served over HTTP. Use only your isolated lab network.

</details>

## 🐙 A2 · Create the GitHub App

Argo CD reads your fork through a GitHub App, even if the repo is public.

1. **Create it:** GitHub → *Settings → Developer settings → GitHub Apps → New GitHub App*. Permission: **Contents: read-only**. Webhooks can be off. ([GitHub guide](https://docs.github.com/en/apps/creating-github-apps/registering-a-github-app/registering-a-github-app))
2. **Install it** on your account for the `pve-lab-stack` repo. Note the **App ID** and the **installation ID**; they're different numbers. ([how to find them](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/generating-an-installation-access-token-for-a-github-app))
3. **Generate a private key** and save it as `ssl/github-app-private-key.pem`.
4. **Fill in** `github_user`, `github_app_id` and `github_installation_id` in the [Argo CD Packer variables](../kubernetes/packer/argocd-cluster/variables.pkrvars.hcl).

> [!NOTE]
> The repo URL is built as `https://github.com/<github_user>/pve-lab-stack`, so your fork must have that name. `github_username` in the Talos stage must be the same account.

## 🏢 A3 · Build the management cluster

```powershell
Set-Location "$Repo\kubernetes\packer\managment-cluster"
packer init .
packer build -var-file=variables.pkrvars.hcl -var-file=..\credentials.pkr.hcl .

Set-Location "$Repo\kubernetes\management-cluster\terraform"
terraform init
terraform apply
```

Packer builds template 102 with kind, Cluster API, CAPMOX and the Talos providers, and saves `~\.kube\management-cluster.yaml`. The Argo CD build needs that exact file name.

Connect to it:

```powershell
Import-LabKubeconfig -Name kind-management -SshHost management.lab.local -Command 'kind get kubeconfig --name management'
kubectl --context kind-management get pods -A
```

> [!TIP]
> **✅ Check:** the node is Ready and the CAPI, CAPMOX and Talos provider pods are running. If the build stalls, look at the VM console and `/var/log/install-kind-management.log`.

## 🔁 A4 · Build the Argo CD cluster

```powershell
Set-Location "$Repo\kubernetes\packer\argocd-cluster"
packer init .
packer build -var-file=variables.pkrvars.hcl -var-file=..\credentials.pkr.hcl .

Set-Location "$Repo\kubernetes\argocd-cluster\terraform"
terraform init
terraform apply
```

The build installs kind, cert-manager, Gateway API, NGINX Gateway Fabric and Argo CD with the **SOPS plugin**, adds the GitHub App, and registers `management-cluster`.

Connect, then give Argo CD your SOPS key:

```powershell
Import-LabKubeconfig -Name kind-argocd -SshHost argocd.lab.local -Command 'kind get kubeconfig --name argocd'

kubectl --context kind-argocd -n argocd create secret generic sops-age-key `
  --from-file=keys.txt="$env:APPDATA\sops\age\keys.txt"
kubectl --context kind-argocd -n argocd rollout restart deployment argocd-repo-server
```

Get the admin password into your session (it isn't printed):

```powershell
$encoded = kubectl --context kind-argocd -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}'
$env:ARGOCD_AUTH_PASSWORD = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encoded))
```

> [!TIP]
> **✅ Check:** log in at `https://argocd.lab.local` as `admin`. Under *Settings*, the **repository** shows *Successful* and the **cluster** `management-cluster` is listed. If not, see `/var/log/install-kind-argocd.log` on the VM.

---

# 🅱️ Part B · Talos and ecosystem

## 🦾 B1 · Create the Talos cluster

Review [`kubernetes/talos-cluster/main.tf`](../kubernetes/talos-cluster/main.tf): `github_username`, versions, VIP, template IDs, sizes, and your `sops_age_public_key`.

```powershell
Set-Location "$Repo\kubernetes\talos-cluster"
terraform init
terraform apply
```

This writes `cluster-bundle.yaml` (with placeholders), `.sops.yaml` and the encrypted `talos-lab.enc.yaml`, and creates the Argo CD app. **Push them** so Argo CD can see them:

```powershell
Set-Location $Repo
git add .sops.yaml kubernetes/gitops
git commit -m "Talos cluster bundle and encrypted secrets"
git push
```

Watch it come up (it takes a while):

```powershell
kubectl --context kind-argocd -n argocd get applications
kubectl --context kind-management -n talos-system get clusters,machines
```

## 🔌 B2 · Connect to Talos

When the cluster exists:

```powershell
Import-LabKubeconfig -Name talos-lab -SshHost management.lab.local `
  -Command 'clusterctl get kubeconfig -n talos-system --kubeconfig .kube/config talos-lab'

$encoded = ssh ubuntu@management.lab.local 'kubectl get secret --kubeconfig .kube/config -n talos-system talos-lab-talosconfig -o jsonpath="{.data.talosconfig}"'
New-Item -ItemType Directory -Force "$env:USERPROFILE\.talos" | Out-Null
[IO.File]::WriteAllBytes("$env:USERPROFILE\.talos\talosconfig", [Convert]::FromBase64String(($encoded -join '')))

kubectl --context talos-lab get nodes
```

`setup-lab-tools.ps1` already points `TALOSCONFIG` at `~\.talos\talosconfig`. Back up an existing file first, because this overwrites it.

> [!TIP]
> **✅ Check:** all nodes Ready and `kube-system` pods running.

## 🌱 B3 · Deploy the ecosystem

> [!WARNING]
> **Known gaps:** fix these before this step.
> - The ecosystem's Proxmox provider looks up a `proxmox_ssh_private_key` output that the infrastructure stage doesn't export.
> - The Argo CD provider has `password = ""` set explicitly. Check that your provider version still uses `ARGOCD_AUTH_PASSWORD`.

Review [`kubernetes/talos-ecoysytem/main.tf`](../kubernetes/talos-ecoysytem/main.tf), then:

```powershell
Set-Location "$Repo\kubernetes\talos-ecoysytem"
terraform init
terraform apply

Set-Location $Repo
git add kubernetes/gitops
git commit -m "Ecosystem manifests and encrypted cert-manager key"
git push
```

This registers Talos in Argo CD and deploys MetalLB, cert-manager (its CA key via SOPS), NGINX Gateway Fabric and Proxmox CSI.

> [!TIP]
> **✅ Check:**
> ```powershell
> kubectl --context kind-argocd -n argocd get applications
> kubectl --context talos-lab get pods -A
> kubectl --context talos-lab get storageclass
> kubectl --context talos-lab get gateway,httproute -A
> ```
> Every app should be *Synced* and *Healthy*.

🎉 **Done.** Your lab is running.

---

<details>
<summary><b>📝 Notes and limits</b></summary>

- Terraform also renders a CoreDNS patch, but only writes the file; it doesn't apply it.
- Vault and an HAProxy LXC aren't part of this lab. Secrets use [SOPS](secrets-sops.md).
- `kubeconfig-merge --override` replaces a context with the same name. Back up existing kubeconfigs first.
- The management kubeconfig built into the Argo CD VM must reach the management API **from that VM**, not just from Windows.
- The raw handoff commands are also in [`post-provisioning-commands.yml`](post-provisioning-commands.yml).

</details>

<details>
<summary><b>♻️ Teardown</b></summary>

Destroy in reverse order, reading every plan: ecosystem → Talos → Argo CD → management, while the management and Proxmox APIs are still reachable. Then continue with the [Proxmox cleanup](PVE-setup.md).

</details>
