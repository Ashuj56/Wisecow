#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="wisecow"

mkdir -p certs
cd certs

echo "Generating local Certificate Authority..."

# Generate CA private key
openssl genrsa -out ca.key 4096

# Generate CA certificate
openssl req -x509 -new -nodes \
  -key ca.key \
  -sha256 \
  -days 3650 \
  -out ca.crt \
  -subj "/CN=Wisecow Local CA/O=Wisecow"

echo "Generating backend certificate..."

# Backend private key
openssl genrsa -out backend.key 2048

# Backend CSR
openssl req -new \
  -key backend.key \
  -out backend.csr \
  -subj "/CN=wisecow-backend/O=Wisecow"

# Backend certificate extensions
cat > backend.ext <<EOF
basicConstraints=CA:FALSE
keyUsage=digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:wisecow-backend
EOF

# Sign backend certificate with local CA
openssl x509 -req \
  -in backend.csr \
  -CA ca.crt \
  -CAkey ca.key \
  -CAcreateserial \
  -out backend.crt \
  -days 365 \
  -sha256 \
  -extfile backend.ext

echo "Generating browser-facing certificate..."

openssl genrsa -out frontend.key 2048

openssl req -new \
  -key frontend.key \
  -out frontend.csr \
  -subj "/CN=wisecow.localhost/O=Wisecow"

cat > frontend.ext <<EOF
basicConstraints=CA:FALSE
keyUsage=digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:wisecow.localhost
EOF

openssl x509 -req \
  -in frontend.csr \
  -CA ca.crt \
  -CAkey ca.key \
  -CAcreateserial \
  -out frontend.crt \
  -days 365 \
  -sha256 \
  -extfile frontend.ext

echo "Creating Kubernetes Secrets..."

kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

# Backend TLS Secret for NGINX sidecar
kubectl create secret tls wisecow-tls --namespace="$NAMESPACE" --cert=backend.crt --key=backend.key --dry-run=client -o yaml | kubectl apply -f -

# CA Secret for NGINX Ingress Controller
kubectl create secret generic wisecow-backend-ca --namespace="$NAMESPACE" --from-file=ca.crt=ca.crt --dry-run=client -o yaml | kubectl apply -f -

# Browser-facing TLS Secret for Ingress
kubectl create secret tls wisecow-frontend-tls --namespace="$NAMESPACE" --cert=frontend.crt --key=frontend.key --dry-run=client -o yaml | kubectl apply -f -

echo "Certificate generation and Secret creation completed."

