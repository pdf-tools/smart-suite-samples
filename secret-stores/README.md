# Secret stores

Samples for running Smart Suite with its secrets kept in a secret store, such as HashiCorp Vault, AWS Secrets
Manager, Azure Key Vault or Google Secret Manager.

The Smart Suite services don't connect to a secret store themselves: they read their configuration from environment
variables. The store's own tooling hands each secret over, in one of two forms:

- **As a file** (recommended). Every secret setting also accepts `<NAME>_FILE`, the path of a file that holds the
  value: `SMARTSUITE_LICENSE_KEY_FILE=/run/secrets/smart-suite/license_key` instead of `SMARTSUITE_LICENSE_KEY`.
  This is the form Docker and Kubernetes secrets take, and the value doesn't show in the container's environment.
- **As an environment variable**, `SMARTSUITE_LICENSE_KEY=...`, for platforms that inject secrets that way.

## Samples

Both samples run the [minimal stack](../docker-compose/minimal/) (Manager and Worker). The Orchestrator takes its
secrets the same way.

| Sample                                                         | Store                                                                                                            | Runs on                 | How the secrets arrive                                                                              |
| -------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------- | ----------------------- | --------------------------------------------------------------------------------------------------- |
| [vault-agent](vault-agent/)                                    | HashiCorp Vault                                                                                                  | Docker Compose          | Vault Agent writes one file per secret to a volume the services share                               |
| [kubernetes-external-secrets](kubernetes-external-secrets/)    | HashiCorp Vault in the sample; AWS Secrets Manager, Azure Key Vault, Google Secret Manager and more by changing one file | Kubernetes (kind) | External Secrets Operator copies the secrets into a Kubernetes Secret, which the pods mount as files |

## Other stores and platforms

Most stores and platforms have their own way to hand secrets to a container:

| Store or platform     | Hands secrets over as                                                                                                                                                                                                                                                                                                                                                                                  |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| HashiCorp Vault       | Files with [Vault Agent templates](https://developer.hashicorp.com/vault/docs/agent-and-proxy/agent/template), environment variables with [Vault Agent process supervisor mode](https://developer.hashicorp.com/vault/docs/agent-and-proxy/agent/process-supervisor), files on Kubernetes with the [Vault Agent Injector](https://developer.hashicorp.com/vault/docs/platform/k8s/injector) |
| AWS Secrets Manager   | Environment variables on ECS with the [task definition `secrets`](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/specifying-sensitive-data-secrets.html), files on EKS with the [Secrets Store CSI Driver](https://docs.aws.amazon.com/secretsmanager/latest/userguide/integrating_csi_driver.html)                                                                                    |
| Azure Key Vault       | Environment variables on Container Apps with [Key Vault references](https://learn.microsoft.com/en-us/azure/container-apps/manage-secrets), files on AKS with the [Secrets Store CSI Driver](https://learn.microsoft.com/en-us/azure/aks/csi-secrets-store-driver)                                                                                                                                 |
| Google Secret Manager | Environment variables or files on [Cloud Run](https://cloud.google.com/run/docs/configuring/services/secrets), files on GKE with the [Secret Manager add-on](https://cloud.google.com/secret-manager/docs/secret-manager-managed-csi-component)                                                                                                                                                  |
| Any of the above      | A Kubernetes Secret, with [External Secrets Operator](https://external-secrets.io/latest/)                                                                                                                                                                                                                                                                                                             |
| Kubernetes Secrets    | [Environment variables or files](https://kubernetes.io/docs/concepts/configuration/secret/)                                                                                                                                                                                                                                                                                                            |
| Docker Compose        | Files in `/run/secrets` with [Compose secrets](https://docs.docker.com/compose/how-tos/use-secrets/)                                                                                                                                                                                                                                                                                                   |
| Consul                | Files with [consul-template](https://github.com/hashicorp/consul-template)                                                                                                                                                                                                                                                                                                                             |

A secret that changes in the store reaches the file, but a running service doesn't see it until it restarts. On
Kubernetes, a controller such as [Reloader](https://github.com/stakater/Reloader) can restart the pods when their
Secret changes.
