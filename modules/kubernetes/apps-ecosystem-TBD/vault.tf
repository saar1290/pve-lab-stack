resource "kubectl_manifest" "vault_namespace" {
  yaml_body = <<YAML
apiVersion: v1
kind: Namespace
metadata:
  name: vault
YAML

  depends_on = [
    helm_release.cert_manager,
    helm_release.proxmox_csi
  ]
}

# Provisoning Vault using Helm Chart
resource "helm_release" "vault" {
  name             = "vault"
  repository       = "https://helm.releases.hashicorp.com"
  chart            = "vault"
  version          = var.vault_version
  namespace        = "vault"
  create_namespace = false
  values = [
    file("${path.module}/vault/values.yaml")
  ]
  set = [
    {
      name  = "injector.certs.caBundle"
      value = base64encode(trimspace(local.ca_cert_pem))
    }
  ]

  depends_on = [
    helm_release.cert_manager,
    helm_release.proxmox_csi,
    kubectl_manifest.vault_namespace,
    kubernetes_job_v1.vault_init
  ]
}

resource "kubernetes_role_v1" "vault_init" {
  metadata {
    name      = "vault-initializer"
    namespace = kubectl_manifest.vault_namespace.name
  }
  rule {
    api_groups = [""]
    resources  = ["pods"]
    verbs      = ["get", "list", "watch"]
  }
  rule {
    api_groups = [""]
    resources  = ["pods/exec"]
    verbs      = ["create"]
  }
  rule {
    api_groups = [""]
    resources  = ["secrets"]
    verbs      = ["create", "delete", "get", "list", "watch"]
  }
  depends_on = [kubectl_manifest.vault_namespace]
}

resource "kubernetes_role_binding_v1" "vault_init" {
  metadata {
    name      = "vault-initializer"
    namespace = kubectl_manifest.vault_namespace.name
  }
  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role_v1.vault_init.metadata[0].name
  }
  subject {
    kind      = "ServiceAccount"
    name      = "default"
    namespace = kubectl_manifest.vault_namespace.name
  }
  depends_on = [kubernetes_role_v1.vault_init]
}

resource "kubernetes_job_v1" "vault_init" {
  metadata {
    name      = "vault-initializer"
    namespace = kubectl_manifest.vault_namespace.name
  }
  wait_for_completion = false
  spec {
    template {
      metadata {}
      spec {
        restart_policy = "Never"
        container {
          name  = "init"
          image = "${local.harbor_hostname}/docker-proxy/bitnami/kubectl:latest"
          command = [
            "sh",
            "-c",
            replace(<<-EOT
              exist=$(kubectl get pod vault-0 -n vault 2>&1 || true)
              while echo "$exist" | grep -q "NotFound"; do
                echo "Waiting for vault-0 pod to be created..."
                sleep 3
                exist=$(kubectl get pod vault-0 -n vault 2>&1 || true)
              done
              echo "vault-0 pod found, waiting for it to be ready..."
              while ! kubectl wait --for=condition=PodReadyToStartContainers pod/vault-0 -n vault --timeout=10s 2>/dev/null; do
                echo "vault-0 pod is not ready to start containers yet, waiting..."
                sleep 3
              done
              if kubectl get secret vault-init-output -n vault 2>/dev/null; then
                echo "Secret vault-init-output already exists, Vault was previously initialized. Skipping initialization..."
                output=$(kubectl get secret vault-init-output -n vault -o jsonpath='{.data.init\.json}' | base64 -d)
              else
                echo "Secret vault-init-output not found, initializing Vault from scratch..."
                output=$(kubectl exec -n vault vault-0 -- vault operator init -key-shares=5 -key-threshold=3 -format=json)
                kubectl create secret generic vault-init-output -n vault --from-literal=init.json="$output"
                echo "Vault initialized successfully"
              fi
              key1=$(echo "$output" | jq -r '.unseal_keys_b64[0]')
              key2=$(echo "$output" | jq -r '.unseal_keys_b64[1]')
              key3=$(echo "$output" | jq -r '.unseal_keys_b64[2]')
              echo "Unsealing vault instances..."
              all_unsealed=false
              while [ "$all_unsealed" = "false" ]; do
                for pod in vault-0 vault-1 vault-2; do
                  if kubectl exec -n vault "$pod" -- vault status -format=json 2>/dev/null | grep -q '"sealed": false'; then
                    echo "$pod is already unsealed"
                    all_unsealed=true
                    continue
                  else
                    echo "Unsealing $pod..."
                    kubectl exec -n vault "$pod" -- vault operator unseal "$key1" 2>/dev/null || true
                    kubectl exec -n vault "$pod" -- vault operator unseal "$key2" 2>/dev/null || true
                    kubectl exec -n vault "$pod" -- vault operator unseal "$key3" 2>/dev/null || true
                    all_unsealed=false
                    echo "Checking if $pod is unsealed..."
                    sleep 10
                  fi
                  if kubectl exec -n vault "$pod" -- vault status -format=json 2>/dev/null | grep -q '"sealed": false'; then
                    echo "$pod unsealed successfully"
                    all_unsealed=true
                  else
                    echo "Failed to unseal $pod, it may not be ready yet"
                    all_unsealed=false
                  fi
                done
                if [ "$all_unsealed" = "false" ]; then
                  echo "Waiting for vault instances to be unsealed..."
                  sleep 5
                fi
              done
              echo "Vault unsealed successfully"
              echo "Checking KV secrets engine at path secret/..."
              root_token=$(echo "$output" | jq -r '.root_token')
              if kubectl exec -n vault vault-0 -- vault secrets list -format=json 2>/dev/null | grep -q '"secret/"'; then
                echo "KV secrets engine at 'secret/' already exists, skipping..."
              else
                echo "Enabling KV v2 secrets engine at 'secret/'..."
                kubectl exec -n vault vault-0 -- sh -c "VAULT_TOKEN=$root_token vault secrets enable -path=secret kv-v2"
                echo "KV v2 secrets engine enabled successfully"
              fi
            EOT
            , "\r\n", "\n") # Replace Windows-style line endings with Unix-style to avoid issues in the shell script
          ]
        }
      }
    }
  }

  depends_on = [
    kubectl_manifest.vault_namespace,
    kubernetes_role_binding_v1.vault_init
  ]
}

resource "kubectl_manifest" "vault_httproute" {
  yaml_body = <<YAML
apiVersion: gateway.networking.k8s.io/v1beta1
kind: HTTPRoute
metadata:
  name: vault
  namespace: vault
spec:
  hostnames:
  - ${local.vault_hostname}
  parentRefs:
  - name: global-gateway
    namespace: kube-system
    sectionName: https
  rules:
  - matches:
      - path:
          type: PathPrefix
          value: /
    backendRefs:
      - name: vault-ui
        namespace: vault
        port: 8200
YAML

  depends_on = [helm_release.vault]
}