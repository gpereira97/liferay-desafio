# Deployment Guide

## Prerequisites

- Docker 20.10+
- kubectl 1.24+
- Helm 3.8+
- k3d/kind/minikube

## Local Deployment

```bash
# 1. Create cluster
./scripts/setup-cluster.sh

# 2. Verify
kubectl get pods -n app-production

# 3. Access
curl http://localhost/posts
```

## Production Deployment

```bash
# 1. Build and push image
docker build -t username/typeorm-express:v1.0.0 -f Dockerfile.prod .
docker push username/typeorm-express:v1.0.0

# 2. Deploy with Helm
helm upgrade --install app ./helm/app-chart/ \
  --namespace app-production \
  --set image.tag=v1.0.0

# 3. Verify
kubectl rollout status deployment/app -n app-production
```

## Troubleshooting

```bash
# Check pods
kubectl get pods -n app-production

# View logs
kubectl logs -f deployment/app -n app-production

# Describe resources
kubectl describe deployment app -n app-production
```
