# Etapa 1: Preparacion y compilacion
FROM debian:bookworm-slim AS build

RUN apt-get update && apt-get install -y \
    curl \
    git \
    unzip \
    xz-utils \
    zip \
    libglu1-mesa \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

RUN git clone --depth 1 \
    --branch 3.47.4 \
    https://github.com/flutter/flutter.git \
    /opt/flutter

ENV PATH="/opt/flutter/bin:${PATH}"

RUN flutter config --enable-web
RUN flutter precache --web

WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get --enforce-lockfile

COPY lib ./lib
COPY assets ./assets
COPY web ./web

ARG API_BASE_URL=same-origin
ARG WEB_CONFIG_HASH

RUN --mount=type=secret,id=firebase_web,target=/run/secrets/firebase_web.json,required=true \
    --mount=type=secret,id=geoapify_key,env=GEOAPIFY_KEY,required=true \
    --mount=type=secret,id=carto_key,env=CARTO_KEY,required=true \
    test -n "$WEB_CONFIG_HASH" && \
    test -n "$GEOAPIFY_KEY" && \
    test -n "$CARTO_KEY" && \
    flutter build web --release --no-pub \
    -t lib/main.dart \
    --dart-define=API_BASE_URL="$API_BASE_URL" \
    --dart-define=GEOAPIFY_API_KEY="$GEOAPIFY_KEY" \
    --dart-define=CARTO_API_KEY="$CARTO_KEY" \
    --dart-define-from-file=/run/secrets/firebase_web.json

# Etapa 2: Servidor web
FROM nginx:stable-alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf

COPY --from=build /app/build/web /usr/share/nginx/html

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]