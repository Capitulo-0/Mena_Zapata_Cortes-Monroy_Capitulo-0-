# Capítulo 0 — Plataforma Integral para Lectores y Autores Independientes

Proyecto desarrollado como parte del proceso de titulación de la carrera de **Ingeniería en Informática**.

**Capítulo 0** es una aplicación multiplataforma orientada a lectores y autores independientes, desarrollada principalmente con **Flutter y Dart**, con una arquitectura cliente-servidor respaldada por **Spring Boot** y **PostgreSQL**.

La plataforma busca centralizar distintas experiencias relacionadas con la lectura, la escritura y la interacción entre usuarios dentro de un mismo ecosistema digital.

## Principales áreas de la plataforma

Capítulo 0 integra funcionalidades asociadas a:

- Catalogación y búsqueda de libros.
- Biblioteca personal.
- Estados de lectura.
- Favoritos y listas personales.
- Seguimiento entre usuarios.
- Perfiles públicos y privados.
- Bloqueo de usuarios.
- Reseñas, calificaciones, comentarios y respuestas.
- Autopublicación de obras independientes.
- Lectura de archivos TXT y EPUB.
- Acceso a obras gratuitas.
- Clubes de lectura.
- Puntos de lectura georreferenciados.
- Recomendaciones personalizadas.
- Asistencia mediante inteligencia artificial.
- Escaneo de ISBN.
- Notificaciones internas.
- Gestión de verificación de organizadores.

---

# Tecnologías

## Frontend

- Flutter
- Dart
- Material Design

La aplicación utiliza Flutter como framework principal para la construcción de la interfaz y Dart como lenguaje de programación.

## Backend

- Java 25
- Spring Boot
- Maven
- Spring Security
- Spring Data JPA / Hibernate
- HikariCP

El backend implementa la lógica de negocio, seguridad, validaciones, acceso a datos e integración con servicios externos.

## Base de datos

- PostgreSQL
- Neon
- Flyway

PostgreSQL se utiliza como sistema gestor de base de datos relacional.

Neon permite disponer de una instancia PostgreSQL alojada externamente.

Flyway se utiliza para versionar y aplicar las migraciones del esquema de base de datos.

Actualmente el proyecto dispone de migraciones versionadas desde **V1 hasta V19**.

## Autenticación y seguridad

- Firebase Authentication
- Firebase Admin SDK
- JWT
- Spring Security

Firebase Authentication gestiona la identidad del usuario y genera los tokens de autenticación.

El backend valida los ID Tokens mediante Firebase Admin y utiliza Spring Security para proteger las rutas que requieren autenticación y autorización.

Las contraseñas de los usuarios no se almacenan directamente en la base de datos del proyecto.

## Servicios e integraciones

### Google Books API

Se utiliza para:

- búsqueda de libros;
- consulta de información bibliográfica;
- obtención de metadatos;
- integración de libros externos al catálogo.

### Gemini API

Se utiliza como apoyo para:

- recomendaciones;
- descubrimiento de libros;
- asistencia literaria;
- apoyo al proceso de escritura;
- chat contextual relacionado con literatura y obras del usuario.

La lógica de recomendaciones del proyecto no depende exclusivamente de Gemini, ya que también existe lógica propia de filtrado, puntuación, deduplicación y diversidad.

### Geoapify

Se utiliza para obtener puntos de interés relacionados con espacios físicos de lectura.

### flutter_map

Se utiliza como componente principal para visualizar mapas dentro de la aplicación.

El sistema utiliza teselas cartográficas basadas en OpenStreetMap y CARTO.

### Geolocator

Permite obtener la ubicación del usuario cuando este concede los permisos correspondientes.

### mobile_scanner

Se utiliza para el escaneo de códigos EAN-13 asociados a ISBN.

La aplicación procesa códigos de 13 dígitos y permite identificar códigos con prefijos ISBN 978 y 979.

### Gutendex

Se utiliza como fuente de metadatos para el catálogo de obras gratuitas.

### EPUB

La aplicación permite importar, validar y leer archivos EPUB.

También dispone de almacenamiento local diferenciado según plataforma.

### TXT

La aplicación permite importar y leer documentos de texto de manera local.

### Speech to Text

El proyecto incluye funcionalidades de dictado por voz como apoyo dentro de herramientas de escritura.

---

# Herramientas de desarrollo y gestión

El proyecto utiliza distintas herramientas para desarrollo, pruebas, coordinación y diseño:

- Git
- GitHub
- GitHub Projects / Trello
- Visual Studio Code
- Android Studio
- Figma
- Discord
- Postman
- Flutter Test
- JUnit
- Mockito
- MockMvc

