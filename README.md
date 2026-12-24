# Cow wisdom web server

## Prerequisites

```
sudo apt install fortune-mod cowsay -y
```

## How to use?

1. Run `./wisecow.sh`
2. Point the browser to server port (default 4499)

## What to expect?
![wisecow](https://github.com/nyrahul/wisecow/assets/9133227/8d6bfde3-4a5a-480e-8d55-3fef60300d98)

# Problem Statement
Deploy the wisecow application as a k8s app

## Requirement
1. Create Dockerfile for the image and corresponding k8s manifest to deploy in k8s env. The wisecow service should be exposed as k8s service.
2. Github action for creating new image when changes are made to this repo
3. [Challenge goal]: Enable secure TLS communication for the wisecow app.

## Expected Artifacts
1. Github repo containing the app with corresponding dockerfile, k8s manifest, any other artifacts needed.
2. Github repo with corresponding github action.
3. Github repo should be kept private and the access should be enabled for following github IDs: nyrahul

---

# Deployment & End-to-End TLS Guide

## Architecture
Traffic is encrypted end-to-end without requiring a public domain:
1. **Client -> NGINX Ingress Controller (`wisecow.localhost:443`)**: Secured using `wisecow-frontend-tls`.
2. **NGINX Ingress Controller -> `wisecow-service:443` (`nginx-tls` sidecar on `8443`)**: Re-encrypted and verified against `wisecow-backend-ca` (`proxy-ssl-name: wisecow-backend`) using `wisecow-tls`.
3. **`nginx-tls` sidecar -> `wisecow` container (`127.0.0.1:4499`)**: Proxies locally inside the Pod.

## 1. Build & Test Locally with Docker
```bash
docker build -t wisecow:latest .
docker run --rm -p 4499:4499 wisecow:latest
curl http://localhost:4499
```

## 2. Deploy to Minikube (WSL Ubuntu) with End-to-End TLS
1. **Start Minikube and enable the NGINX Ingress addon**:
   ```bash
   minikube start
   minikube addons enable ingress
   ```
2. **Generate the local CA, certificates, and Kubernetes TLS Secrets**:
   ```bash
   chmod +x k8s/generate-tls-secret.sh
   ./k8s/generate-tls-secret.sh
   ```
   This creates the `wisecow` namespace and the `wisecow-tls`, `wisecow-backend-ca`, and `wisecow-frontend-tls` secrets.
3. **Apply the Kubernetes manifests**:
   ```bash
   kubectl apply -n wisecow -f k8s/nginx-configmap.yaml
   kubectl apply -n wisecow -f k8s/deployment.yaml
   kubectl apply -n wisecow -f k8s/service.yaml
   kubectl apply -n wisecow -f k8s/ingress.yaml
   kubectl rollout status deployment/wisecow -n wisecow
   ```
4. **Verify end-to-end TLS**:
   ```bash
   curl --cacert certs/ca.crt --resolve wisecow.localhost:443:$(minikube ip) https://wisecow.localhost
   ```
   Or add `$(minikube ip) wisecow.localhost` to `/etc/hosts` and open `https://wisecow.localhost` in your browser.

## 3. GitHub Actions CI/CD Setup
Workflow: [ci-cd.yaml](.github/workflows/ci-cd.yaml)

- **Repository Secrets** (`Settings -> Secrets and variables -> Actions -> Secrets`):
  - `DOCKERHUB_USERNAME`: Your Docker Hub username
  - `DOCKERHUB_TOKEN`: Your Docker Hub access token
  - `KUBECONFIG` *(optional, for CD)*: Base64-encoded kubeconfig for a cluster reachable by GitHub Actions
- **Repository Variables** (`Settings -> Secrets and variables -> Actions -> Variables`):
  - `DEPLOY_ENABLED`: Set to `true` to enable the `deploy` job after `build-and-push`

