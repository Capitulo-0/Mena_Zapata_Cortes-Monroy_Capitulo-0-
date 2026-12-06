# Capítulo 0 — Plataforma Integral para Lectores y Autores Independientes

Proyecto desarrollado como parte del proceso de titulación de **Ingeniería en Informática**.

**Capítulo 0** es una aplicación multiplataforma que reúne lectura, escritura y comunidad en un mismo ecosistema digital. Está desarrollada con Flutter y Dart, una API REST en Java y Spring Boot y una base de datos PostgreSQL alojada en Neon.

## 1. Funcionalidades principales

| Módulo | Funcionalidades |
|---|---|
| Autenticación | Registro, inicio de sesión con correo o Google, recuperación de contraseña, verificación de correo y modo invitado. |
| Catálogo y biblioteca | Búsqueda de libros, estados de lectura (por leer, leyendo y leído), formato, página actual, favoritos, listas personales, obras guardadas y meta anual. |
| Perfil y comunidad | Perfiles públicos y privados, edición de perfil, seguidores, seguidos, solicitudes de seguimiento, estado lector, estadísticas de géneros y bloqueo de usuarios. |
| Interacción social | Reseñas públicas, privadas o anónimas, calificaciones, comentarios, respuestas, likes y reportes. |
| Escritura y autopublicación | Creación, edición y publicación de obras y capítulos, comunidad de autores independientes, dictado por voz y asistencia literaria contextual con Gemini. |
| Lectura digital | Importación y lectura local de TXT y EPUB, validación de EPUB y catálogo de obras gratuitas. |
| Clubes de lectura | Creación e inscripción en clubes presenciales u online, programación de reuniones y verificación de organizadores. |
| Mapas | Geolocalización y búsqueda de espacios físicos de lectura. |
| Escáner ISBN | Lectura de códigos EAN-13 con prefijos ISBN 978 y 979 y consulta del libro asociado. |
| Recomendaciones | Sugerencias personalizadas a partir de la biblioteca y las preferencias del usuario, con apoyo opcional de Gemini. |
| Notificaciones | Notificaciones internas almacenadas en el sistema; no incluye notificaciones push. |

El sistema de recomendaciones combina búsqueda de candidatos, filtrado, puntuación, deduplicación y diversidad de resultados. No depende exclusivamente de Gemini y busca evitar recomendaciones repetidas de distintas ediciones de una misma obra.

## 2. Tecnologías y herramientas

| Área | Tecnologías |
|---|---|
| Frontend | Flutter, Dart, Material Design. |
| Backend | Java 25, Spring Boot, Maven, Spring Security, Spring Data JPA, Hibernate, HikariCP. |
| Base de datos | PostgreSQL, Neon, Flyway. |
| Autenticación | Firebase Authentication, Firebase Admin SDK, JWT. |
| Infraestructura | Docker, Docker Compose, Nginx, Cloudflare Tunnel y Bash. |
| Pruebas | Flutter Test, JUnit, Mockito, MockMvc, H2 y Postman. |
| Desarrollo y gestión | Git, GitHub, GitHub Projects, Trello, Visual Studio Code, Android Studio, Figma y Discord. |

### Servicios e integraciones

| Servicio o componente | Uso |
|---|---|
| Google Books API | Búsqueda y obtención de información bibliográfica y metadatos. |
| Gemini API | Recomendaciones, descubrimiento de libros, asistencia literaria y apoyo a la escritura. |
| Geoapify | Consulta de puntos de interés relacionados con la lectura. |
| flutter_map / OpenStreetMap / CARTO | Visualización cartográfica. |
| Geolocator | Ubicación del usuario con los permisos correspondientes. |
| mobile_scanner | Escaneo de códigos ISBN. |
| Gutendex | Metadatos de obras gratuitas. |
| EPUB / TXT | Importación, lectura y almacenamiento local según plataforma. |
| Speech to Text | Dictado por voz para herramientas de escritura. |

## 3. Arquitectura

La solución utiliza una arquitectura cliente-servidor. Flutter se comunica con Spring Boot mediante una API REST (HTTP/JSON), mientras que PostgreSQL gestiona la persistencia de datos.

```text
Flutter / Dart (Web y Android)
          │
          │ HTTP / JSON
          ▼
API REST — Java / Spring Boot
          │
          ├── Controller
          ├── Service
          ├── Repository
          ├── Entity / Model
          ├── DTO / Mapper
          └── Security
          │
          ▼
Spring Data JPA / Hibernate
          │
          ▼
PostgreSQL — Neon
```

