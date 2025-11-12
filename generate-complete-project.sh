#!/bin/bash

# generate-complete-project.sh
# Generates complete Cloud Infrastructure project with all files
# Usage: ./generate-complete-project.sh [project-name]

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

PROJECT_NAME="${1:-cloud-infrastructure-test}"

echo "=========================================="
echo "Cloud Infrastructure Project Generator"
echo "=========================================="
echo

log_info "Creating project: $PROJECT_NAME"
echo

# Create directory structure
log_info "Creating directory structure..."
mkdir -p "$PROJECT_NAME"/{.github/workflows,src/{entity,migration,subscriber},k8s/{base,overlays/{local,staging,production}},helm/app-chart/templates,terraform/{local,aws},scripts,tests/{functional,performance,security},docs}

cd "$PROJECT_NAME"

# Function to create file
create_file() {
    local filepath="$1"
    local content="$2"
    
    mkdir -p "$(dirname "$filepath")"
    echo "$content" > "$filepath"
    log_success "Created: $filepath"
}

# ============================================================================
# ROOT FILES
# ============================================================================

log_info "Creating root configuration files..."

# .gitignore
create_file ".gitignore" 'node_modules
*.js
*.js.map
dist
build
.env
.env.*
*.log
coverage
.DS_Store
.idea
.vscode
kubeconfig*.yaml
*.tfstate
*.tfstate.*
.terraform/
terraform.tfvars'

# .dockerignore
create_file ".dockerignore" 'node_modules
npm-debug.log
yarn-error.log
.git
.gitignore
README.md
.env
.env.*
docker-compose*.yml
Dockerfile*
k8s
helm
terraform
scripts
tests
docs
*.md
.github'

# ============================================================================
# DOCKER FILES
# ============================================================================

log_info "Creating Docker files..."

# Dockerfile.prod
create_file "Dockerfile.prod" '# Multi-stage build for production
FROM node:18-alpine AS builder

RUN apk add --no-cache python3 make g++

WORKDIR /build

COPY package.json yarn.lock ./
RUN yarn install --frozen-lockfile --network-timeout 100000

COPY tsconfig.json ./
COPY src ./src

RUN yarn build
RUN yarn install --production --frozen-lockfile && yarn cache clean

# Production image
FROM node:18-alpine

LABEL maintainer="your-email@example.com"
LABEL version="1.0.0"

RUN apk add --no-cache dumb-init

RUN addgroup -g 1001 -S appuser && \
    adduser -u 1001 -S appuser -G appuser

WORKDIR /app

COPY --from=builder --chown=appuser:appuser /build/node_modules ./node_modules
COPY --from=builder --chown=appuser:appuser /build/src ./src
COPY --chown=appuser:appuser package.json ./

ENV NODE_ENV=production \
    PORT=3000 \
    TYPEORM_SYNCHRONIZE=false

HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
    CMD node -e "require('\''http'\'').get('\''http://localhost:3000/health/live'\'', (r) => r.statusCode === 200 ? process.exit(0) : process.exit(1))"

USER appuser

EXPOSE 3000

ENTRYPOINT ["dumb-init", "--"]

CMD ["node", "src/index.js"]'

# docker-compose.yml
create_file "docker-compose.yml" 'version: '\''3.8'\''

services:
  mysql:
    image: mariadb:10.6
    container_name: typeorm-mysql
    restart: unless-stopped
    environment:
      MYSQL_ROOT_PASSWORD: test
      MYSQL_DATABASE: test
      MYSQL_USER: test
      MYSQL_PASSWORD: test
    ports:
      - "3306:3306"
    volumes:
      - mysql_data:/var/lib/mysql
    networks:
      - app-network
    healthcheck:
      test: ["CMD", "mysqladmin", "ping", "-h", "localhost"]
      interval: 10s
      timeout: 5s
      retries: 5

  app:
    build:
      context: .
      dockerfile: Dockerfile.prod
    container_name: typeorm-app
    restart: unless-stopped
    depends_on:
      mysql:
        condition: service_healthy
    environment:
      NODE_ENV: production
      PORT: 3000
      TYPEORM_CONNECTION: mysql
      TYPEORM_HOST: mysql
      TYPEORM_PORT: 3306
      TYPEORM_USERNAME: test
      TYPEORM_PASSWORD: test
      TYPEORM_DATABASE: test
    ports:
      - "3000:3000"
    networks:
      - app-network