Postman se ha utilizado como herramienta de apoyo durante el desarrollo y validación de servicios.

Las pruebas automatizadas principales se encuentran implementadas mediante Flutter Test y herramientas de prueba del ecosistema Java y Spring.

---

# Integrantes y roles

| Integrante | Rol principal |
|---|---|
| John Francis Zapata Sanchez | Frontend & UI/UX |
| Eduardo Alfredo Cortes-Monroy Castro | Backend & Base de Datos |
| Constanza Belen Mena Aldana | Integración de Servicios, QA & Documentación |

El proyecto fue desarrollado de manera colaborativa.

Aunque cada integrante tuvo áreas principales de responsabilidad, los tres integrantes participaron en diferentes tareas relacionadas con frontend, backend, base de datos, integraciones, pruebas, documentación y validación del producto.

---

# Metodología de trabajo

El equipo utilizó una metodología de trabajo basada en **Kanban** para organizar y dar seguimiento a las tareas.

Las tareas fueron distribuidas mediante estados como:

- Backlog
- En progreso
- En revisión
- Terminado

El desarrollo se complementó con un flujo de control de versiones basado en ramas de trabajo, Pull Requests y revisión de cambios antes de su integración.

---

# Arquitectura de la solución

Capítulo 0 utiliza una arquitectura **cliente-servidor**.

La aplicación Flutter funciona como cliente y se comunica mediante HTTP con una API REST desarrollada en Java y Spring Boot.

La arquitectura principal puede representarse de la siguiente forma:

```text
Cliente
Flutter + Dart
Web / Android
      │
      │ HTTP / JSON
      ▼
API REST
Java + Spring Boot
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
PostgreSQL
Neon
```

## Capas del backend

### Controller

Gestiona las solicitudes HTTP y expone los endpoints de la API REST.

### Service

Contiene la lógica de negocio, reglas de validación, autorización y coordinación entre distintas partes del sistema.

### Repository

Gestiona las operaciones de acceso y persistencia de datos mediante Spring Data JPA y consultas específicas cuando corresponde.

### Entity / Model

Representa los datos persistidos en la base de datos y los modelos principales del dominio.

### DTO

Define los contratos de entrada y salida utilizados por la API.

Permite controlar qué información es recibida o expuesta.

### Security

Gestiona autenticación, autorización y validación de identidad mediante Spring Security y Firebase Admin.

---

# Flujo de autenticación

El flujo general de autenticación puede representarse de la siguiente manera:

```text
Usuario
   │
   ▼
Flutter
   │
   ▼
Firebase Authentication
   │
   │ ID Token JWT
   ▼
Flutter
   │
   │ Authorization: Bearer <token>
   ▼
Spring Boot
   │
   ▼
Firebase Admin
Validación del token
   │
   ▼
Usuario local
PostgreSQL
```

Firebase Authentication gestiona la identidad del usuario.

El backend utiliza el UID validado para relacionar la identidad Firebase con el usuario almacenado en PostgreSQL.

---

# Servicios externos

Además de la API principal, la solución utiliza servicios externos.

```text
Flutter
 ├── Firebase Authentication
 ├── Geoapify
 ├── OpenStreetMap / CARTO
 ├── Gutendex
 └── almacenamiento local EPUB / TXT

Spring Boot
 ├── Google Books API
 └── Gemini API
```

No todas las integraciones externas forman parte del mismo flujo de persistencia.

Por ejemplo, los archivos EPUB y TXT importados por el usuario pueden mantenerse localmente y no necesariamente se almacenan en PostgreSQL.

---

# Base de datos

El esquema de base de datos se administra mediante migraciones Flyway.

Actualmente existen migraciones desde:

```text
V1
...
V19
```

Entre las principales estructuras implementadas se encuentran:

- usuarios;
- libros;
- biblioteca;
- seguidores;
- notificaciones;
- obras independientes;
- roles;
- solicitudes de verificación;
- clubes de lectura;
- membresías;
- favoritos;
- obras guardadas;
- comentarios;
- respuestas;
- likes;
- reportes;
- reseñas;
- bloqueos de usuarios.

La base de datos física implementada puede diferir del modelo conceptual inicial del proyecto debido a decisiones tomadas durante el desarrollo.

---

# Funcionalidades principales implementadas

## Autenticación

- Registro con correo y contraseña.
- Inicio de sesión.
- Inicio de sesión mediante Google.
- Recuperación de contraseña.
- Verificación de correo.
- Modo invitado.

## Biblioteca