| Capa | Responsabilidad |
|---|---|
| Controller | Recibir solicitudes HTTP y exponer endpoints REST. |
| Service | Aplicar lógica de negocio, validaciones y reglas de autorización. |
| Repository | Gestionar el acceso y la persistencia de datos. |
| Entity / Model | Representar las entidades persistidas y los modelos del dominio. |
| DTO / Mapper | Definir contratos de entrada y salida y transformar datos entre capas. |
| Security | Validar la identidad y proteger las operaciones del sistema. |

### Arquitectura de despliegue con Docker

Docker Compose administra tres servicios: el backend Spring Boot, el frontend Flutter Web servido por Nginx y Cloudflared para el acceso público.

```text
Navegador web / celular
          │ HTTPS
          ▼
Cloudflare (Quick Tunnel)
          │
┌─────────┼──────────── Red Docker: capitulo0_default ──────┐
│         ▼                                                 │
│    cloudflared                                            │
│         │ HTTP → frontend:80                             │
│         ▼                                                 │
│    frontend — Nginx + Flutter Web                         │
│         │ /api/* → backend:8080                          │
│         ▼                                                 │
│    backend — Spring Boot                                 │
└─────────┼─────────────────────────────────────────────────┘
          │
          ▼
PostgreSQL (Neon) y servicios externos
```

Firebase Authentication y las demás integraciones mantienen su funcionamiento según el componente que las utiliza. Neon y Firebase son servicios externos: no se ejecutan dentro de Docker.

Nginx sirve los archivos de Flutter Web, resuelve rutas de la SPA y actúa como proxy inverso para `/api/`. El frontend utiliza `API_BASE_URL=same-origin`, por lo que las solicitudes a la API usan el mismo origen que la aplicación. Esto evita recompilar Flutter o modificar CORS por cada nuevo dominio del túnel.

## 4. Base de datos, autenticación y seguridad

El esquema PostgreSQL se administra mediante Flyway, con migraciones versionadas desde **V1 hasta V19** según el estado documentado del proyecto. Las principales estructuras corresponden a usuarios, libros, biblioteca, seguidores, notificaciones, obras independientes, roles, solicitudes de verificación, clubes, membresías, favoritos, obras guardadas, comentarios, respuestas, likes, reportes, reseñas y bloqueos.

El esquema físico puede diferir del modelo conceptual inicial debido a decisiones de implementación. Los archivos TXT y EPUB importados pueden mantenerse localmente sin almacenarse necesariamente en PostgreSQL.

### Flujo de autenticación

1. Flutter autentica al usuario mediante Firebase Authentication.
2. Firebase entrega un ID Token JWT al cliente.
3. Flutter envía el token al backend mediante `Authorization: Bearer <token>`.
4. Spring Boot valida el token mediante Firebase Admin SDK y aplica las reglas de Spring Security.
5. El UID validado permite asociar la identidad Firebase con el usuario local en PostgreSQL.

Las contraseñas no se almacenan directamente en la base de datos del proyecto.

### Mecanismos de protección

- Backend stateless, validación de tokens y control de acceso basado en identidad, roles y propiedad de los recursos (ownership).
- Protección de perfiles privados, política de bloqueo y rutas personales `/me`.
- Variables sensibles fuera del código fuente; exclusiones mediante `.gitignore` y `.dockerignore`.
- Credenciales privadas de Firebase Admin montadas en modo de solo lectura durante la ejecución con Docker.
- Build Secrets para entregar la configuración web durante la compilación sin usar argumentos de compilación para las claves.
- Red interna de Docker y puerto del backend sin publicación directa en el equipo anfitrión.
- Nginx como proxy inverso y acceso público HTTPS mediante Cloudflare Tunnel, sin abrir puertos en el router.

Nginx y Cloudflare reducen la exposición directa del backend, pero no reemplazan su autenticación ni autorización. La API sigue siendo accesible a través del proxy. Las claves que utiliza Flutter Web pueden ser visibles en el cliente compilado y deben contar con las restricciones correspondientes; Build Secrets no las convierte en secretos del navegador.

## 5. Configuración inicial

Clonar el repositorio y abrir su carpeta raíz:

```bash
git clone <URL_DEL_REPOSITORIO>
cd Mena_Zapata_Cortes-Monroy_Capitulo-0-
```

También puede descargarse mediante **Download ZIP** desde GitHub. Ajustar el nombre de la carpeta según el directorio local.

### Archivos de configuración

Antes de ejecutar el proyecto, preparar los archivos locales y las credenciales correspondientes. Los archivos `.env.example` disponibles sirven como referencia; no deben contener valores privados reales.

