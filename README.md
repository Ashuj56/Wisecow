# Wisecow — Containerization, Kubernetes Deployment, CI/CD & End-to-End TLS Assignment

Containerized deployment of the `wisecow.sh` fortune/cowsay HTTP server on Kubernetes (Minikube on WSL Ubuntu) with automated **GitHub Actions CI/CD** to Docker Hub and **end-to-end TLS encryption** using NGINX without requiring a public domain.

---

## Architecture Diagram

```mermaid
flowchart LR
    Dev["Developer Push (main)"] --> GHA["GitHub Actions (self-hosted WSL Ubuntu)"]
    GHA -->|"1. Build & Push"| DH["Docker Hub (ashuj08/wisecow)"]
    GHA -->|"2. kubectl apply & rollout"| K8S["Minikube (wisecow namespace)"]

    Client["Browser / curl (https://wisecow.localhost)"] -->|"TLS: wisecow-frontend-tls"| Ingress["NGINX Ingress Controller"]
    Ingress -->|"Re-encrypted TLS (verified via wisecow-backend-ca)"| Svc["wisecow-service (ClusterIP :443 -> :8443)"]
    Svc --> Sidecar["nginx-tls Sidecar (:8443, wisecow-tls)"]
    Sidecar -->|"http://127.0.0.1:4499"| App["wisecow Container (non-root UID 10001)"]
```

---

## What We Implemented

| Component | File | Purpose |
| :--- | :--- | :--- |
| **Container Image** | [Dockerfile](Dockerfile) | Non-root `debian:bookworm-slim` image with `bash`, `cowsay`, `fortune-mod`, and `netcat-openbsd` |
| **Build Exclusions** | [.dockerignore](.dockerignore) | Excludes `.git`, `.github`, `k8s`, `certs`, `actions-runner`, and docs from the Docker build context |
| **Git Hygiene** | [.gitignore](.gitignore), [.gitattributes](.gitattributes) | Ignores generated certs, keys, FIFOs, and `actions-runner/`; enforces LF line endings on `*.sh` |
| **NGINX Sidecar Config** | [k8s/nginx-configmap.yaml](k8s/nginx-configmap.yaml) | Configures `nginx-tls` to terminate TLS (`TLSv1.2`/`TLSv1.3`) on port `8443` and proxy to `127.0.0.1:4499` |
| **Kubernetes Workload** | [k8s/deployment.yaml](k8s/deployment.yaml) | 2-replica Deployment with hardened non-root containers (`wisecow` + `nginx-tls`), probes, and resource limits |
| **Kubernetes Service** | [k8s/service.yaml](k8s/service.yaml) | `ClusterIP` service exposing port `443` to `targetPort: 8443` |
| **TLS Ingress** | [k8s/ingress.yaml](k8s/ingress.yaml) | NGINX Ingress routing `wisecow.localhost` with frontend TLS and verified backend HTTPS re-encryption |
| **TLS Cert Automation** | [k8s/generate-tls-secret.sh](k8s/generate-tls-secret.sh) | Generates a local CA, backend/frontend certs, and creates the `wisecow-tls`, `wisecow-backend-ca`, and `wisecow-frontend-tls` secrets |
| **CI/CD Pipeline** | [.github/workflows/ci-cd.yaml](.github/workflows/ci-cd.yaml) | Builds/pushes images to Docker Hub and automatically deploys updates to Minikube |

---

## How We Implemented the Problem Statement & Challenge Goals

### 1. Dockerization
- Built on `debian:bookworm-slim` in [Dockerfile](Dockerfile) with `cowsay`, `fortune-mod`, `netcat-openbsd` (required for `nc -lN`), and `bash`.
- Added `/usr/games` to `PATH` so `wisecow.sh` can resolve `fortune` and `cowsay`.
- Normalized line endings (`sed -i 's/\r$//'`) and created a dedicated non-root user (`wisecow`, UID `10001`) with ownership of `/app` so `wisecow.sh` can create its `response` FIFO safely.

