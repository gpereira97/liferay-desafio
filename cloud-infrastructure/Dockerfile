# Stage 1: build
FROM node:18-alpine AS builder

# Dependências de compilação
RUN apk add --no-cache python3 make g++

# Diretório de trabalho
WORKDIR /app

# Copia package.json e yarn.lock
COPY package.json yarn.lock ./

# Instala dependências
RUN yarn install --frozen-lockfile

# Copia todo o código
COPY . .

# Compila TypeScript
RUN yarn build

# Stage 2: runtime
FROM node:18-alpine

WORKDIR /app

# Copia apenas o necessário da build
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/package.json ./package.json
COPY --from=builder /app/yarn.lock ./yarn.lock
COPY --from=builder /app/ormconfig.env ./ormconfig.env
COPY --from=builder /app/node_modules ./node_modules

# Instala apenas dependências de produção
RUN yarn install --frozen-lockfile --production

# Variáveis de ambiente padrão
ENV NODE_ENV=production \
    PORT=3000 \
    TYPEORM_SYNCHRONIZE=true

# Usuário não-root
RUN addgroup -g 1001 -S applife && \
    adduser -u 1001 -S applife -G applife
USER 1001

# Porta da aplicação
EXPOSE 3000

# Comando de start
CMD ["sh", "-c", "node_modules/.bin/typeorm migration:run && node dist/index.js"]
