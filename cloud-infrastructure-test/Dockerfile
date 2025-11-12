# 1. Usar a imagem oficial do Node.js
FROM node:18-alpine 

# 2. Instalar dependências de compilação do TypeScript
RUN apk add --no-cache python3 make g++

# 3. Definir o diretório de trabalho dentro do container
WORKDIR /app

# 4. Copiar o package.json e yarn.lock para o container
COPY package.json yarn.lock ./

# 5. Instalar as dependências da aplicação
RUN yarn install

# 6. Copiar o restante dos arquivos da aplicação para o container
COPY . .

# 7. Executar as migrations para configurar o banco de dados
CMD yarn typeorm migration:run && yarn start

# 8. Criar usuário não-root para rodar a aplicação
RUN addgroup -g 1001 -S applife && \
    adduser -u 1001 -S applife -G applife

# 9. Definir o diretório de trabalho dentro do container
WORKDIR /app

# 10. Definir variáveis de ambiente
ENV NODE_ENV=production \
    PORT=3000 \
    TYPEORM_SYNCHRONIZE=false 

# Criar diretório gravável para Yarn cache
#RUN mkdir -p /tmp/.yarn-cache

# 11. Dando permissão ao usuario 
RUN chown -R applife:applife /app/node_modules /app/src

# 12. Healthcheck para o container
HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
    CMD node -e "require('http').get('http://localhost:3000/health/live', (r) => r.statusCode === 200 ? process.exit(0) : process.exit(1))"

## 13. Rodar a aplicação como usuário não-root
USER applife

# 14. Expor a porta que a aplicação vai utilizar
EXPOSE 3000