| Archivo | Configuración |
|---|---|
| `backend/.env.local` | Conexión a PostgreSQL, Firebase Admin y servicios del backend. |
| `android/.env.local` | Claves de Geoapify y CARTO. |
| `android/config/firebase_web.local.json` | Configuración Firebase para Flutter Web. |
| JSON privado de Firebase Admin | Credenciales de cuenta de servicio; se recomienda mantenerlo fuera del repositorio. |

Variables del backend:

```text
DB_URL
DB_USERNAME
DB_PASSWORD
FIREBASE_PROJECT_ID
GOOGLE_APPLICATION_CREDENTIALS
GOOGLE_BOOKS_API_KEY
GEMINI_API_KEY
GEMINI_MODEL
APP_CORS_ALLOWED_ORIGINS
```

`GOOGLE_APPLICATION_CREDENTIALS` debe apuntar al JSON privado de Firebase Admin. Las variables asociadas a servicios externos se configuran según las funcionalidades utilizadas. `APP_CORS_ALLOWED_ORIGINS` se utiliza para el método tradicional cuando frontend y backend tienen orígenes diferentes; Docker Compose configura su propio valor para el despliegue de mismo origen.

Variables del frontend (`android/.env.local`):

```text
GEOAPIFY_KEY
CARTO_KEY
```

Durante la compilación web se entregan a Flutter como `GEOAPIFY_API_KEY` y `CARTO_API_KEY`, respectivamente.

**No subir archivos `.env.local`, claves privadas ni credenciales al repositorio.** Los archivos `.env.local` deben utilizar sintaxis compatible con Bash.

## 6. Instrucciones para ejecutar el proyecto localmente

El proyecto cuenta con dos métodos de ejecución: Docker para levantar la aplicación web de forma automatizada, y el método tradicional para el desarrollo sin contenedores. Ambos requieren la configuración inicial del apartado anterior.

### 6.1. Ejecución con Docker (Web)

**Requisitos:**

- Docker Desktop en ejecución o Docker Engine con Docker Compose v2 o posterior.
- Git y Bash (Git Bash en Windows; Bash en Linux/macOS).
- Conexión a Internet y acceso a los servicios externos configurados.

No es necesario instalar Java, Maven, Flutter, Nginx ni Cloudflared en el equipo anfitrión. El procedimiento se ha probado en Windows con Docker Desktop y Git Bash; otros sistemas no se han validado de extremo a extremo.

#### Paso 1. Iniciar la aplicación

Desde la raíz del proyecto, ejecutar:

```bash
bash docker-local.sh
```

El script carga la configuración local, construye las imágenes e inicia los tres servicios: backend, frontend y Cloudflare Tunnel. La compilación utiliza Java 25 y Flutter 3.47.4; no ejecuta automáticamente la suite de pruebas del backend.

La aplicación estará disponible localmente en <http://localhost:7358>. Para comprobar la conexión entre Nginx, Spring Boot y PostgreSQL, consultar <http://localhost:7358/api/health> una vez iniciado el backend.

#### Paso 2. Obtener el enlace público (opcional)

Desde la raíz del proyecto, ejecutar:

```bash
bash docker-local.sh logs cloudflared
```

Copiar la URL `https://...trycloudflare.com` generada en los registros.

#### Paso 3. Autorizar el dominio en Firebase y acceder

Para utilizar el enlace público:

