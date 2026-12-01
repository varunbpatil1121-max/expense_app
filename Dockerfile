# ---- Stage 1: build the Flutter web app ----
FROM ghcr.io/cirruslabs/flutter:stable AS build

WORKDIR /app

# Fetch dependencies first so this layer is cached between builds
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
# API address baked into the web app. Empty keeps the default
# (http://localhost:3000, used by Docker Compose). Kubernetes builds with
# --build-arg API_URL=/api so nginx can forward /api to the server Service.
ARG API_URL=""
RUN flutter build web --release --dart-define=API_URL=${API_URL}

# ---- Stage 2: serve the static files with nginx ----
FROM nginx:1.27-alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
