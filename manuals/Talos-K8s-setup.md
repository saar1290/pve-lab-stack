# 2. Management, Argo CD and Talos setup

Complete the [Proxmox and infrastructure guide](PVE-setup.md) first. Run the
commands below in PowerShell on the same Windows host, using the same checkout
and local state. Set `$Repo` to the absolute repository path once:

```powershell
$Repo = (Get-Location).Path  # Run from pve-lab-stack
```

Terraform stages read the local infrastructure state; the ecosystem also reads
the Talos stage state. Preserve these files and the generated CA across runs.
Never apply a stage against an unrelated or missing state.

## Before starting: GitOps and credential stop points

The code generates manifests locally but Argo CD reads `HEAD` from
`https://github.com/<github_username>/pve-lab-stack`, not the local checkout.
The repository is also the GitOps source, so do not simply ignore the whole
`kubernetes/gitops/` directory: Argo CD needs its non-secret manifests.

### What must not be pushed

| Path or data | Why |
|---|---|
| `infrastructure/main.tf` | Currently tracked with a literal Proxmox root password. Remove the credential from the configuration through a tested secret-input change before committing a replacement; ignoring the tracked source file would not fix this. |
| `kubernetes/packer/credentials.pkr.hcl` | Currently tracked and contains a Proxmox password. Keep the local file out of Git after removing it from tracking; new users can create it from the placeholder template. |
| `kubernetes/gitops/talos-lab/cluster-bundle.yaml` | Currently tracked; Terraform renders the Harbor admin password into control-plane and worker configuration. Argo CD needs the cluster definition, so provide it through a tested secret-safe GitOps design rather than merely deleting or ignoring it. |
| `kubernetes/gitops/ecosystem/cert-manager/ca-key-pair.yaml` | Currently tracked; Terraform renders the cert-manager CA private key as base64. Base64 is not encryption. A tested secret-delivery design must replace this manifest before it is removed from Argo CD's source. |
| Terraform state, backups and saved plans | May contain Proxmox credentials, API tokens, SSH/CA keys and other secrets. |
| `ssl/`, SSH keys, kubeconfigs, node answer files and generated ISOs | May contain private keys, cluster access, root passwords or embedded answer files. |
| `kubernetes/management-cluster/capmox/clusterctl.yaml` | Generated CAPMOX API token and secret. |

The CSI token is placed in the Argo CD Application and Terraform state by the
ecosystem code; do not export those resources into Git with the token.
`proxmox-csi/values.yaml` and the lab CA **certificate** do not themselves
contain a private key in the current templates, but may disclose internal
hostnames and topology. App IDs, installation IDs and account names are
identifiers, not private keys; decide whether internal topology and metadata
are acceptable to publish. Always inspect the actual rendered files.

The repository's `.gitignore` covers the named local Packer credentials,
state backups and `*.tfplan` files, CA/SSH directories, node answer files and
ISOs. Plans saved under other names and other local secret files need separate
protection.
**Ignore rules do not affect files already tracked, erase existing commits, or
prevent a forced add.** After agreeing on remediation, remove the Packer
credentials from Git's index while retaining the local file, review that
change and commit it:

```powershell
# From the repository root; the local credentials file is retained.
git rm --cached -- kubernetes/packer/credentials.pkr.hcl
git status --short
```

New checkouts must create their own credentials file from the template. This
does not remove older copies. Do not ignore either tracked GitOps manifest
until its replacement has been tested. Before each commit, use
`git status --short` and inspect the staged changes privately for
credentials; do not share raw diffs or state for troubleshooting.

**Rotate exposed credentials first**, including the Proxmox password, Harbor
password, cert-manager signing key and any still-used keys or credentials
found in historical state. Rotation of a signing CA requires a planned
certificate/trust migration. Review Git history, clones, logs and backups,
and coordinate history cleanup with repository users; deleting a file in a
new commit does not erase it from prior commits. Agree on a secure, working
GitOps publication/secret delivery process before deploying Talos or the
ecosystem. A private GitHub repository and a GitHub App do not encrypt secrets
for all users who can read the repository.

A local history audit also found a PEM private key at the former
`ssh/harbor_vm_ssh_key.pem` path and private-key material in the former
`kubernetes/management-cluster/terraform/terraform.tfstate.1790875280.backup`.
They are no longer tracked at the current revision, but remain in history.
Investigate and rotate any still-used credentials in those artifacts.

