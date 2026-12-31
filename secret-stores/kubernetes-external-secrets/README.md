# Secrets from a secret store on Kubernetes (External Secrets Operator)

The [minimal stack](../../docker-compose/minimal/) (Manager and Worker) on Kubernetes, with its secrets kept in a
secret store. [External Secrets Operator](https://external-secrets.io/latest/) copies them into a Kubernetes Secret,
and the pods mount that Secret as files, one per key. The services read the files through `<NAME>_FILE`, see
[Secret stores](../README.md).

The sample runs on a local [kind](https://kind.sigs.k8s.io/docs/user/quick-start/) cluster, with HashiCorp Vault in dev
mode as the store. For AWS Secrets Manager, Azure Key Vault, Google Secret Manager or another store, only the
SecretStore changes, see [Use your own store](#use-your-own-store).

## How it works

```mermaid
flowchart LR
    Store["Secret store<br/>(Vault in this sample)"]
    ESO["External Secrets Operator"] -- reads smart-suite --> Store
    ESO -- writes --> Secret[("Secret<br/>smart-suite-secrets")]
    Secret -- "mounted as files,<br/>&lt;NAME&gt;_FILE" --> Manager["Manager"]
    Secret -- "mounted as files,<br/>&lt;NAME&gt;_FILE" --> Worker["Worker"]
```

| File                  | What it does                                                                                                     |
| --------------------- | ---------------------------------------------------------------------------------------------------------------- |
| `vault-dev.yaml`      | The sample's store: Vault in dev mode, in the `vault` namespace                                                  |
| `seed-vault.sh`       | Stands in for you: stores the secrets in Vault, and the read-only token External Secrets Operator logs in with    |
| `secret-store.yaml`   | How External Secrets Operator reaches the store. The only file that changes for another store                    |
| `external-secret.yaml` | Copies every key of the store's `smart-suite` secret into the Kubernetes Secret `smart-suite-secrets`, every minute |
| `smart-suite.yaml`    | The minimal stack. Mounts `smart-suite-secrets` in `/run/secrets/smart-suite` and sets `<NAME>_FILE` to its files |

The store holds one secret, `smart-suite`, with these keys. Each becomes a file in `/run/secrets/smart-suite`:

| Key                                  | Setting                                              |
| ------------------------------------ | ---------------------------------------------------- |
| `license_key`                        | `SMARTSUITE_LICENSE_KEY_FILE`                        |
| `encryption_key`                     | `SMARTSUITE_ENCRYPTION_KEY_FILE`                     |
| `rabbitmq_password`                  | `SMARTSUITE_RABBITMQ_PASSWORD_FILE`                  |
| `manager_database_connection_string` | `SMARTSUITE_MANAGER_DATABASE_CONNECTION_STRING_FILE` |

Settings that aren't secret, such as the RabbitMQ host, stay plain environment variables in `smart-suite.yaml`.

## Prerequisites

- [Docker](https://docs.docker.com/get-started/get-docker/) with at least 8 GB of memory for its VM, [kind](https://kind.sigs.k8s.io/docs/user/quick-start/#installation),
  [kubectl](https://kubernetes.io/docs/tasks/tools/) and [Helm](https://helm.sh/docs/intro/install/)
- A Smart Suite license key, see the [repository README](../../README.md#prerequisites)

## Run

```bash
# 1. A local cluster, and External Secrets Operator
kind create cluster --name smart-suite
helm repo add external-secrets https://charts.external-secrets.io
helm install external-secrets external-secrets/external-secrets \
  --namespace external-secrets --create-namespace --wait

# 2. The store, with the Smart Suite secrets in it
kubectl apply -f vault-dev.yaml
SMARTSUITE_LICENSE_KEY="<SMARTST,V1,XXXXXXXXXXXXXXXXXXXX>" \
SMARTSUITE_ENCRYPTION_KEY="$(../../scripts/generate-encryption-key.sh)" \
  ./seed-vault.sh

# 3. External Secrets Operator copies them into the Secret smart-suite-secrets
kubectl apply -f secret-store.yaml -f external-secret.yaml

# 4. Smart Suite
kubectl apply -f smart-suite.yaml
kubectl wait -n smart-suite --for=condition=Available deployment --all --timeout=10m
```

## Verify

```bash
# The store is reachable and the Secret is in sync: STATUS Valid and SecretSynced
kubectl get secretstore,externalsecret -n smart-suite

# The Secret holds the four keys
kubectl get secret smart-suite-secrets -n smart-suite -o go-template='{{range $k, $v := .data}}{{$k}}{{"\n"}}{{end}}'

# The Manager is ready
kubectl port-forward -n smart-suite svc/smart-suite-job-manager 9982:9982 &
curl http://localhost:9982/healthz/ready
```

## Change a secret

```bash
kubectl exec -n vault deploy/vault -- \
  env VAULT_TOKEN=root vault kv patch secret/smart-suite license_key="<new license key>"
```

External Secrets Operator updates the Secret within its `refreshInterval` (1 minute), and Kubernetes then updates the
mounted files. The services read their secrets only at startup, so restart them:

```bash
kubectl rollout restart deployment -n smart-suite smart-suite-job-manager smart-redact-worker
```

A controller such as [Reloader](https://github.com/stakater/Reloader) can do this whenever the Secret changes.

> Changing the encryption key this way makes the files already stored unreadable.

## Use your own store

Store the secrets as one JSON secret named `smart-suite`, with the keys above, and replace `secret-store.yaml`. The
ExternalSecret and the Smart Suite manifests stay as they are. Each example logs in with the cloud's workload identity,
through a Kubernetes service account you annotate with the cloud identity:

**AWS Secrets Manager**, with [IAM roles for service accounts](https://external-secrets.io/latest/provider/aws-secrets-manager/):

```yaml
apiVersion: external-secrets.io/v1
kind: SecretStore
metadata:
  name: smart-suite-store
  namespace: smart-suite
spec:
  provider:
    aws:
      service: SecretsManager
      region: eu-central-1
      auth:
        jwt:
          serviceAccountRef:
            name: smart-suite-secrets-reader
```

**Azure Key Vault**, with [Workload Identity](https://external-secrets.io/latest/provider/azure-key-vault/):

```yaml
apiVersion: external-secrets.io/v1
kind: SecretStore
metadata:
  name: smart-suite-store
  namespace: smart-suite
spec:
  provider:
    azurekv:
      authType: WorkloadIdentity
      vaultUrl: https://<your-key-vault>.vault.azure.net
      serviceAccountRef:
        name: smart-suite-secrets-reader
```

**Google Secret Manager**, with [Workload Identity](https://external-secrets.io/latest/provider/google-secrets-manager/):

```yaml
apiVersion: external-secrets.io/v1
kind: SecretStore
metadata:
  name: smart-suite-store
  namespace: smart-suite
spec:
  provider:
    gcpsm:
      projectID: <your-project>
      auth:
        workloadIdentity:
          serviceAccountRef:
            name: smart-suite-secrets-reader
```

For your own Vault, keep `secret-store.yaml`, set `server` to your Vault over TLS, and log in with
[Kubernetes auth](https://external-secrets.io/latest/provider/hashicorp-vault/) instead of a token. The provider pages
linked above list every option.

## Adapt it to your deployment

- The sample shares the Manager's and the Worker's files through a `ReadWriteOnce` volume, which works on kind's single
  node. With several nodes, use `ReadWriteMany` storage or S3.
- RabbitMQ and PostgreSQL run with demo credentials and without persistence. Use your own, with their passwords from
  the store too.
- Vault runs in dev mode: in memory, unsealed and with a fixed root token. When its pod restarts it loses every secret;
  run `seed-vault.sh` again.

## Clean up

```bash
kind delete cluster --name smart-suite
```
