# ---------------------------------------------------------------------------
# Talos secrets — PKI + bootstrap token, generated once and stored in state.
# Treat the Terraform state file as sensitive.
# ---------------------------------------------------------------------------
resource "talos_machine_secrets" "talos_secrets" {}