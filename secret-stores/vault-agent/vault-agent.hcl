# =============================================================================
# Vault Agent - writes the Smart Suite secrets to files
# =============================================================================
# Logs in to Vault with the AppRole that vault-init.sh created, then writes each
# secret to its own file in /run/secrets/smart-suite. The services read the files
# through <NAME>_FILE. The agent keeps running and rewrites a file when its secret
# changes in Vault; the services read it again on their next restart.
# =============================================================================

vault {
  address = "http://vault:8200"
}

auto_auth {
  method "approle" {
    config = {
      role_id_file_path   = "/vault/approle/role_id"
      secret_id_file_path = "/vault/approle/secret_id"
      # Keep the file, so the agent can log in again after a restart
      remove_secret_id_file_after_reading = false
    }
  }
}

template_config {
  # How often to read the secrets again (default 5m), short for this sample
  static_secret_render_interval = "30s"
  exit_on_retry_failure         = true
}

# One file per secret. error_on_missing_key fails the agent instead of writing an
# empty file when a key is missing in Vault.

template {
  contents             = "{{ with secret \"secret/data/smart-suite\" }}{{ .Data.data.license_key }}{{ end }}"
  destination          = "/run/secrets/smart-suite/license_key"
  perms                = "0400"
  error_on_missing_key = true
}

template {
  contents             = "{{ with secret \"secret/data/smart-suite\" }}{{ .Data.data.encryption_key }}{{ end }}"
  destination          = "/run/secrets/smart-suite/encryption_key"
  perms                = "0400"
  error_on_missing_key = true
}

template {
  contents             = "{{ with secret \"secret/data/smart-suite\" }}{{ .Data.data.rabbitmq_password }}{{ end }}"
  destination          = "/run/secrets/smart-suite/rabbitmq_password"
  perms                = "0400"
  error_on_missing_key = true
}

template {
  contents             = "{{ with secret \"secret/data/smart-suite\" }}{{ .Data.data.manager_database_connection_string }}{{ end }}"
  destination          = "/run/secrets/smart-suite/manager_database_connection_string"
  perms                = "0400"
  error_on_missing_key = true
}