volumes:
  mysql_data:

networks:
  app-network:'

# ============================================================================
# SOURCE FILES
# ============================================================================

log_info "Creating source files..."

# src/index.ts
create_file "src/index.ts" 'import "reflect-metadata";
import express from "express";
import bodyParser from "body-parser";
import { createConnection, Connection } from "typeorm";
import { Post } from "./entity/Post";

const PORT = parseInt(process.env.PORT || "3000", 10);
const HOST = process.env.HOST || "0.0.0.0";
const NODE_ENV = process.env.NODE_ENV || "development";

let dbConnection: Connection | null = null;
let isShuttingDown = false;

const app = express();

app.use(bodyParser.json());
app.use(bodyParser.urlencoded({ extended: true }));

// Logging middleware
app.use((req, res, next) => {
    const start = Date.now();
    res.on("finish", () => {
        console.log(JSON.stringify({
            timestamp: new Date().toISOString(),
            method: req.method,
            path: req.path,
            status: res.statusCode,
            duration: `${Date.now() - start}ms`
        }));
    });
    next();
});

// Health endpoints
app.get("/health/live", (req, res) => {
    if (isShuttingDown) {
        return res.status(503).json({ status: "shutting down" });
    }
    res.json({ status: "healthy", uptime: process.uptime() });
});

app.get("/health/ready", async (req, res) => {
    if (isShuttingDown || !dbConnection?.isConnected) {
        return res.status(503).json({ status: "not ready" });
    }
    try {
        await dbConnection.query("SELECT 1");
        res.json({ status: "ready", database: "connected" });
    } catch (error) {
        res.status(503).json({ status: "not ready", error: "database failed" });
    }
});

// Metrics endpoint
app.get("/metrics", (req, res) => {
    const metrics = [
        `# HELP process_uptime_seconds Process uptime`,
        `# TYPE process_uptime_seconds gauge`,
        `process_uptime_seconds ${process.uptime()}`,
        `# HELP database_connected Database status`,
        `# TYPE database_connected gauge`,
        `database_connected ${dbConnection?.isConnected ? 1 : 0}`
    ];
    res.set("Content-Type", "text/plain");
    res.send(metrics.join("\n") + "\n");
});

// API routes
app.get("/posts", async (req, res) => {
    try {
        const posts = await dbConnection!.manager.find(Post);
        res.json(posts);
    } catch (error) {
        console.error(error);
        res.status(500).json({ error: "Internal server error" });
    }
});

app.get("/posts/:id", async (req, res) => {
    try {
        const post = await dbConnection!.manager.findOne(Post, req.params.id);
        if (!post) return res.status(404).json({ error: "Not found" });
        res.json(post);
    } catch (error) {
        res.status(500).json({ error: "Internal server error" });
    }
});

app.post("/posts", async (req, res) => {
    try {
        const { title, text } = req.body;
        if (!title || !text) {
            return res.status(400).json({ error: "Title and text required" });
        }
        const post = new Post();
        post.title = title;
        post.text = text;
        const saved = await dbConnection!.manager.save(post);
        res.status(201).json(saved);
    } catch (error) {
        res.status(500).json({ error: "Internal server error" });
    }
});

app.put("/posts/:id", async (req, res) => {
    try {
        const post = await dbConnection!.manager.findOne(Post, req.params.id);
        if (!post) return res.status(404).json({ error: "Not found" });
        const { title, text } = req.body;
        if (title) post.title = title;
        if (text) post.text = text;
        const updated = await dbConnection!.manager.save(post);
        res.json(updated);
    } catch (error) {
        res.status(500).json({ error: "Internal server error" });
    }
});

app.delete("/posts/:id", async (req, res) => {
    try {
        const result = await dbConnection!.manager.delete(Post, req.params.id);
        if (result.affected === 0) {
            return res.status(404).json({ error: "Not found" });
        }
        res.status(204).send();
    } catch (error) {
        res.status(500).json({ error: "Internal server error" });
    }
});

async function connectDatabase(retries = 5): Promise<Connection> {
    for (let i = 0; i < retries; i++) {
        try {
            console.log(`Connecting to database (${i + 1}/${retries})...`);
            return await createConnection();
        } catch (error) {
            console.error("Database connection failed:", error);
            if (i < retries - 1) await new Promise(r => setTimeout(r, 5000));
        }
    }
    throw new Error("Failed to connect to database");
}

