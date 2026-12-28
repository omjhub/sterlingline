# Stage 1: install the Keycloak browser adapter from the lockfile (exact version
# and integrity hash), with install scripts disabled.
FROM node:26-alpine@sha256:5f34ae846dc28d3666d2929d94301a3cf79ca946c36f467525ee869dfb171e33 AS deps
WORKDIR /build
COPY package.json package-lock.json ./
RUN npm ci --ignore-scripts --no-audit --no-fund

# Stage 2: the served image. No Node, no npm, just nginx and static files.
# F05: nginx 1.30 (current stable branch) built to run as uid 101, listening on 8080.
FROM nginxinc/nginx-unprivileged:1.30-alpine@sha256:f5116ed4606f3eb015dd4a8e28cb9b351476dc0ad4bc6e9f93b19cec130cdf03
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY security-headers.conf /etc/nginx/snippets/security-headers.conf
COPY index.html app.js app.css /usr/share/nginx/html/
COPY --from=deps /build/node_modules/keycloak-js/lib/keycloak.js /build/node_modules/keycloak-js/lib/deprecations.js /usr/share/nginx/html/vendor/keycloak-js/
