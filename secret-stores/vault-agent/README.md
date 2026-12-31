# Secrets from HashiCorp Vault (Vault Agent)

The [minimal stack](../../docker-compose/minimal/) (Manager and Worker) on Docker Compose, with its secrets kept in
HashiCorp Vault. [Vault Agent](https://developer.hashicorp.com/vault/docs/agent-and-proxy/agent/template), which ships
with Vault, logs in to Vault and writes each secret to a file on a volume the services share. The services read the
files through `<NAME>_FILE`, see [Secret stores](../README.md).

## How it works

```mermaid
flowchart LR
    Init["vault-init<br/>(stands in for you)"] -- stores secrets,<br/>creates AppRole --> Vault["Vault<br/>(dev mode)"]
    Agent["Vault Agent"] -- AppRole login,<br/>reads secrets --> Vault
    Agent -- writes files --> Volume[("/run/secrets/smart-suite")]
    Volume -- "&lt;NAME&gt;_FILE" --> Manager["Manager"]
    Volume -- "&lt;NAME&gt;_FILE" --> Worker["Worker"]
```

| File                     | What it does                                                                                                         |
| ------------------------ | -------------------------------------------------------------------------------------------------------------------- |
| `docker-compose.yml`     | The minimal stack plus Vault, `vault-init` and Vault Agent. The services start once the agent has written every file |
| `vault-init.sh`          | Stores the secrets in Vault and gives the agent a read-only [AppRole](https://developer.hashicorp.com/vault/docs/auth/approle) |
| `vault-agent.hcl`        | Logs in with the AppRole and writes one file per secret, readable only by the Smart Suite user (UID 1654)            |

The secrets in Vault (`secret/smart-suite`), the files the agent writes and the settings that read them:

| Vault key                            | File in `/run/secrets/smart-suite`   | Setting                                              |
| ------------------------------------ | ------------------------------------ | ---------------------------------------------------- |
| `license_key`                        | `license_key`                        | `SMARTSUITE_LICENSE_KEY_FILE`                        |
| `encryption_key`                     | `encryption_key`                     | `SMARTSUITE_ENCRYPTION_KEY_FILE`                     |
| `rabbitmq_password`                  | `rabbitmq_password`                  | `SMARTSUITE_RABBITMQ_PASSWORD_FILE`                  |
| `manager_database_connection_string` | `manager_database_connection_string` | `SMARTSUITE_MANAGER_DATABASE_CONNECTION_STRING_FILE` |

Settings that aren't secret, such as the RabbitMQ host, stay plain environment variables in `docker-compose.yml`.

## Run

```bash
cp .env.example .env    # fill in the license key and an encryption key
docker compose up -d --wait
```

The two keys in `.env` only seed the sample's Vault. The services read them from the files.

## Verify

```bash
# Every service is healthy, and vault-init has exited with code 0
docker compose ps -a

# The Manager is ready
curl http://localhost:9982/healthz/ready

# The agent wrote one file per secret, owned by UID 1654 and readable only by it
docker compose exec vault-agent ls -ln /run/secrets/smart-suite
```

The Vault UI at http://localhost:8200 (token `root`) shows the secrets under `secret/smart-suite`.

## Change a secret

```bash
docker compose exec -e VAULT_TOKEN=root vault vault kv patch secret/smart-suite license_key="<new license key>"
```

The agent reads the secrets again every 30 seconds (`static_secret_render_interval` in `vault-agent.hcl`) and
rewrites the file; its log shows `rendered ... license_key`. The services read their secrets only at startup, so
restart them:

```bash
docker compose restart smart-suite-job-manager smart-redact-worker
```

> Changing the encryption key this way makes the files already stored unreadable.

## Adapt it to your deployment

- Remove the `vault` and `vault-init` services, and set `vault.address` in `vault-agent.hcl` to your Vault, over TLS.
- Log in with the [auth method](https://developer.hashicorp.com/vault/docs/auth) you use, and give the agent its
  credentials through your provisioning, not a shared volume.
- Point the templates at the path that holds your secrets.
- On Kubernetes, the [Vault Agent Injector](https://developer.hashicorp.com/vault/docs/platform/k8s/injector) runs the
  agent as a sidecar and writes the same files, configured through pod annotations.

Vault runs in dev mode here: in memory, unsealed and with a fixed root token. It loses every secret when it stops, and
`vault-init` stores them again on the next `docker compose up`.

## Clean up

```bash
docker compose down -v
```
