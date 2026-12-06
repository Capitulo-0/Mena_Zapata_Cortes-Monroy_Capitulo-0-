#!/usr/bin/env bash

set -eo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Cargar configuracion del backend
cd "$ROOT_DIR/backend"

set -a
source .env.local
set +a

# Preparar ruta de Firebase Admin
if command -v cygpath >/dev/null 2>&1; then
    FIREBASE_ADMIN_FILE="$(cygpath -am "$GOOGLE_APPLICATION_CREDENTIALS")"
else
    FIREBASE_ADMIN_FILE="$(cd "$(dirname "$GOOGLE_APPLICATION_CREDENTIALS")" && pwd)/$(basename "$GOOGLE_APPLICATION_CREDENTIALS")"
fi

export FIREBASE_ADMIN_FILE

# Cargar configuracion del frontend
cd "$ROOT_DIR/android"

set -a
source .env.local
set +a

# Validar configuraciones necesarias
test -r "$FIREBASE_ADMIN_FILE"
test -r config/firebase_web.local.json
test -n "${GEOAPIFY_KEY:?Falta GEOAPIFY_KEY}"
test -n "${CARTO_KEY:?Falta CARTO_KEY}"

# Generar hash para la cache de compilacion
WEB_CONFIG_HASH=$(
    {
        printf '%s\0' "$GEOAPIFY_KEY" "$CARTO_KEY"
        cat config/firebase_web.local.json
    } | {
        if command -v sha256sum >/dev/null 2>&1; then
            sha256sum
        else
            shasum -a 256
        fi
    } | cut -d ' ' -f1
)

export WEB_CONFIG_HASH

# Ejecutar Docker Compose
cd "$ROOT_DIR"

if [ "$#" -eq 0 ]; then
    set -- up -d --build
fi

docker compose "$@"