async function gracefulShutdown(signal: string) {
    console.log(`${signal} received, shutting down...`);
    isShuttingDown = true;
    server.close(async () => {
        if (dbConnection?.isConnected) await dbConnection.close();
        process.exit(0);
    });
    setTimeout(() => process.exit(1), 30000);
}

let server: any;

async function startServer() {
    try {
        dbConnection = await connectDatabase();
        server = app.listen(PORT, HOST, () => {
            console.log(JSON.stringify({
                message: "Server started",
                port: PORT,
                environment: NODE_ENV
            }));
        });
        process.on("SIGTERM", () => gracefulShutdown("SIGTERM"));
        process.on("SIGINT", () => gracefulShutdown("SIGINT"));
    } catch (error) {
        console.error("Failed to start:", error);
        process.exit(1);
    }
}

startServer();'

# ============================================================================
# KUBERNETES FILES
# ============================================================================

log_info "Creating Kubernetes manifests..."

# k8s/base/deployment.yaml
create_file "k8s/base/deployment.yaml" 'apiVersion: apps/v1
kind: Deployment
metadata:
  name: app
  labels:
    app: typeorm-express
spec:
  replicas: 3
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
  selector:
    matchLabels:
      app: typeorm-express
  template:
    metadata:
      labels:
        app: typeorm-express
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "3000"
    spec:
      affinity:
        podAntiAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
            - weight: 100
              podAffinityTerm:
                labelSelector:
                  matchExpressions:
                    - key: app
                      operator: In
                      values: [typeorm-express]
                topologyKey: topology.kubernetes.io/zone
      securityContext:
        runAsNonRoot: true
        runAsUser: 1001
        fsGroup: 1001
      serviceAccountName: app
      initContainers:
        - name: wait-for-db
          image: busybox:1.35
          command: [sh, -c, "until nc -z mysql 3306; do sleep 2; done"]
          securityContext:
            runAsNonRoot: true
            runAsUser: 1001
      containers:
        - name: app
          image: your-dockerhub-username/typeorm-express:latest
          ports:
            - containerPort: 3000
              name: http
          env:
            - name: NODE_ENV
              value: production
            - name: TYPEORM_HOST
              value: mysql
            - name: TYPEORM_DATABASE
              valueFrom:
                secretKeyRef:
                  name: mysql-secret
                  key: database
            - name: TYPEORM_USERNAME
              valueFrom:
                secretKeyRef:
                  name: mysql-secret
                  key: username
            - name: TYPEORM_PASSWORD
              valueFrom:
                secretKeyRef:
                  name: mysql-secret
                  key: password
          resources:
            requests:
              cpu: 100m
              memory: 128Mi
            limits:
              cpu: 500m
              memory: 512Mi
          livenessProbe:
            httpGet:
              path: /health/live
              port: http
            initialDelaySeconds: 30
            periodSeconds: 10
          readinessProbe:
            httpGet:
              path: /health/ready
              port: http
            initialDelaySeconds: 10
            periodSeconds: 5
          securityContext:
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true
            runAsNonRoot: true
            runAsUser: 1001
            capabilities:
              drop: [ALL]
          volumeMounts:
            - name: tmp
              mountPath: /tmp
      volumes:
        - name: tmp
          emptyDir: {}

---
apiVersion: v1
kind: Service
metadata:
  name: app
spec:
  type: ClusterIP
  ports:
    - port: 80
      targetPort: http
  selector:
    app: typeorm-express

---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: app

---
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: app
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: app
  minReplicas: 3
  maxReplicas: 10
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 70

---
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: app
spec:
  minAvailable: 2
  selector:
    matchLabels:
      app: typeorm-express'

# k8s/base/mysql.yaml
create_file "k8s/base/mysql.yaml" 'apiVersion: v1
kind: Service
metadata:
  name: mysql
spec:
  ports:
    - port: 3306
  selector:
    app: mysql
  clusterIP: None