- Agregar libros.
- Estados de lectura:
  - Por leer.
  - Leyendo.
  - Leído.
- Formato de lectura.
- Página actual.
- Favoritos.
- Guardado de obras independientes.
- Meta anual de lectura.

## Perfil

- Perfil de usuario.
- Edición de perfil.
- Perfil público o privado.
- Seguidores.
- Seguidos.
- Solicitudes de seguimiento.
- Estado lector.
- Estadísticas de géneros.
- Bloqueo y desbloqueo de usuarios.

## Comunidad

- Comentarios.
- Respuestas.
- Likes.
- Reseñas.
- Calificaciones.
- Reseñas públicas, privadas o anónimas.
- Reportes de contenido.

## Escritura

- Creación de obras.
- Gestión de capítulos.
- Edición.
- Publicación.
- Comunidad de obras independientes.
- Asistencia mediante Gemini.
- Chat literario contextual.

## Lectura digital

- Importación de TXT.
- Importación de EPUB.
- Validación de archivos EPUB.
- Lectura local.
- Biblioteca de obras gratuitas.

## Clubes

- Creación de clubes.
- Inscripción de usuarios.
- Clubes presenciales u online.
- Fecha y hora de reunión.
- Verificación de organizadores.

## Mapas

- Geolocalización.
- Visualización de puntos lectores.
- Consulta de espacios mediante Geoapify.
- Mapa con flutter_map.

## Escáner ISBN

- Escaneo mediante cámara.
- Lectura EAN-13.
- Identificación de ISBN 978 y 979.
- Consulta del libro asociado.

## Notificaciones

La aplicación dispone de notificaciones internas almacenadas en el sistema.

Actualmente no se presenta como una funcionalidad de notificaciones push.

---

# Recomendaciones

El proyecto implementa un sistema de recomendaciones que combina distintos mecanismos.

Entre ellos:

- análisis de información de la biblioteca;
- identificación de preferencias;
- búsqueda de candidatos;
- filtrado;
- puntuación;
- eliminación de duplicados;
- diversidad de resultados;
- utilización opcional de Gemini como apoyo.

El sistema busca entregar recomendaciones explicables y evitar presentar múltiples ediciones equivalentes de una misma obra como recomendaciones diferentes.

---

# Seguridad

Entre los mecanismos implementados se encuentran:

- Firebase Authentication.
- Validación de tokens JWT mediante Firebase Admin.
- Spring Security.
- Backend stateless.
- Control de ownership.
- Control de perfiles privados.
- Política de bloqueo entre usuarios.
- Restricción de operaciones personales mediante rutas `/me`.
- Roles administrativos almacenados en base de datos.
- Variables sensibles configuradas mediante entorno.

Las claves, tokens y credenciales privadas no deben almacenarse directamente en el repositorio.

---

# Instrucciones para ejecutar el proyecto localmente

## Requisitos previos

Antes de ejecutar el proyecto se debe contar con:

- Git
- Visual Studio Code y/o Android Studio
- Flutter SDK
- Dart SDK
- JDK 25
- Maven
- Navegador compatible y/o emulador Android
- Configuración necesaria para Firebase
- Variables de entorno requeridas por backend y servicios externos

Para verificar Flutter:

```bash
flutter doctor
```

---

# Clonar el repositorio

```bash
git clone <URL_DEL_REPOSITORIO>
cd Mena_Zapata_Cortes-Monroy_Capitulo-0-
```

También es posible descargar el repositorio mediante la opción **Download ZIP** disponible en GitHub.

---

# Ejecutar la aplicación Flutter

Ingresar a la carpeta:

```bash
cd android
```

Instalar dependencias:

```bash
flutter pub get
```

Verificar dispositivos:

```bash
flutter devices
```

Ejecutar:

```bash
flutter run
```

Dependiendo del entorno seleccionado pueden ser necesarias configuraciones adicionales relacionadas con Firebase, API REST, ubicación, cámara y servicios externos.

---

# Ejecutar el backend

Ingresar a la carpeta:

```bash
cd backend
```

Verificar Java:

```bash
java -version
```

Ejecutar utilizando Maven Wrapper:

### Windows

```bash
mvnw.cmd spring-boot:run
```

### Linux / macOS

```bash
./mvnw spring-boot:run
```

También puede utilizarse Maven instalado localmente:

```bash
mvn spring-boot:run
```

---

# Configuración de base de datos

El backend utiliza variables de entorno para conectarse a PostgreSQL.

Entre las variables principales se encuentran:

```text
DB_URL
DB_USERNAME
DB_PASSWORD
```

