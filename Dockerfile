# Etapa 1: Builder
FROM node:18-alpine AS builder
WORKDIR /app
COPY package*.json ./
RUN npm ci --only=production # Instala solo dependencias de prod
COPY . .

# Etapa 2: Runner (Imagen final ligera)
FROM node:18-alpine
WORKDIR /app
COPY --from=builder /app /app
EXPOSE 3000

# Buena práctica de seguridad: No correr como root
USER node 
CMD ["npm", "start"]