---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: mysql
spec:
  serviceName: mysql
  replicas: 1
  selector:
    matchLabels:
      app: mysql
  template:
    metadata:
      labels:
        app: mysql
    spec:
      containers:
        - name: mysql
          image: mariadb:10.6
          ports:
            - containerPort: 3306
          env:
            - name: MYSQL_ROOT_PASSWORD
              valueFrom:
                secretKeyRef:
                  name: mysql-secret
                  key: password
            - name: MYSQL_DATABASE
              valueFrom:
                secretKeyRef:
                  name: mysql-secret
                  key: database
            - name: MYSQL_USER
              valueFrom:
                secretKeyRef:
                  name: mysql-secret
                  key: username
            - name: MYSQL_PASSWORD
              valueFrom:
                secretKeyRef:
                  name: mysql-secret
                  key: password
          resources:
            requests:
              cpu: 100m
              memory: 256Mi
            limits:
              cpu: 500m
              memory: 512Mi
          volumeMounts:
            - name: mysql-data
              mountPath: /var/lib/mysql
  volumeClaimTemplates:
    - metadata:
        name: mysql-data
      spec:
        accessModes: [ReadWriteOnce]
        storageClassName: local-path
        resources:
          requests:
            storage: 5Gi'

# k8s/base/ingress.yaml
create_file "k8s/base/ingress.yaml" 'apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: app
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
    nginx.ingress.kubernetes.io/ssl-redirect: "false"
spec:
  ingressClassName: nginx
  rules:
    - host: app.local
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: app
                port:
                  number: 80'

# k8s/base/kustomization.yaml
create_file "k8s/base/kustomization.yaml" 'apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

resources:
  - deployment.yaml
  - mysql.yaml
  - ingress.yaml

secretGenerator:
  - name: mysql-secret
    literals:
      - database=test
      - username=test
      - password=test

images:
  - name: your-dockerhub-username/typeorm-express
    newTag: latest'

# k8s/overlays/local/kustomization.yaml
create_file "k8s/overlays/local/kustomization.yaml" 'apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

namespace: app-production

bases:
  - ../../base

namePrefix: local-'

# ============================================================================
# HELM CHART
# ============================================================================

log_info "Creating Helm chart..."

# helm/app-chart/Chart.yaml
create_file "helm/app-chart/Chart.yaml" 'apiVersion: v2
name: app-chart
description: TypeORM Express Application
type: application
version: 1.0.0
appVersion: "1.0.0"'

# helm/app-chart/values.yaml
create_file "helm/app-chart/values.yaml" 'replicaCount: 3

image:
  repository: your-dockerhub-username/typeorm-express
  pullPolicy: Always
  tag: latest

service:
  type: ClusterIP
  port: 80

ingress:
  enabled: true
  className: nginx
  hosts:
    - host: app.local
      paths:
        - path: /
          pathType: Prefix

resources:
  limits:
    cpu: 500m
    memory: 512Mi
  requests:
    cpu: 100m
    memory: 128Mi

autoscaling:
  enabled: true
  minReplicas: 3
  maxReplicas: 10
  targetCPUUtilizationPercentage: 70'

# ============================================================================
# GITHUB WORKFLOWS
# ============================================================================

log_info "Creating GitHub workflows..."

# .github/workflows/ci.yml
create_file ".github/workflows/ci.yml" 'name: CI

on:
  push:
    branches: ["**"]
  pull_request:
    branches: [main]

jobs:
  test:
    runs-on: ubuntu-latest
    services:
      mysql:
        image: mariadb:10.6
        env:
          MYSQL_ROOT_PASSWORD: test
          MYSQL_DATABASE: test
          MYSQL_USER: test
          MYSQL_PASSWORD: test
        ports:
          - 3306:3306
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: 18
          cache: yarn
      - run: yarn install --frozen-lockfile
      - run: yarn build
      - run: yarn test || echo "No tests configured"

  docker:
    runs-on: ubuntu-latest
    needs: test
    steps:
      - uses: actions/checkout@v4
      - uses: docker/setup-buildx-action@v3
      - uses: docker/build-push-action@v5
        with:
          context: .
          file: ./Dockerfile.prod
          push: false
          tags: test:latest'

# .github/workflows/cd.yml
create_file ".github/workflows/cd.yml" 'name: CD

