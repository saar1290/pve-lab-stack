<div align="center">

[⬅️ Overview](../README.md) &nbsp;·&nbsp; [Guide 1: Proxmox](PVE-setup.md) &nbsp;·&nbsp; **Secrets** &nbsp;·&nbsp; [Guide 2: Kubernetes ➡️](Talos-K8s-setup.md)

# 🔐 Secrets with SOPS

</div>

| ⏱️ Takes | 🧰 You need | 🏁 You end with |
|---|---|---|
| ~10 minutes, once | `sops` and `age` (from `setup-lab-tools.ps1`) | Passwords and keys stored **encrypted** in Git, decrypted only inside Argo CD |

---

## 💡 How it works

```mermaid
flowchart LR
    TF["Terraform<br/>(your PC)"] -- "sops encrypt" --> ENC["secrets/*.enc.yaml<br/>🔒 encrypted"]
    ENC -- "git push" --> GH[("GitHub")]
    GH --> AVP["Argo CD<br/>AVP plugin + age key"]
    AVP -- "fills in placeholders" --> K8S["Cluster"]
```

- Manifests contain **placeholders** like `<path:../secrets/talos-lab.enc.yaml#harbor_password>` instead of the real value.
- The real values live in `kubernetes/gitops/secrets/*.enc.yaml`, **encrypted** with your age public key.
- Inside Argo CD, the argocd-vault-plugin (AVP) sidecar decrypts them with your private key and fills in the placeholders.

No secret server to run: Git is the storage, and your **age private key** is the only thing that unlocks it.

## 🔑 Step 1 · Your key

`setup-lab-tools.ps1` creates the key the first time it runs. It never overwrites an existing one.

| | Where |
|---|---|
| Key file (private + public) | `%AppData%\sops\age\keys.txt` |
| Public key (`age1...`) | the `# public key:` line in that file |

> [!CAUTION]
> **Back up `keys.txt` now**, for example in a password manager. It's the only copy. Lose it and nothing encrypted can be decrypted again; leak it and everything can be.

Put your **public** key in [`kubernetes/talos-cluster/main.tf`](../kubernetes/talos-cluster/main.tf):

```hcl
sops_age_public_key = "age1..."
```

Terraform writes the repo-root `.sops.yaml` from it. That file only contains the public key and is committed.

## 📦 Step 2 · Give Argo CD the key

Do this **once, right after the Argo CD VM is built** (Guide 2, Part A). The Packer build doesn't create it.

```powershell
kubectl --context kind-argocd -n argocd create secret generic sops-age-key `
  --from-file=keys.txt="$env:APPDATA\sops\age\keys.txt"
