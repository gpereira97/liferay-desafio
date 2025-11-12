#!/bin/bash
set -e

echo "Setting up k3d cluster..."

k3d cluster create app-cluster \
  --agents 2 \
  --port "80:80@loadbalancer" \
  --k3s-arg "--disable=traefik@server:0" \
  --wait

echo "Installing NGINX Ingress..."
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update
helm install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace \
  --wait

echo "Creating namespace..."
kubectl create namespace app-production || true

echo "Creating secrets..."
kubectl create secret generic mysql-secret \
  --from-literal=database=test \
  --from-literal=username=test \
  --from-literal=password=test \
  -n app-production \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Deploying application..."
kubectl apply -k ../k8s/overlays/local/ -n app-production

echo "✅ Setup complete!"
echo "Access: http://localhost/posts"
