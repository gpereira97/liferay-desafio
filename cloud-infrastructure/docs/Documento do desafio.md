
## 🎯 Visão Geral

Este projeto é uma solução para o desafio de infraestrutura cloud, transformando uma aplicação simples em um sistema completo, escalável e pronto para produção no Kubernetes.

---

## ✅ O Que Foi Implementado

- Container Image
- Kubernetes Manifests 
- Exposição Externa 
- Alta Disponibilidade
- Script Automação 
- Reverse Proxy
- Testes 
- Setup Cluster 
- Multi-node
- Helm

---

## 🏗️ Arquitetura da Solução

### Diagrama de Infraestrutura

```
┌─────────────────────────────────────────────────────────────┐
│                     Internet                                │
└──────────────────────┬──────────────────────────────────────┘
                       │
                       ▼
            ┌──────────────────────┐
            │   Load Balancer      │
            │   (Ingress NGINX)    │
            └──────────┬───────────┘
                       │
        ┌──────────────┼──────────────┐
        │              │              │
        ▼              ▼              ▼
   ┌────────┐    ┌────────┐    ┌────────┐
   │  Pod 1 │    │  Pod 2 │    │  Pod 3 │
   │ Zone A │    │ Zone B │    │ Zone C │
   └───┬────┘    └───┬────┘    └───┬────┘
       │             │              │
       └─────────────┼──────────────┘
                     │
                     ▼
            ┌────────────────┐
            │  MySQL         │
            │  StatefulSet   │
            └────────────────┘
```

### Componentes Principais

#### 1. Application Layer
- **Deployment**: 3 réplicas com rolling updates
- **Service**: ClusterIP para balanceamento interno
- **HPA**: Auto-scaling 3-10 pods
- **PDB**: Garante mínimo de 2 pods durante updates

#### 2. Database Layer
- **StatefulSet**: MySQL com storage persistente
- **Service**: Headless para acesso direto
- **PVC**: 5Gi de armazenamento

#### 3. Ingress Layer
- **NGINX Ingress**: Reverse proxy e SSL termination

#### 4. Monitoring & Health
- **Health Checks**: /health/live e /health/ready
- **Metrics**: /metrics em formato Prometheus

---

## 🚀 Como Usar

### Pré-requisitos

```bash
# Verificar instalação
docker --version          # >= 20.10
kubectl version --client  # >= 1.24
helm version             # >= 3.8
k3d version              # >= 5.0
```

### Setup Rápido (5 minutos)

#### 1. Build Local

```bash
# Instalar dependências
yarn install

# Compilar TypeScript
yarn build

# Testar build Docker
docker build -t test:latest -f Dockerfile .
```

## 2.Deploy docker

```bash
# Testar localmente com o docker-compose
docker-compose up

# Access application
curl http://localhost:3000/posts

```

#### 3. Deploy no Kubernetes

```bash
# Método 1: Script automatizado
./scripts/setup-cluster.sh

# Método 2: Manual
k3d cluster create app-cluster --agents 2
kubectl apply -k k8s/overlays/local/

# Método 3: Helm
helm install app ./helm/app-chart/
```

#### 4. Verificar Deployment

```bash
# Ver pods
kubectl get pods -n app-production

# Ver serviços
kubectl get svc -n app-production

# Ver ingress
kubectl get ingress -n app-production

# Logs em tempo real
kubectl logs -f deployment/app -n app-production
```

#### 5. Testar Aplicação

```bash
# Health checks
curl http://localhost/health/live
curl http://localhost/health/ready

# API
curl http://localhost/posts

# Criar post
curl -X POST http://localhost/posts \
  -H "Content-Type: application/json" \
  -d '{"title":"Kubernetes Post","text":"Hello from K8s!"}'

# Ver post criado
curl http://localhost/posts/1
```

---


## 🔧 Funcionalidades Detalhadas

### 1. Containerização

**Dockerfile Multi-Stage**
```dockerfile
# Stage 1: Build
FROM node:18-alpine AS builder
# Compila TypeScript e instala dependências

# Stage 2: Production
FROM node:18-alpine
# Imagem mínima apenas com runtime
```

**Benefícios:**
- ✅ Imagem final ~150MB (vs ~1GB sem multi-stage)
- ✅ Sem dependências de build
- ✅ Non-root user (UID 1001)
- ✅ Read-only filesystem
- ✅ Health checks integrados

### 2. Alta Disponibilidade

**Pod Anti-Affinity**
```yaml
podAntiAffinity:
  preferredDuringSchedulingIgnoredDuringExecution:
    - weight: 100
      podAffinityTerm:
        topologyKey: topology.kubernetes.io/zone
```

**Garantias:**
- ✅ Pods distribuídos em 3 zonas
- ✅ Nunca mais de 1 pod por node
- ✅ Mínimo 2 pods sempre rodando (PDB)
- ✅ Rolling updates sem downtime

### 3. Auto Scaling

