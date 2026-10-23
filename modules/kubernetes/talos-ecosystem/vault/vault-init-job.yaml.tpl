apiVersion: batch/v1
kind: Job
metadata:
  name: vault-initializer
  namespace: vault
  annotations:
    argocd.argoproj.io/hook: PreSync
    argocd.argoproj.io/hook-delete-policy: HookSucceeded
    argocd.argoproj.io/sync-wave: "-1"
spec:
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: init
        image: "${harbor_hostname}/docker-proxy/bitnami/kubectl:latest"
        command:
        - "sh"
        - "-c"
        - |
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
          