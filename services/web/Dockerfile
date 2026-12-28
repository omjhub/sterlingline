# Stage 1: install the Keycloak browser adapter from the lockfile (exact version
# and integrity hash), with install scripts disabled.
FROM node:26-alpine AS deps
WORKDIR /build
COPY package.json package-lock.json ./
RUN npm ci --ignore-scripts --no-audit --no-fund

# Stage 2: the served image. No Node, no npm, just nginx and static files.
FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY index.html app.js app.css /usr/share/nginx/html/
COPY --from=deps /build/node_modules/keycloak-js/lib/keycloak.js /build/node_modules/keycloak-js/lib/deprecations.js /usr/share/nginx/html/vendor/keycloak-js/
