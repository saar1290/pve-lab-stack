<div align="center">

[⬅️ Overview](../README.md) &nbsp;·&nbsp; [Guide 1: Proxmox](PVE-setup.md) &nbsp;·&nbsp; [Secrets](secrets-sops.md) &nbsp;·&nbsp; **Guide 2 of 2: Kubernetes**

# ☸️ Management, Argo CD and Talos

</div>

| ⏱️ Takes | 🧰 You run | 🏁 You end with |
|---|---|---|
| ~1–2 hours | A terminal on the same workstation as Guide 1 (Windows or Linux) | Two kind clusters (management + Argo CD) and a Talos cluster with MetalLB, cert-manager, NGINX Gateway Fabric and Proxmox CSI |

> [!IMPORTANT]
> **Before you start:** [Guide 1](PVE-setup.md) is done and healthy, and your SOPS key exists ([secrets guide](secrets-sops.md), Step 1). Each stage reads the Terraform state of the stages before it, so keep using the **same checkout**.

Every code block starts from the **repository root**. Where a step differs, there's a PowerShell block for Windows and a shell block for Linux. Everything else, including Packer and Terraform, is the same on both, and the same whether Proxmox runs on Hyper-V or bare metal.

---

# 🅰️ Part A · Management and Argo CD

## 🔧 A1 · Prepare the inputs

1. **Packer variables.** Review both `variables.pkrvars.hcl` files in [`managment-cluster`](../kubernetes/packer/managment-cluster) and [`argocd-cluster`](../kubernetes/packer/argocd-cluster) (the `managment` spelling is the real path). Check node, storage, IPs, DNS, SSH key paths and `packer_host_ip`. VM IDs 102 and 104 must be free.
2. **Packer credentials.** Copy [`template-credentials.pkr.hcl`](../kubernetes/packer/template-credentials.pkr.hcl) to `kubernetes/packer/credentials.pkr.hcl` and set the Proxmox API URL, user and password. The file is git-ignored.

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

On Windows:

```powershell
cd kubernetes\packer\managment-cluster
packer init .
packer build -var-file .\variables.pkrvars.hcl -var-file ..\credentials.pkr.hcl .
cd ..\..\..
terraform -chdir=kubernetes/management-cluster/terraform init
terraform -chdir=kubernetes/management-cluster/terraform apply
```

On Linux:

```sh
cd kubernetes/packer/managment-cluster
packer init .
packer build -var-file ./variables.pkrvars.hcl -var-file ../credentials.pkr.hcl .
cd ../../..
terraform -chdir=kubernetes/management-cluster/terraform init
terraform -chdir=kubernetes/management-cluster/terraform apply
```

Packer builds template 102 with kind, Cluster API, CAPMOX and the Talos providers, and saves `~/.kube/management-cluster.yaml`. The Argo CD build needs that exact file name.

Connect to it. On Windows:

```powershell
New-Item -ItemType File -Path ~\.kube\config.yaml -Force
ssh ubuntu@management.lab.local 'kind get kubeconfig --name management' > ~\.kube\kind-management.yaml
kubeconfig-merge.exe --kubeconfig C:\Users\$env:USERNAME\.kube\config.yaml --file C:\Users\$env:USERNAME\.kube\kind-management.yaml --override
kubectl --context kind-management get pods -A
```

On Linux:

```sh
mkdir -p ~/.kube && : > ~/.kube/config.yaml
ssh ubuntu@management.lab.local 'kind get kubeconfig --name management' > ~/.kube/kind-management.yaml
kubeconfig-merge --kubeconfig ~/.kube/config.yaml --file ~/.kube/kind-management.yaml --override
kubectl --context kind-management get pods -A
```

> [!WARNING]
> The first line **empties** an existing `~/.kube/config.yaml`. Back it up first if you already use it.

> [!TIP]
> **✅ Check:** the node is Ready and the CAPI, CAPMOX and Talos provider pods are running. If the build stalls, look at the VM console and `/var/log/install-kind-management.log`.

## 🔁 A4 · Build the Argo CD cluster

On Windows:

```powershell
cd kubernetes\packer\argocd-cluster
packer init .
packer build -var-file .\variables.pkrvars.hcl -var-file ..\credentials.pkr.hcl .
cd ..\..\..
terraform -chdir=kubernetes/argocd-cluster/terraform init
terraform -chdir=kubernetes/argocd-cluster/terraform apply
```

On Linux:

```sh
cd kubernetes/packer/argocd-cluster
packer init .
packer build -var-file ./variables.pkrvars.hcl -var-file ../credentials.pkr.hcl .
cd ../../..
terraform -chdir=kubernetes/argocd-cluster/terraform init
terraform -chdir=kubernetes/argocd-cluster/terraform apply
```

The build installs kind, cert-manager, Gateway API, NGINX Gateway Fabric and Argo CD with the **SOPS plugin**, adds the GitHub App, and registers `management-cluster`.

Connect to it. On Windows:

```powershell
ssh ubuntu@argocd.lab.local 'kind get kubeconfig --name argocd' > ~\.kube\kind-argocd.yaml
kubeconfig-merge.exe --kubeconfig C:\Users\$env:USERNAME\.kube\config.yaml --file C:\Users\$env:USERNAME\.kube\kind-argocd.yaml --override
```

On Linux:

```sh
ssh ubuntu@argocd.lab.local 'kind get kubeconfig --name argocd' > ~/.kube/kind-argocd.yaml
kubeconfig-merge --kubeconfig ~/.kube/config.yaml --file ~/.kube/kind-argocd.yaml --override
```