kubectl --context kind-argocd -n argocd rollout restart deployment argocd-repo-server
```

> [!TIP]
> **✅ Check:** the key is mounted in the plugin sidecar:
> ```powershell
> kubectl --context kind-argocd -n argocd exec deploy/argocd-repo-server -c avp -- ls /sops/age
> ```
> You should see `keys.txt`.

## 🤖 Step 3 · Let Terraform encrypt

You don't encrypt anything by hand. Each `terraform apply` writes the encrypted files for you:

| Stage | Writes | Contains |
|---|---|---|
| `kubernetes/talos-cluster` | `.sops.yaml`, `secrets/talos-lab.enc.yaml` | `harbor_password` |
| `kubernetes/talos-ecoysytem` | `secrets/cert-manager.enc.yaml` | `tls_key` (cert-manager CA key) |

After each apply, **commit and push**, because Argo CD only sees GitHub:

```sh
git add .sops.yaml kubernetes/gitops
git commit -m "Update encrypted lab secrets"
git push
```

> [!IMPORTANT]
> Before pushing, confirm the values are encrypted:
> ```sh
> grep -H 'ENC\[' kubernetes/gitops/secrets/*.enc.yaml
> ```
> Each file should print at least one line. If one shows a readable value, don't push.

<details>
<summary><b>Why?</b> When Terraform encrypts again</summary>

Terraform encrypts again only when the secret or `.sops.yaml` changes. To force it, for example after deleting an `.enc.yaml`:

```sh
# from kubernetes/talos-cluster
terraform apply -replace=module.talos_cluster.terraform_data.encrypted_talos_lab_secrets
# from kubernetes/talos-ecoysytem
terraform apply -replace=module.talos-ecosystem.terraform_data.encrypted_cert_manager_private_key
```

The plaintext input (`ssl/*.dec.yaml`) stays in the git-ignored `ssl/` folder.

</details>

## ✍️ Adding or changing a secret by hand

Tell sops which editor to use, then edit. It decrypts to a temporary file and re-encrypts when you close the editor:

```powershell
$env:SOPS_EDITOR = "notepad"
sops edit kubernetes/gitops/secrets/talos-lab.enc.yaml
```

To put a **file's content** in without typing it (it's never shown or saved in plain text), for example a key as base64:

```sh
printf '"%s"' "$(base64 < path/to/key.pem | tr -d '\n')" \
  | sops set --value-stdin kubernetes/gitops/secrets/<name>.enc.yaml '["my_key"]'
```

`sops set` needs a file that's already encrypted, and the value must be JSON, which is why it's wrapped in quotes.

Then reference it in a manifest. The path is relative to the Argo CD app folder:

```yaml
password: "<path:../secrets/talos-lab.enc.yaml#harbor_password>"        # from talos-lab/
tls.key:  "<path:../../secrets/cert-manager.enc.yaml#tls_key>"          # from ecosystem/cert-manager/
```

> [!NOTE]
> Placeholders go in the Terraform **templates** (`*.tpl`), not only in the generated file. Otherwise the next apply brings back the plaintext.

## 🧪 Test it end to end

After pushing:

```sh
argocd app get talos-lab --hard-refresh
argocd app manifests talos-lab --source git | grep '<path:'
```

The second command should print **nothing**, which means every placeholder was filled. Don't run `argocd app manifests` without the `grep`: its output contains the real secrets.

## 🩺 Troubleshooting

| Error | Cause | Fix |
|---|---|---|
| `sops metadata not found` | `sops edit` on a file that isn't encrypted yet | Encrypt it first: `sops encrypt --in-place <file>` |
| `no matching creation rules found` | The path doesn't match `.sops.yaml` (e.g. `secrets/` outside `kubernetes/gitops/`) | Check the path; it must contain `kubernetes/gitops/secrets/` and end in `.enc.yaml` |
| `no editor available` | No editor set | `$env:SOPS_EDITOR = "notepad"` |
| `cannot unmarshal !!str ... into map` | Input file isn't YAML `key: value` | Write it as `tls_key: <value>` |
| `Object 'Kind' is missing` (in Argo CD) | AVP read a Helm `values.yaml` as a manifest | Argo CD values must skip `values*.yaml` in the plugin's `generate` command |
| `<path:...>` still in the rendered manifests | App not handled by the plugin, or a cached render | `argocd app get <app> --hard-refresh`; check the plugin logs: `kubectl -n argocd logs deploy/argocd-repo-server -c avp` |

> [!WARNING]
> sops error messages can include the start of a secret. Cut the values out before pasting errors anywhere.

---

<details>
<summary><b>⛔ What must never be pushed</b></summary>

| Path | Why |
|---|---|
| `ssl/`, `ssh/`, your age `keys.txt` | Private keys |
| `*.dec.yaml` | Plaintext input for sops |
| Terraform state, backups, `*.tfplan` | Contain passwords, tokens and keys |
| `kubernetes/packer/credentials.pkr.hcl` | Proxmox password |
| `kubernetes/management-cluster/capmox/clusterctl.yaml` | CAPMOX API token |
| `pve-ais/pve-node-*.toml`, generated ISOs | Root passwords |
| kubeconfigs, talosconfig | Cluster admin access |

`.gitignore` covers these, but it doesn't stop `git add -f` and doesn't remove anything from **past commits**. Older commits of this repo contain plaintext passwords and keys. Treat those as exposed: rotate them before using the lab for anything beyond testing, and clean the history with `git filter-repo` if you publish the repo.

</details>