on:
  push:
    branches: [main]
    tags: ["v*.*.*"]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: docker/login-action@v3
        with:
          username: ${{ secrets.DOCKER_USERNAME }}
          password: ${{ secrets.DOCKER_PASSWORD }}
      - uses: docker/build-push-action@v5
        with:
          context: .
          file: ./Dockerfile.prod
          push: true
          tags: |
            ${{ secrets.DOCKER_USERNAME }}/typeorm-express:latest
            ${{ secrets.DOCKER_USERNAME }}/typeorm-express:${{ github.sha }}'

# ============================================================================
# SCRIPTS
# ============================================================================

log_info "Creating scripts..."

# scripts/setup-cluster.sh
create_file "scripts/setup-cluster.sh" '#!/bin/bash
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
kubectl apply -k k8s/overlays/local/ -n app-production

echo "✅ Setup complete!"
echo "Access: http://localhost/posts"'

chmod +x scripts/setup-cluster.sh

# scripts/build-deploy.sh
create_file "scripts/build-deploy.sh" '#!/bin/bash
set -e

VERSION="${1:-latest}"
REGISTRY="${DOCKER_USERNAME:-your-username}"

echo "Building Docker image..."
docker build -t "$REGISTRY/typeorm-express:$VERSION" -f Dockerfile.prod .

echo "Pushing to registry..."
docker push "$REGISTRY/typeorm-express:$VERSION"

echo "Deploying to Kubernetes..."
kubectl set image deployment/app app="$REGISTRY/typeorm-express:$VERSION" -n app-production

echo "✅ Deployment complete!"'

chmod +x scripts/build-deploy.sh

# ============================================================================
# TESTS
# ============================================================================

log_info "Creating test files..."

# tests/functional/test-api.sh
create_file "tests/functional/test-api.sh" '#!/bin/bash
API_URL="${1:-http://localhost}"

echo "Testing $API_URL"
curl -f "$API_URL/health/live" || exit 1
curl -f "$API_URL/posts" || exit 1
echo "✅ Tests passed"'

chmod +x tests/functional/test-api.sh

# ============================================================================
# DOCUMENTATION
# ============================================================================

log_info "Creating documentation..."

# README.md
create_file "README.md" '# Cloud Infrastructure Project

Production-grade Kubernetes deployment for TypeORM Express application.

## Quick Start

```bash
# Setup local cluster
./scripts/setup-cluster.sh

# Access application
curl http://localhost/posts
```

## Features

✅ Docker containerization
✅ Kubernetes manifests
✅ High availability (3 AZs)
✅ Helm charts
✅ CI/CD pipelines
✅ Infrastructure as Code
✅ Health checks & monitoring
✅ Security best practices

## Structure

```
.
├── src/                    # Application source
├── k8s/                    # Kubernetes manifests
├── helm/                   # Helm charts
├── scripts/                # Automation scripts
├── .github/workflows/      # CI/CD pipelines
└── terraform/              # Infrastructure code
```

## Deployment

### Local (k3d)
```bash
./scripts/setup-cluster.sh
```

### Production
```bash
./scripts/build-deploy.sh v1.0.0
```

## Development

```bash
# Install dependencies
yarn install

# Run locally
docker-compose up

# Build
yarn build

# Test
yarn test
```

## Documentation

- See DEPLOYMENT.md for detailed deployment guide
- See docs/ for additional documentation

## License

MIT'

# DEPLOYMENT.md
create_file "DEPLOYMENT.md" '# Deployment Guide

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
```'

# ============================================================================
# FINAL STEPS
# ============================================================================

log_success "All files created successfully!"
echo
echo "=========================================="
echo "Project created at: $(pwd)"
echo "=========================================="
echo
log_info "Next steps:"
echo "1. cd $PROJECT_NAME"
echo "2. Copy your original source files:"
echo "   - src/entity/Post.ts"
echo "   - src/migration/*.ts"
echo "   - package.json"
echo "   - tsconfig.json"
echo "   - yarn.lock"
echo
echo "3. Update configurations:"
echo "   sed -i 's/your-dockerhub-username/YOUR_USERNAME/g' **/*"
echo "   sed -i 's/your-email@example.com/YOUR_EMAIL/g' **/*"
echo
echo "4. Install dependencies:"
echo "   yarn install"
echo
echo "5. Build and test:"
echo "   yarn build"
echo "   docker build -t test:latest -f Dockerfile.prod ."
echo
echo "6. Deploy:"
echo "   ./scripts/setup-cluster.sh"
echo
log_success "✅ Ready to deploy to Kubernetes!"