1. Ingresar a [Firebase Console](https://console.firebase.google.com/) y seleccionar el proyecto correspondiente.
2. Acceder a **Authentication → Settings → Authorized domains**.
3. Agregar el dominio generado por Cloudflare, sin `https://` ni rutas.
4. Abrir el enlace HTTPS en un navegador o celular.

El túnel es gratuito y temporal, no requiere comprar un dominio ni garantiza disponibilidad permanente. Si cambia la URL, se deberá autorizar el nuevo dominio en Firebase cuando corresponda. No es necesario modificar `API_BASE_URL`, recompilar Flutter ni actualizar CORS por cada nuevo enlace. El equipo anfitrión debe permanecer encendido y conectado a Internet, con los contenedores en ejecución.

#### Paso 4. Detener la aplicación

```bash
bash docker-local.sh down
```

Detiene y elimina los contenedores y la red de Compose, conservando las imágenes, la caché de compilación y los datos de Neon y Firebase. El enlace temporal deja de estar disponible.

### 6.2. Ejecución tradicional (sin Docker)

El proyecto conserva el método de desarrollo tradicional. Para utilizarlo se requiere Flutter SDK, Dart SDK, JDK 25, Maven o Maven Wrapper, Git, un navegador compatible o emulador/dispositivo Android y la configuración de servicios externos indicada anteriormente.

#### Backend

Desde la raíz, en una terminal Bash:

```bash
cd backend
set -a
source .env.local
set +a
mvn spring-boot:run
```

Alternativamente, después de cargar las variables, ejecutar Maven Wrapper con `./mvnw spring-boot:run` en Linux/macOS o `mvnw.cmd spring-boot:run` en Windows CMD, con las variables configuradas en el entorno correspondiente.

Spring Boot utiliza el puerto 8080. Se puede consultar su estado en <http://localhost:8080/api/health>.

#### Frontend

Desde otra terminal, en la raíz del proyecto:

```bash
cd android
flutter doctor
flutter pub get
flutter devices
```

Para ejecutar Flutter Web en Chrome con una URL HTTPS válida del backend:

```bash
set -a
source .env.local
set +a
flutter run -d chrome \
  --dart-define=API_BASE_URL="https://URL_DEL_BACKEND" \
  --dart-define=GEOAPIFY_API_KEY="$GEOAPIFY_KEY" \
  --dart-define=CARTO_API_KEY="$CARTO_KEY" \
  --dart-define-from-file=config/firebase_web.local.json
```

Reemplazar la URL de ejemplo por la dirección real del backend. Si el frontend y la API utilizan orígenes distintos, configurar `APP_CORS_ALLOWED_ORIGINS` en el backend con el origen exacto del frontend y autorizar el dominio web en Firebase cuando corresponda.

Para Android, utilizar `flutter run` con el dispositivo seleccionado y la configuración de Firebase, API REST y servicios correspondiente a esa plataforma. Las funciones de ubicación y cámara requieren los permisos aplicables.

Docker es una alternativa de ejecución web, no un requisito para el desarrollo nativo. El arranque tradicional del backend está comprobado; queda pendiente repetir la prueba funcional completa del frontend tradicional tras la integración de Docker.

## 7. Pruebas y estado actual

- **Frontend:** Flutter Test para autenticación, navegación, biblioteca, recomendaciones, EPUB, Gutendex, perfiles, géneros, bloqueo de usuarios y Writer.
- **Backend:** JUnit, Mockito, MockMvc y pruebas de integración, endpoints, seguridad y migraciones.
- **Infraestructura:** construcción e inicio de los tres servicios mediante Docker Compose, comprobación HTTP 200 de `/api/health`, pruebas de uso local y acceso desde un celular mediante Cloudflare Tunnel. También se verificó el arranque del backend sin Docker.

Algunas pruebas del backend utilizan H2 en modo compatible con PostgreSQL. Existen diferencias entre ambos motores, especialmente en determinadas características SQL; por ello no se afirma que todas las pruebas pasen en todos los entornos.

Capítulo 0 cuenta con un núcleo funcional integrado y demostrable. Persisten alcances parciales o dependencias del entorno, especialmente en sincronización de ciertos datos locales, moderación administrativa integral y compatibilidad entre plataformas. La dockerización web está implementada y probada para demostración; no constituye un despliegue productivo permanente ni una certificación para operación comercial.

## 8. Integrantes y roles

| Integrante | Rol principal |
|---|---|
| John Francis Zapata Sanchez | Frontend & UI/UX |
| Eduardo Alfredo Cortes-Monroy Castro | Backend & Base de Datos |
| Constanza Belen Mena Aldana | Integración de Servicios, QA & Documentación |

El proyecto fue desarrollado de manera colaborativa. Aunque cada integrante tuvo áreas principales de responsabilidad, los tres participaron en tareas de frontend, backend, base de datos, integraciones, pruebas, documentación y validación del producto.

## 9. Metodología y flujo de trabajo

El equipo utiliza **Kanban**, organizando las tareas en Backlog, En progreso, En revisión y Terminado. El desarrollo se complementa con Git, ramas de trabajo, Pull Requests y revisión de cambios.

| Rama | Propósito |
|---|---|
| `main` | Versiones estables. |
| `develop` | Integración de cambios. |
| `feature/*` | Nuevas funcionalidades. |
| `bug-fix/*` | Correcciones. |
| `hotfix/*` | Correcciones urgentes. |

Flujo habitual: rama de trabajo → Pull Request → `develop` → validación → `main`.

La revisión y el squash forman parte del flujo acordado por el equipo; pueden existir merges de sincronización entre ramas principales.

### Convención de commits

| Prefijo | Propósito |
|---|---|
| `feat:` | Nueva funcionalidad. |
| `fix:` | Corrección de errores. |
| `docs:` | Documentación. |
| `test:` | Pruebas. |
| `refactor:` | Reorganización sin cambios funcionales. |
| `chore:` | Configuración o mantenimiento. |

