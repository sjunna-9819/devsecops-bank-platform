# syntax=docker/dockerfile:1
FROM node:26-alpine AS build
WORKDIR /src
COPY package.json package-lock.json ./
# npm ci installs exactly the lockfile; --ignore-scripts blocks malicious install hooks.
RUN npm ci --ignore-scripts
COPY . .
RUN npm test && npm run build

# The official nginx image pins its nginx package, so `apk upgrade` could not patch it and
# the gate blocked on critical CVEs. Alpine's own package gets fixes from the distribution.
FROM alpine:3
RUN apk upgrade --no-cache && apk add --no-cache nginx
COPY nginx.conf /etc/nginx/nginx.conf
COPY --from=build /src/dist /usr/share/nginx/html
USER 10001
EXPOSE 8080
CMD ["nginx", "-e", "stderr", "-g", "daemon off;"]