Give Argo CD your SOPS key ([details](secrets-sops.md#-step-2--give-argo-cd-the-key)). On Windows:

```powershell
kubectl --context kind-argocd -n argocd create secret generic sops-age-key --from-file=keys.txt=$env:APPDATA/sops/age/keys.txt
kubectl --context kind-argocd -n argocd rollout restart deployment argocd-repo-server
```

On Linux:

```sh
kubectl --context kind-argocd -n argocd create secret generic sops-age-key --from-file=keys.txt=$HOME/.config/sops/age/keys.txt
kubectl --context kind-argocd -n argocd rollout restart deployment argocd-repo-server
```

Get the admin password, and put it where Terraform looks for it. On Windows:

```powershell
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" --context kind-argocd | base64 -d
$env:ARGOCD_AUTH_PASSWORD="$(kubectl -n argocd get secret argocd-initial-admin-secret --context kind-argocd -o jsonpath="{.data.password}" | base64 -d)"
```

On Linux:

```sh
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' --context kind-argocd | base64 -d
export ARGOCD_AUTH_PASSWORD="$(kubectl -n argocd get secret argocd-initial-admin-secret --context kind-argocd -o jsonpath='{.data.password}' | base64 -d)"
```

> [!TIP]
> **✅ Check:** log in at `https://argocd.lab.local` as `admin`. Under *Settings*, the **repository** shows *Successful* and the **cluster** `management-cluster` is listed. If not, see `/var/log/install-kind-argocd.log` on the VM.

---

# 🅱️ Part B · Talos and ecosystem

## 🦾 B1 · Create the Talos cluster

Review [`kubernetes/talos-cluster/main.tf`](../kubernetes/talos-cluster/main.tf): `github_username`, versions, VIP, template IDs, sizes, and your `sops_age_public_key`.

```sh
terraform -chdir=kubernetes/talos-cluster init
terraform -chdir=kubernetes/talos-cluster apply
```

This writes `cluster-bundle.yaml` (with placeholders), `.sops.yaml` and the encrypted `talos-lab.enc.yaml`, and creates the Argo CD app. **Push them** so Argo CD can see them:

```sh
git add .sops.yaml kubernetes/gitops
git commit -m "Talos cluster bundle and encrypted secrets"
git push
```

Watch it come up (it takes a while):

```sh
kubectl --context kind-argocd -n argocd get applications
kubectl --context kind-management -n talos-system get clusters,machines
```

## 🔌 B2 · Connect to Talos

When the cluster exists. On Windows:

```powershell
ssh ubuntu@management.lab.local 'clusterctl get kubeconfig -n talos-system --kubeconfig .kube/config talos-lab' > ~/.kube/talos-lab.yaml
kubeconfig-merge.exe --kubeconfig C:\Users\$env:USERNAME\.kube\config.yaml --file C:\Users\$env:USERNAME\.kube\talos-lab.yaml --override
ssh ubuntu@management.lab.local kubectl get secret --kubeconfig .kube/config -n talos-system talos-lab-talosconfig -o json | jq -r '.data.talosconfig' | base64 -d > ~\.talos\talosconfig
kubectl --context talos-lab get nodes
```

On Linux:

```sh
mkdir -p ~/.talos
ssh ubuntu@management.lab.local 'clusterctl get kubeconfig -n talos-system --kubeconfig .kube/config talos-lab' > ~/.kube/talos-lab.yaml
kubeconfig-merge --kubeconfig ~/.kube/config.yaml --file ~/.kube/talos-lab.yaml --override
ssh ubuntu@management.lab.local kubectl get secret --kubeconfig .kube/config -n talos-system talos-lab-talosconfig -o json | jq -r '.data.talosconfig' | base64 -d > ~/.talos/talosconfig
kubectl --context talos-lab get nodes
```

On Windows, create the `~\.talos` folder first if it doesn't exist. Both setup scripts point `TALOSCONFIG` at `~/.talos/talosconfig`, so `talosctl` finds it without extra flags.

> [!TIP]
> **✅ Check:** all nodes Ready and `kube-system` pods running.

## 🌱 B3 · Deploy the ecosystem

> [!WARNING]
> **Known gaps:** fix these before this step.
> - The ecosystem's Proxmox provider looks up a `proxmox_ssh_private_key` output that the infrastructure stage doesn't export.
> - The Argo CD provider has `password = ""` set explicitly. Check that your provider version still uses `ARGOCD_AUTH_PASSWORD`.

Review [`kubernetes/talos-ecoysytem/main.tf`](../kubernetes/talos-ecoysytem/main.tf), then:

```sh
terraform -chdir=kubernetes/talos-ecoysytem init
terraform -chdir=kubernetes/talos-ecoysytem apply
git add kubernetes/gitops
git commit -m "Ecosystem manifests and encrypted cert-manager key"
git push
```

This registers Talos in Argo CD and deploys MetalLB, cert-manager (its CA key via SOPS), NGINX Gateway Fabric and Proxmox CSI.

> [!TIP]
> **✅ Check:**
> ```sh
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
- `kubeconfig-merge --override` replaces a context with the same name.
- The management kubeconfig built into the Argo CD VM must reach the management API **from that VM**, not just from Windows.
- In Windows PowerShell 5.1, `>` may write files as UTF-16. If `kubeconfig-merge` can't read a file, run the commands in PowerShell 7.

</details>

<details>
<summary><b>♻️ Teardown</b></summary>

Destroy in reverse order: ecosystem → Talos → Argo CD → management → infrastructure. The passwords to set and the exact commands are under *Recovery and cleanup* at the end of the [Proxmox guide](PVE-setup.md).

</details>