### 2. Kubernetes Deployment & Service Exposure
- Defined a 2-replica `Deployment` in [k8s/deployment.yaml](k8s/deployment.yaml) running with `automountServiceAccountToken: false`, `RuntimeDefault` seccomp profile, `allowPrivilegeEscalation: false`, and `ALL` capabilities dropped.
- Configured TCP readiness/liveness probes on `wisecow` (`4499`) and HTTPS/TCP probes on `nginx-tls` (`8443`).
- Exposed the Pods internally via `wisecow-service` (`ClusterIP`, `443 -> 8443`) in [k8s/service.yaml](k8s/service.yaml) and externally via [k8s/ingress.yaml](k8s/ingress.yaml).

### 3. Challenge Goal 1 — Continuous Integration & Continuous Deployment (CI/CD)
- Implemented [.github/workflows/ci-cd.yaml](.github/workflows/ci-cd.yaml) triggered on pushes to `main` and `workflow_dispatch`:
  - **`build-and-push` job**: Uses Docker Buildx to build and push `${{ secrets.DOCKERHUB_USERNAME }}/wisecow:${{ github.sha }}` and `:latest` to Docker Hub.
  - **`deploy` job**: Runs after `build-and-push` (when `vars.DEPLOY_ENABLED == 'true'`) on the `self-hosted` WSL Ubuntu runner, ensures the `wisecow` namespace exists, applies all `k8s/` manifests, updates the Deployment image to the exact commit SHA, and waits for `kubectl rollout status`.

### 4. Challenge Goal 2 — End-to-End TLS Communication (Without a Domain)
- [k8s/generate-tls-secret.sh](k8s/generate-tls-secret.sh) creates a local Certificate Authority (`ca.crt`) and signs two certificates:
  - **Frontend certificate (`wisecow-frontend-tls`)**: Issued for `DNS:wisecow.localhost` and attached to [k8s/ingress.yaml](k8s/ingress.yaml).
  - **Backend certificate (`wisecow-tls`)**: Issued for `DNS:wisecow-backend` and mounted into the `nginxinc/nginx-unprivileged:stable-alpine` sidecar on port `8443`.
- [k8s/ingress.yaml](k8s/ingress.yaml) enables `backend-protocol: "HTTPS"`, `proxy-ssl-verify: "on"`, `proxy-ssl-name: "wisecow-backend"`, and `proxy-ssl-secret: "wisecow/wisecow-backend-ca"`, ensuring traffic remains encrypted and verified from the client all the way to the Pod.

---

## Quick Start (Minikube on WSL Ubuntu)

1. **Enable Ingress and generate TLS secrets**:
   ```bash
   minikube start
   minikube addons enable ingress
   chmod +x k8s/generate-tls-secret.sh
   ./k8s/generate-tls-secret.sh
   ```
2. **Configure GitHub Repository**:
   - **Secrets**: `DOCKERHUB_USERNAME`, `DOCKERHUB_TOKEN`
   - **Variables**: `DEPLOY_ENABLED` = `true`
   - **Runner**: Start the self-hosted runner in WSL Ubuntu (`~/actions-runner/run.sh`).
3. **Push to `main`** to trigger the CI/CD pipeline, then access `https://wisecow.localhost` (after mapping `$(minikube ip) wisecow.localhost` in `/etc/hosts` or using `curl --cacert certs/ca.crt --resolve wisecow.localhost:443:$(minikube ip) https://wisecow.localhost`).

---

## Result

Accessing `https://wisecow.localhost` over end-to-end TLS serves the Wisecow fortune output in the browser:

```text
 _________________________________________
/ He draweth out the thread of his        \
| verbosity finer than the staple of his  |
| argument. -- William Shakespeare,       |
\ "Love's Labour's Lost"                  /
 -----------------------------------------
        \   ^__^
         \  (oo)\_______
            (__)\       )\/\
                ||----w |
                ||     ||
```