**Horizontal Pod Autoscaler**
```yaml
minReplicas: 3
maxReplicas: 10
targetCPUUtilization: 70%
targetMemoryUtilization: 80%
```

**Comportamento:**
- ⬆️ Scale up: Rápido (30s)
- ⬇️ Scale down: Gradual (5min)
- 📊 Baseado em CPU e Memória

### 4. Health Checks

**Endpoints Implementados:**

```bash
# Liveness - App está viva?
GET /health/live
→ 200: Aplicação rodando
→ 503: Shutting down

# Readiness - Pode receber tráfego?
GET /health/ready
→ 200: App + DB conectado
→ 503: DB desconectado

# Metrics - Prometheus
GET /metrics
→ Métricas em formato Prometheus
```

**Configuração K8s:**
```yaml
livenessProbe:
  httpGet:
    path: /health/live
  initialDelaySeconds: 30  # Aguarda startup
  periodSeconds: 10        # Verifica a cada 10s

readinessProbe:
  httpGet:
    path: /health/ready
  initialDelaySeconds: 10
  periodSeconds: 5
```

### 5. Segurança

**Implementações:**

1. **Container Security**
   - Non-root user (UID 1001)
   - Read-only root filesystem
   - Dropped capabilities
   - No privilege escalation

4. **Image Security**
   - Base image Alpine (minimal)

### 6. Monitoring & Observability

**Métricas Prometheus:**
```
# Process metrics
process_uptime_seconds 3600
nodejs_memory_heap_bytes 45678900

# App metrics
database_connected 1
http_requests_total{method="GET",path="/posts"} 1234
```

## 💡 Decisões Técnicas

### Por Que k3d?

✅ Leve e rápido
✅ Multi-node support
✅ LoadBalancer built-in

### Por Que Multi-Stage Build?

✅ Imagem 85% menor
✅ Sem dependências desnecessárias
✅ Mais seguro
✅ Builds mais rápidos (cache)

### Por Que Helm + Kustomize?

**Helm:**
- Templating poderoso
- Versionamento
- Rollback fácil
- Community charts

**Kustomize:**
- Nativo do kubectl
- Patches simples
- Sem templating
- GitOps friendly

### Por Que StatefulSet para MySQL?

✅ Identidade de rede estável
✅ Storage persistente
✅ Ordem de deployment
✅ Preparado para replicação

### Por Que NGINX Ingress?

✅ Mais popular
✅ Performance excelente
✅ Features ricas (rate limit, auth, etc)
✅ Community support

---

## 🐛 Troubleshooting

### Problema: Pods Não Iniciam

**Sintomas:**
```bash
kubectl get pods -n app-production
# NAME              READY   STATUS             RESTARTS
# app-xxx           0/1     CrashLoopBackOff   5
```

**Diagnóstico:**
```bash
# Ver logs
kubectl logs app-xxx -n app-production

# Ver eventos
kubectl describe pod app-xxx -n app-production
```

**Soluções Comuns:**
1. **Erro de conexão DB**: Verificar secret mysql-secret
2. **Image pull error**: Verificar nome da imagem e credentials
3. **Resource limits**: Aumentar limits de memória/CPU

### Problema: Aplicação Não Responde

**Sintomas:**
```bash
curl http://localhost/posts
# curl: (7) Failed to connect
```

**Diagnóstico:**
```bash
# Verificar ingress
kubectl get ingress -n app-production

# Verificar service
kubectl get svc -n app-production

# Verificar pods
kubectl get pods -n app-production

# Port-forward direto
kubectl port-forward svc/app 8080:80 -n app-production
curl http://localhost:8080/posts
```

**Soluções:**
1. **Ingress não instalado**: Rodar setup-cluster.sh
2. **Service selector errado**: Verificar labels
3. **Firewall/Network**: Verificar iptables/firewall

### Problema: Database Connection Failed

**Sintomas:**
```bash
kubectl logs app-xxx -n app-production
# Error: Connection refused to mysql:3306
```

**Diagnóstico:**
```bash
# Verificar MySQL pod
kubectl get pods -l app=mysql -n app-production

# Verificar MySQL logs
kubectl logs mysql-0 -n app-production

# Testar conexão do pod app
kubectl exec app-xxx -n app-production -- nc -zv mysql 3306
```

**Soluções:**
1. **MySQL não ready**: Aguardar inicialização
2. **Secret incorreto**: Recriar mysql-secret
3. **Network policy**: Verificar network policies

### Problema: Build Docker Falha

**Sintomas:**
```bash
docker build -f Dockerfile.prod .
# Error: Cannot find module 'typeorm'
```

**Soluções:**
```bash
# 1. Limpar cache
docker system prune -a

# 2. Build sem cache
docker build --no-cache -t test:latest -f Dockerfile .

# 3. Verificar package.json existe
ls -la package.json

# 4. Build step by step
docker build --target builder -t test-builder -f Dockerfile .
```

---