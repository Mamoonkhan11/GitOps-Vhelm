# GitOps-Vhelm

GitOps repository for deploying and managing the multi-tier **vprofile** application stack on Kubernetes (AWS EKS) using **Helm** and **Argo CD**, with automated **GitHub Actions** image update validation and Slack notifications.

## Repository Structure

```text
.
├── .github/
│   └── workflows/
│       └── helm-image-validate.yaml   # PR & main branch image validation + Slack alerts
├── argocd/
│   ├── application/
│   │   └── gitops-app.yaml            # Argo CD Application pointing to gitops-Vhelm/ on main
│   └── projects/
│       └── gitops-project.yaml        # Argo CD AppProject (gitops-project)
└── gitops-Vhelm/                      # Helm chart (vprofile v0.1.4)
    ├── Chart.yaml
    ├── values.yaml                    # Flat, single-level configuration sections
    ├── values.schema.json             # JSON schema validation for chart values
    └── templates/
        ├── _helpers.tpl
        ├── NOTES.txt
        ├── dockerregistry-secret.yaml
        ├── memcached-deployment.yaml
        ├── memcached-service.yaml
        ├── mysql-deployment.yaml
        ├── mysql-pvc.yaml
        ├── mysql-service.yaml
        ├── networkpolicy.yaml
        ├── rabbitmq-deployment.yaml
        ├── rabbitmq-service.yaml
        ├── secrets.yaml
        ├── serviceaccount.yaml
        ├── tomcat-deployment.yaml
        ├── tomcat-hpa.yaml
        ├── tomcat-ingress.yaml
        ├── tomcat-pdb.yaml
        ├── tomcat-service.yaml
        └── tests/
            └── test-connection.yaml
```

## Architecture & Stack

The `vprofile` Helm chart deploys the following tiers into the `gitops-project` namespace:

| Component | Default Name | Role | Default Port |
| --- | --- | --- | --- |
| `app` | `vproapp` (`vproapp-service`) | Tomcat web application (ECR image) | `8080` |
| `db` | `vprodb` | MySQL database backed by `gp2` EBS PVC (`5Gi`) | `3306` |
| `memcached` | `vprocache01` | In-memory caching | `11211` |
| `rabbitmq` | `vpromq01` | AMQP message broker | `5672` (`15672` mgmt) |
| `initcontainers` | `busybox:latest` | `wait-for-backend-services` (`app`) and `remove-lost-found` (`db`) | — |
| `ingress` | `vproapp-ingress` | AWS ALB Ingress (`ingressClassName: alb`, `internet-facing`, `ip` target type) | `80` → `8080` |

## Prerequisites

- Kubernetes cluster (designed for **AWS EKS** with `gp2` StorageClass for EBS volumes)
- **AWS Load Balancer Controller** installed for `alb` Ingress provisioning
- **Argo CD** installed in the `argocd` namespace (for GitOps sync)
- **Helm** (`v3` / `v4`) and `kubectl` for local validation or manual installs

## Deploying with Argo CD

1. Apply the Argo CD `AppProject`:
   ```bash
   kubectl apply -f argocd/projects/gitops-project.yaml
   ```
2. Apply the Argo CD `Application`:
   ```bash
   kubectl apply -f argocd/application/gitops-app.yaml
   ```
   Argo CD tracks `targetRevision: main` at path `gitops-Vhelm` with automated `prune` and `selfHeal` enabled, deploying into the `gitops-project` namespace.

## Deploying or Validating Locally with Helm

Lint and render manifests locally:

```bash
helm lint ./gitops-Vhelm
helm template vprofile ./gitops-Vhelm
```

Install or upgrade manually:

```bash
helm upgrade --install vprofile ./gitops-Vhelm \
  --namespace gitops-project \
  --create-namespace
```

Run the Helm connection test:

```bash
helm test vprofile -n gitops-project
```

## Configuration (`gitops-Vhelm/values.yaml`)

`gitops-Vhelm/values.yaml` uses **one level of nesting** across eight top-level sections:

- **`app`**: Application image (`image`, `tag`), `replicas`, `containerPort`, `servicePort`, `serviceType`, resource requests/limits, `waitForBackendServices`, HPA (`autoscalingEnabled`, `minReplicas`, `maxReplicas`, `targetCPUUtilizationPercentage`), and PDB (`pdbEnabled`, `pdbMinAvailable`).
- **`db`**: Database image (`image`, `tag`), `replicas`, `containerPort`, `servicePort`, `storageClass` (`gp2`), `storageSize` (`5Gi`), `persistenceEnabled`, `keepOnDelete`, `removeLostFound`, and resource requests/limits.
- **`memcached`**: Cache image (`image`, `tag`), `replicas`, `containerPort`, `servicePort`, and resource requests/limits.
- **`rabbitmq`**: Broker image (`image`, `tag`), `replicas`, `containerPort`, `servicePort`, `managementPort`, `exposeManagementPort`, `defaultUser`, and resource requests/limits.
- **`initcontainers`**: Shared `image` (`busybox`), `tag` (`latest`), and `pullPolicy`. All initContainers execute via `command`.
- **`ingress`**: `enabled`, `className` (`alb`), `scheme` (`internet-facing`), `targetType` (`ip`), `host`, `path`, `pathType`, and `servicePort`.
- **`secrets`**: `existingSecret`, `nameOverride`, `dbRootPassword`, `dbName`, `dbUser`, `dbPassword`, and `rabbitmqPassword`. Override default credentials before deploying to non-dev environments.
- **`dockerregistry`**: `enabled`, `secretName`, `server`, `username`, `password`, and `email`. When `enabled: true`, creates a `kubernetes.io/dockerconfigjson` Secret and attaches `imagePullSecrets` to the `app` and `db` Deployments.

## CI/CD Image Validation Pipeline

The workflow [`.github/workflows/helm-image-validate.yaml`](.github/workflows/helm-image-validate.yaml) (`Validate Helm Image Update`) guards `gitops-Vhelm/values.yaml`:

1. **Pull Requests to `main`** (`opened`, `synchronize`, `reopened`):
   - Compares `.app.image` and `.app.tag` between the PR base commit on `main` and the PR head.
   - Fails if `.app.image` or `.app.tag` is missing/`null`, or if neither changed (enforced for all actors, including `github-actions[bot]`).
   - Runs `helm lint ./gitops-Vhelm` and `helm template`.
2. **Pushes to `main`**:
   - Verifies via the GitHub API that the commit on `main` is associated with a merged Pull Request; fails if `gitops-Vhelm/values.yaml` was modified directly on `main` without merging a PR.
   - Re-validates image/tag changes and Helm chart rendering.
3. **Slack Notifications**:
   - Sends a `PASS` or `FAIL` summary (repository, branch/event, base vs. new `image:tag`, actor, and run link) using the `SLACK_WEBHOOK` repository secret.

### Required GitHub Repository Setup

1. **Repository Secret**: Add `SLACK_WEBHOOK` under **Settings → Secrets and variables → Actions** with your Slack Incoming Webhook URL.
2. **Branch Protection Ruleset on `main`**:
   - Target the default branch (`main`) with an empty **Bypass list** so neither admins nor bots can push directly.
   - Enable **Require a pull request before merging** and **Require status checks to pass** (`check-image-changed`).
   - Upstream CI workflows opening PRs against this repository should authenticate with a PAT or GitHub App token (rather than `GITHUB_TOKEN`) so `pull_request` checks trigger automatically.