La base de datos puede estar alojada en Neon u otra instancia compatible con PostgreSQL.

Flyway gestiona las migraciones del esquema al iniciar el entorno correspondiente.

---

# Configuración de servicios externos

Según las funcionalidades que se deseen utilizar, pueden ser necesarias credenciales o configuraciones para:

- Firebase Authentication.
- Firebase Admin.
- Google Books API.
- Gemini API.
- Geoapify.
- PostgreSQL / Neon.

Las credenciales reales no deben incluirse directamente en el repositorio.

Los archivos `.env.example` permiten documentar la estructura esperada sin almacenar secretos reales.

---

# Docker

El repositorio incluye una configuración Docker orientada principalmente al frontend web.

Actualmente se dispone de:

- Dockerfile para Flutter web.
- Nginx para servir la aplicación compilada.
- Configuración de fallback para SPA.
- Endpoint de health estático de Nginx.

La configuración Docker actual no representa una orquestación completa de frontend, backend y base de datos.

Spring Boot se ejecuta como servicio separado y PostgreSQL puede utilizarse mediante una instancia externa como Neon.

---

# Flujo de trabajo con Git

El proyecto utiliza un flujo de trabajo basado en ramas.

## Ramas principales

### main

Contiene versiones consideradas estables del proyecto.

### develop

Se utiliza como rama de integración de cambios.

## Ramas temporales

Según el tipo de trabajo se pueden utilizar ramas como:

```text
feature/*
bug-fix/*
hotfix/*
```

Ejemplos:

```text
feature/login
feature/perfil
feature/recomendaciones
bug-fix/error-autenticacion
hotfix/correccion-produccion
```

---

# Pull Requests

El equipo utiliza Pull Requests para revisar e integrar cambios.

Un flujo habitual es:

```text
feature/*
    │
    ▼
Pull Request
    │
    ▼
develop
    │
    ▼
validación
    │
    ▼
main
```

El historial del proyecto evidencia el uso de ramas feature, Pull Requests, releases e integraciones entre ramas.

El uso de revisión y squash forma parte del flujo acordado por el equipo, aunque pueden existir merges de sincronización entre ramas principales.

---

# Convención de commits

Los commits utilizan prefijos orientados a identificar el tipo de cambio.

- `feat:` nueva funcionalidad.
- `fix:` corrección.
- `docs:` documentación.
- `test:` pruebas.
- `refactor:` reorganización sin cambio funcional.
- `chore:` configuración o mantenimiento.

Ejemplos:

```text
feat: agregar bloqueo de usuarios
fix: corregir persistencia del estado lector
docs: actualizar arquitectura del proyecto
test: agregar pruebas de recomendaciones
refactor: reorganizar servicio de usuarios
chore: actualizar dependencias
```

---

# Pruebas

El proyecto dispone de pruebas tanto en frontend como en backend.

## Frontend

Se utilizan pruebas Flutter para validar, entre otros:

- autenticación;
- navegación;
- biblioteca;
- recomendaciones;
- EPUB;
- Gutendex;
- perfiles;
- géneros;
- bloqueo de usuarios;
- Writer.

## Backend

Se utilizan herramientas como:

- JUnit;
- Mockito;
- MockMvc;
- pruebas de integración;
- pruebas de endpoints;
- pruebas de seguridad;
- pruebas de migraciones.

Algunas pruebas utilizan H2 en modo compatible con PostgreSQL.

Sin embargo, existen diferencias entre H2 y PostgreSQL, especialmente para determinadas características SQL, por lo que no todas las pruebas locales equivalen a una validación completa sobre PostgreSQL.

Por esta razón, el proyecto no afirma que la totalidad de las pruebas se encuentre libre de fallos en todos los entornos.

---

# Estado actual del proyecto

Capítulo 0 cuenta con un núcleo funcional integrado que incluye:

- frontend Flutter;
- backend Spring Boot;
- persistencia PostgreSQL;
- autenticación Firebase;
- biblioteca;
- catálogo;
- comunidad;
- autopublicación;
- clubes de lectura;
- mapas;
- escáner ISBN;
- lectura EPUB y TXT;
- obras gratuitas;
- recomendaciones;
- integración con Gemini;
- seguridad y control de acceso.

Algunas funcionalidades continúan teniendo alcances parciales o dependencias específicas del entorno, especialmente en áreas como despliegue Docker completo, sincronización de ciertos datos locales, moderación administrativa integral y compatibilidad entre plataformas.

El proyecto debe entenderse como una solución funcional y demostrable, pero no como un sistema productivo completamente cerrado o certificado para operación comercial.