The sequence below describes the checked-in dependencies and provides
checkpoints; it cannot establish the missing secure publication flow by
itself. The ecosystem provider also looks up `proxmox_ssh_private_key` in
infrastructure outputs, but the root currently exports no such output. Resolve
and test that handoff before the ecosystem apply. Do not put a private key in
an ordinary output or Git.

## 1. Prepare Packer inputs

1. Verify the infrastructure checks passed, the lab CA is trusted locally,
   `clusterctl.yaml` was generated, and the host can reach the lab DNS and
   Harbor. Ensure `$env:USERPROFILE\.kube` exists; Packer downloads a
   kubeconfig there.

   ```powershell
   New-Item -ItemType Directory -Force "$env:USERPROFILE\.kube" | Out-Null
   ```

2. Review both Packer `variables.pkrvars.hcl` files in
   [`managment-cluster`](../kubernetes/packer/managment-cluster) and
   [`argocd-cluster`](../kubernetes/packer/argocd-cluster). The spelling
   `managment-cluster` is part of the actual path. Confirm node, storage,
   VM IDs, sizes, IPs, DNS, SSH key paths and `packer_host_ip`. The latter
   must be reachable by the installer VM on TCP 8336. The default VM IDs
   are 102 and 104; ensure they are free.
3. Prepare the local, secret Packer credentials file
   `kubernetes/packer/credentials.pkr.hcl` using
   [`template-credentials.pkr.hcl`](../kubernetes/packer/template-credentials.pkr.hcl)
   as the shape. Set the Proxmox API URL, user and password for your lab.
   The ignore rule does not protect the copy already tracked by Git; do not
   stage or commit its changes. The management variables also specify an API
   URL, so keep the two values consistent.

### Required before the Argo CD build: GitHub App

The existing Argo CD bootstrap explicitly registers repository credentials
using a GitHub App, including for a public repository. Prepare it before
building the Argo CD template:

