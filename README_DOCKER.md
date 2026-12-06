# Capítulo 0 — Docker

Docker permite ejecutar Capítulo 0 en su versión web mediante un único comando, sin instalar Flutter, Java, Maven, Nginx ni Cloudflared directamente en el equipo anfitrión. Esta alternativa conserva el método tradicional de desarrollo y mantiene las integraciones existentes con Neon, Firebase y las demás APIs del proyecto.

## Arquitectura Docker

Docker Compose administra tres contenedores conectados mediante la red `capitulo0_default`:

| Servicio | Función |
|---|---|
| `backend` | Compila y ejecuta la API REST con Java 25, Maven y Spring Boot. |
| `frontend` | Compila Flutter Web (3.47.4) y sirve la aplicación mediante Nginx. |
| `cloudflared` | Genera un túnel público HTTPS temporal para acceder desde otros dispositivos. |

```text
Navegador / celular
        │ HTTPS
        ▼
Cloudflare Quick Tunnel
        │
        ▼
┌──────────── Red interna de Docker ────────────┐
│ cloudflared                                   │
│      │ frontend:80                           │
│      ▼                                        │
│ Flutter Web + Nginx                           │
│      │ /api/ → backend:8080                   │
│      ▼                                        │
│ Spring Boot                                  │
└──────┼────────────────────────────────────────┘
       ▼
Neon PostgreSQL y servicios externos
```

Nginx actúa como proxy inverso para las solicitudes `/api/`. El frontend utiliza `API_BASE_URL=same-origin`, lo que permite acceder a la aplicación y a su API desde un mismo dominio sin modificar CORS ni recompilar Flutter cada vez que cambia la URL del túnel.

El puerto del backend no se publica directamente en el equipo anfitrión. Las credenciales privadas de Firebase Admin se montan en modo de solo lectura y la configuración web se entrega durante la compilación mediante Build Secrets. Estas medidas complementan la seguridad existente, sin sustituir la autenticación ni la autorización del backend. Las claves utilizadas por Flutter Web pueden ser visibles en el navegador y deben restringirse adecuadamente.

## Requisitos previos

- Docker Desktop en ejecución o Docker Engine con Docker Compose v2 o posterior.
- Git y Bash (Git Bash en Windows).
- Repositorio descargado y conexión a Internet.
- Acceso a Neon, Firebase y las APIs utilizadas por el proyecto.

### Configuración local

Antes de iniciar Docker, deben existir los siguientes archivos, utilizando valores válidos para el entorno:

| Archivo | Configuración requerida |
|---|---|
| `backend/.env.local` | `DB_URL`, `DB_USERNAME`, `DB_PASSWORD`, `FIREBASE_PROJECT_ID`, `GOOGLE_APPLICATION_CREDENTIALS`. Configurar también `GOOGLE_BOOKS_API_KEY`, `GEMINI_API_KEY` y, si corresponde, `GEMINI_MODEL`. |
| `android/.env.local` | `GEOAPIFY_KEY` y `CARTO_KEY`. |
| `android/config/firebase_web.local.json` | Configuración de Firebase para Flutter Web. |
| JSON privado de Firebase Admin | Archivo indicado por `GOOGLE_APPLICATION_CREDENTIALS`, preferentemente fuera del repositorio. |

Los archivos `.env.local` deben utilizar sintaxis compatible con Bash. El script `docker-local.sh` carga las variables automáticamente. Consultar el README principal para más detalles de configuración.

**No incluir credenciales reales en Git.** Neon y Firebase son servicios externos y no se crean dentro de los contenedores.

## Instrucciones para ejecutar el proyecto localmente

Ejecutar los siguientes comandos desde la raíz del repositorio, utilizando Bash (Git Bash en Windows).

### 1. Iniciar la aplicación

```bash
bash docker-local.sh
```

El script carga la configuración, construye las imágenes e inicia los tres contenedores automáticamente. Las siguientes ejecuciones reutilizan las capas de compilación que permanecen en caché.

La aplicación estará disponible en [http://localhost:7358](http://localhost:7358).

### 2. Obtener el enlace público (opcional)

```bash
bash docker-local.sh logs cloudflared
```

Copiar la URL HTTPS con dominio `trycloudflare.com` que aparece en los registros. Se utiliza un solo túnel para el frontend y el backend.

### 3. Autorizar el dominio en Firebase y acceder

1. Ingresar a [Firebase Console](https://console.firebase.google.com/) y seleccionar el proyecto de Capítulo 0.
2. Acceder a **Authentication → Settings → Authorized domains**.
3. Agregar el dominio generado por Cloudflare, sin `https://` ni rutas.
4. Abrir el enlace público desde el navegador o celular.

Si el túnel genera un dominio diferente, deberá autorizarse el nuevo dominio en Firebase cuando corresponda.

### 4. Detener la aplicación

```bash
bash docker-local.sh down
```

Detiene y elimina los contenedores y la red de Compose, conservando las imágenes, la caché de compilación y los datos almacenados en los servicios externos. El enlace público temporal deja de estar disponible.

## Consideraciones

- El procedimiento fue probado con Docker Desktop y Git Bash en Windows, tanto localmente como desde un celular a través de Cloudflare. No se ha validado de extremo a extremo en otros sistemas operativos.
- Cloudflare Quick Tunnel es gratuito, no requiere comprar un dominio y no garantiza disponibilidad permanente. El equipo anfitrión debe permanecer encendido, conectado a Internet y con los contenedores en ejecución para mantener el acceso público.
- Esta configuración está orientada al desarrollo y demostración del proyecto, no a un despliegue productivo permanente. La compilación no ejecuta automáticamente la suite de pruebas del backend.