1. In GitHub account or organization settings, open **Developer settings >
   GitHub Apps > New GitHub App**. Register an app for this lab; give it
   repository **Contents: read-only** access. Disable webhooks if not needed.
   Follow [GitHub's registration guide](https://docs.github.com/en/apps/creating-github-apps/registering-a-github-app/registering-a-github-app).
2. Install the app on the account owning the GitOps repository and grant it
   access to that repository. See
   [installing your app](https://docs.github.com/en/apps/using-github-apps/installing-your-own-github-app).
   Record the **App ID** and **installation ID**; these are different IDs.
   GitHub documents how to find the installation ID in its
   [installation-token guide](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/generating-an-installation-access-token-for-a-github-app).
3. Generate an app private key in the app settings. Store the downloaded PEM
   securely as `ssl/github-app-private-key.pem`, the path expected by Packer.
   Never commit it or paste it into issues or logs. See
   [managing app private keys](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/managing-private-keys-for-github-apps).
4. Set `github_user`, `github_app_id` and `github_installation_id` in
   [`variables.pkrvars.hcl`](../kubernetes/packer/argocd-cluster/variables.pkrvars.hcl).
   The code constructs `https://github.com/<github_user>/pve-lab-stack`;
   use the repository owner and ensure the repository is named
   `pve-lab-stack`, or change the code consistently. The Talos stage's
   `github_username` must refer to the same owner.

The build reads the CA certificate and private key and embeds credentials and
keys in cloud-init content served over HTTP to the VM. Use an isolated trusted
lab network and protect the resulting template, VM and local files. After the
build, verify the repository connection in Argo CD; merely creating the app
does not prove bootstrap or repository access succeeded.

## 2. Build and start the management cluster

From PowerShell:

```powershell
Set-Location "$Repo\kubernetes\packer\managment-cluster"
packer init .
packer validate -var-file=variables.pkrvars.hcl -var-file=..\credentials.pkr.hcl .
packer build -var-file=variables.pkrvars.hcl -var-file=..\credentials.pkr.hcl .
```

Packer builds template 102, runs cloud-init to create kind `management` and
initialize CAPI, CAPMOX and Talos providers, and downloads
`~\.kube\management-cluster.yaml`. The latter filename is important: the
Argo CD Packer build uses it and its merge step names the destination
`management-cluster`. If the build stalls, inspect the VM console and
`/var/log/install-kind-management.log`; cloud-init completion alone does not
prove every command succeeded.

Clone and start it:

```powershell
Set-Location "$Repo\kubernetes\management-cluster\terraform"
terraform init
terraform validate
terraform plan
terraform apply
```

### Post-provisioning: management kubeconfig

These are the management handoff steps from
[`post-provisioning-commands.yml`](../kubernetes/post-provisioning-commands.yml),
adapted to avoid overwriting an existing main kubeconfig and to write UTF-8 on
Windows PowerShell. Use your configured hostname if different.

```powershell
$KubeDir = "$env:USERPROFILE\.kube"
$MainConfig = "$KubeDir\config.yaml"
New-Item -ItemType Directory -Force $KubeDir | Out-Null
if (-not (Test-Path $MainConfig)) {
    [System.IO.File]::WriteAllText($MainConfig, "apiVersion: v1`nkind: Config`n", [System.Text.UTF8Encoding]::new($false))
}
$config = ssh ubuntu@management.lab.local 'kind get kubeconfig --name management'
if ($LASTEXITCODE -ne 0 -or -not $config) { throw "Could not retrieve management kubeconfig" }
[System.IO.File]::WriteAllText("$KubeDir\kind-management.yaml", ($config -join "`n") + "`n", [System.Text.UTF8Encoding]::new($false))
kubeconfig-merge.exe --kubeconfig $MainConfig --file "$KubeDir\kind-management.yaml" --override
if ($LASTEXITCODE -ne 0) { throw "Management kubeconfig merge failed" }
$env:KUBECONFIG = $MainConfig
kubectl --context kind-management get nodes
kubectl --context kind-management get pods -A
```

Check that the node is Ready and CAPI/CAPMOX/Talos provider pods are healthy
before continuing. Merge `--override` uses the input filename as the context
name and replaces a same-named entry; back up existing kubeconfigs first.
Confirm the API server address in each kubeconfig is reachable from its
consumer. The management kubeconfig embedded in the Argo CD build must reach
the management API from the Argo CD VM, not just from Windows.

## 3. Build and start the Argo CD cluster

Only after the management Packer build has produced
`~\.kube\management-cluster.yaml` and the management VM is reachable:

```powershell
Set-Location "$Repo\kubernetes\packer\argocd-cluster"
packer init .
packer validate -var-file=variables.pkrvars.hcl -var-file=..\credentials.pkr.hcl .
packer build -var-file=variables.pkrvars.hcl -var-file=..\credentials.pkr.hcl .

Set-Location "$Repo\kubernetes\argocd-cluster\terraform"
terraform init
terraform validate
terraform plan
terraform apply
```

The build installs kind, cert-manager, Gateway API, NGINX Gateway Fabric and
Argo CD, adds GitHub App repository credentials, and attempts to register
the management cluster. Inspect `/var/log/install-kind-argocd.log` on the VM
if any part fails. The registration expects the name `management-cluster`;
verify it actually exists in Argo CD rather than assuming cloud-init worked.

### Post-provisioning: Argo CD kubeconfig and password

Continue in the same PowerShell session after the management handoff:

```powershell
$config = ssh ubuntu@argocd.lab.local 'kind get kubeconfig --name argocd'
if ($LASTEXITCODE -ne 0 -or -not $config) { throw "Could not retrieve Argo CD kubeconfig" }
[System.IO.File]::WriteAllText("$KubeDir\kind-argocd.yaml", ($config -join "`n") + "`n", [System.Text.UTF8Encoding]::new($false))
kubeconfig-merge.exe --kubeconfig $MainConfig --file "$KubeDir\kind-argocd.yaml" --override
if ($LASTEXITCODE -ne 0) { throw "Argo CD kubeconfig merge failed" }
kubectl --context kind-argocd get nodes
kubectl --context kind-argocd get pods -n argocd
```

When the initial admin secret exists, retrieve its password without printing
it to the terminal. The variable is session-only:

```powershell
$encoded = kubectl --context kind-argocd -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}'
if ($LASTEXITCODE -ne 0 -or -not $encoded) { throw "Argo CD initial admin secret not available" }
$env:ARGOCD_AUTH_PASSWORD = [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encoded))
```

Use username `admin` for the initial login at `https://argocd.lab.local`.
If the initial secret was removed or the password changed, use the current
credential instead. Verify the repository connection and
`management-cluster` registration in Argo CD before proceeding. The
ecosystem provider explicitly configures an empty password, so confirm that
your provider version actually uses `ARGOCD_AUTH_PASSWORD`; do not assume
the environment variable overrides the explicit setting.

## 4. Generate the Talos cluster application

**Stop until the secure GitOps publication process above is agreed.** Confirm
that the repository configured in Argo CD and `github_username` in
[`talos-cluster/main.tf`](../kubernetes/talos-cluster/main.tf) point to the
same accessible repository. Review cluster name, versions, node allocation,
VIP, template IDs, replica counts and resources. `harbor_password` is read
from infrastructure state by the module, not from the empty root argument.

```powershell
Set-Location "$Repo\kubernetes\talos-cluster"
terraform init
terraform validate
terraform plan
terraform apply
```

This renders `kubernetes/gitops/talos-lab/cluster-bundle.yaml` locally and
creates the Argo CD project and application targeting `management-cluster`.
Argo CD can reconcile only the revision it can fetch, not uncommitted local
changes. Use the agreed secure publication process; verify it delivers the
correct configuration without publishing plaintext credentials. Watch the
application and the Cluster API objects until provisioning completes:

```powershell
kubectl --context kind-argocd -n argocd get applications
kubectl --context kind-management -n talos-system get clusters,machines
```

## 5. Post-provisioning: Talos access

After `talos-lab` has been created and its kubeconfig and talosconfig secrets
exist in the management cluster, follow the remaining ordered handoff:

```powershell
$config = ssh ubuntu@management.lab.local 'clusterctl get kubeconfig -n talos-system --kubeconfig .kube/config talos-lab'
if ($LASTEXITCODE -ne 0 -or -not $config) { throw "Could not retrieve Talos kubeconfig" }
[System.IO.File]::WriteAllText("$KubeDir\talos-lab.yaml", ($config -join "`n") + "`n", [System.Text.UTF8Encoding]::new($false))
kubeconfig-merge.exe --kubeconfig $MainConfig --file "$KubeDir\talos-lab.yaml" --override
if ($LASTEXITCODE -ne 0) { throw "Talos kubeconfig merge failed" }

$encoded = ssh ubuntu@management.lab.local 'kubectl get secret --kubeconfig .kube/config -n talos-system talos-lab-talosconfig -o jsonpath="{.data.talosconfig}"'
if ($LASTEXITCODE -ne 0 -or -not $encoded) { throw "Could not retrieve talosconfig" }
New-Item -ItemType Directory -Force "$env:USERPROFILE\.talos" | Out-Null
[System.IO.File]::WriteAllBytes("$env:USERPROFILE\.talos\config", [Convert]::FromBase64String(($encoded -join '')))
```

The last command replaces an existing Talos config: back it up first. Some
tool setup versions set `TALOSCONFIG` to a different filename; explicitly use
the file just written in this session:

```powershell
$env:TALOSCONFIG = "$env:USERPROFILE\.talos\config"
kubectl --context talos-lab get nodes
kubectl --context talos-lab get pods -n kube-system
```

Wait for the intended nodes to be Ready and system pods to become healthy.
Protect all kubeconfig and talosconfig files as credentials.

## 6. Deploy and verify the Talos ecosystem

First resolve the secure publication, Proxmox SSH key and Argo CD provider
password handoffs described above. Review
[`talos-ecoysytem/main.tf`](../kubernetes/talos-ecoysytem/main.tf): it
configures MetalLB, cert-manager, NGINX Gateway Fabric and Proxmox CSI through
Argo CD, and registers the Talos cluster. It also renders a CoreDNS patch;
the CoreDNS Terraform resource only writes the file, so do not assume it
applies the patch.

```powershell
Set-Location "$Repo\kubernetes\talos-ecoysytem"
terraform init
terraform validate
terraform plan
terraform apply
```

The generated ecosystem files must reach Argo CD through the agreed secure
process. Do not publish the generated CA private key as plaintext. After
reconciliation, check:

```powershell
kubectl --context kind-argocd -n argocd get applications
kubectl --context talos-lab get nodes
kubectl --context talos-lab get pods -A
kubectl --context talos-lab get storageclass
kubectl --context talos-lab get gateway,httproute -A
```

Check application sync/health and investigate failed pods or missing
resources before using the cluster. Vault and an HAProxy LXC are not deployed
by the current stages. For teardown, inspect each destroy plan and work in
reverse dependency order while the management and Proxmox APIs remain
reachable; protect backups and credentials throughout.
