# Cambios de seguridad (JWT y endurecimiento general)

Todo es aditivo. Con `AUTH_MODO=compatible` (el valor por defecto) la app y el backend se comportan igual que antes: se comparó el servidor original contra el nuevo con 37 peticiones reales y hubo 0 diferencias. Las rutas existentes no se modificaron.

## Cómo funciona el JWT

- Al registrarse (`POST /api/dispositivos`) el servidor sigue devolviendo `id` y ahora también `access_token` (15 min), `refresh_token` y `expires_in`.
- El token de acceso es un JWT HS256 firmado con `JWT_SECRETO`. El `sub` es el id del dispositivo.
- El refresh token es opaco, se guarda hasheado (SHA-256) en la tabla `refresh_token`, rota en cada uso y dura 30 días. Si alguien reutiliza uno viejo, se revoca toda su familia (con 30 s de gracia por si se pierde la respuesta).
- Un middleware en `/api` toma el id del token y lo usa como identidad. Si el header o el body traen otro id, responde 403.
- Dispositivos que ya estaban registrados se migran solos: la app llama a `POST /api/auth/iniciar` una vez y recibe sus tokens (solo en modo compatible).
- Rutas públicas (sin token): productos, delegaciones, cursos, horarios de citas, condiciones de pedidos, registro de dispositivo, código SMS y `/api/auth/*`.

## Modos

| Modo | Qué hace |
|---|---|
| `compatible` (defecto) | Acepta peticiones con o sin token. Sirve para que las apps viejas sigan funcionando. |
| `estricto` | Exige `Authorization: Bearer` en rutas protegidas. El servidor no arranca si falta la tabla `refresh_token`. |

Pasar a `estricto` solo cuando la app nueva ya se haya abierto una vez en cada teléfono. Un dispositivo que nunca migró tendría que registrarse de nuevo y perdería el historial ligado al id viejo.

## Pasos para activarlo

1. `cd backend && npm install` (agrega `jose` 6.2.19).
2. Ejecutar la migración: `npm run db:correr -- ../db/22_tokens.sql` (el usuario de la app ya queda con permisos sobre la tabla). Si algún día se vuelve a correr el script 03, hay que correr también el 22.
3. En `backend/.env` agregar `JWT_SECRETO` con al menos 32 caracteres aleatorios, por ejemplo: `node -e "console.log(require('crypto').randomBytes(48).toString('base64url'))"`. En desarrollo, si falta, se genera uno temporal con aviso. En producción es obligatorio.
4. Reiniciar el backend. Debe imprimir `Autenticación con JWT en modo compatible.`
5. Compilar la app en Xcode e instalarla.
6. Cuando todos los dispositivos hayan abierto la app nueva, poner `AUTH_MODO=estricto`.

Pendientes que ya estaban de antes: ejecutar `21_datos_medicos.sql` en Workbench con avnadmin, y rotar el Auth Token de Twilio.

## Archivos tocados

### Backend

| Archivo | Motivo |
|---|---|
| `backend/src/seguridad/jwt.js` (nuevo) | Emite y verifica el JWT con algoritmo fijo, issuer, audience, tipo y expiración. |
| `backend/src/seguridad/refresco.js` (nuevo) | Refresh tokens en base de datos con rotación y revocación por familia. |
| `backend/src/seguridad/autenticacion.js` (nuevo) | Middleware de `/api`: valida el token e inyecta la identidad sin cambiar las rutas. |
| `backend/src/seguridad/limites.js` (nuevo) | Tope de 5 SMS por hora por teléfono. |
| `backend/src/seguridad/arranque.js` (nuevo) | Arma el módulo de seguridad y los avisos de producción. |
| `backend/src/rutas/auth.js` (nuevo) | `POST /api/auth/iniciar`, `/refrescar` y `/salir`. |
| `backend/src/rutas/dispositivos.js` | La respuesta agrega los tokens y conserva `id`. |
| `backend/src/rutas/registro.js` | Aplica el tope de SMS por teléfono. |
| `backend/src/sms.js` | Los teléfonos salen enmascarados (`***1234`) en los logs. |
| `backend/src/server.js` | Conecta el middleware, los límites por dispositivo, `X-Request-Id`, timeouts y avisos de arranque. |
| `backend/src/errores.js` | El log de errores incluye el id de la petición. |
| `backend/package.json`, `package-lock.json` | Dependencia `jose` y script `probar:seguridad`. |
| `backend/.env.example` | Documenta `JWT_SECRETO` y `AUTH_MODO`. |
| `backend/test/seguridad.test.js`, `backend/test/ayudas/baseSimulada.js` (nuevos) | 26 pruebas con una base simulada, sin tocar MySQL. |
| `db/22_tokens.sql` (nuevo), `db/LEEME.md` | Tabla `refresh_token` y su lugar en el orden de scripts. |

### Panel del personal

| Archivo | Motivo |
|---|---|
| `personal/src/auditoria.js` (nuevo) | Bitácora de accesos, salidas y cambios (sin cuerpos ni datos personales). Va a consola y a `personal/logs/auditoria.log`. |
| `personal/src/server.js` | Activa la bitácora y los timeouts. |
| `personal/src/sesion.js` | Cookie `SameSite=strict`, cierre por inactividad (8 h por defecto, antes 30 días) y aviso si `SESION_SECRETO` mide menos de 32 caracteres. |
| `personal/.env.example`, `personal/package.json` | Variables nuevas y script `probar`. |
| `personal/test/seguridad.test.js` (nuevo) | 6 pruebas. |

### App iOS

| Archivo | Motivo |
|---|---|
| `Comun/SesionAPI.swift` (nuevo) | Guarda los tokens en el Llavero (solo este dispositivo) y los renueva sin duplicar llamadas. |
| `Comun/ConexionSegura.swift` (nuevo) | Certificate pinning, apagado hasta tener dominio real. |
| `Comun/ClienteAPI.swift` | Agrega el Bearer, reintenta una vez si recibe 401 y guarda los tokens al registrar. |
| `Comun/Dispositivo.swift` | El Llavero acepta "solo este dispositivo" y `olvidar()` también borra los tokens. |
| `Emergencia/EmergencyAPI.swift` | Mismo Bearer y reintento para las llamadas de emergencia. |
| `Ventas/ProductosAPI.swift` | Usa la sesión con pinning. |
| `Chat/ChatModelo.swift` | El texto del chat deja de ser público en los logs del sistema. |
| `FichaMedica/Vistas/PrivacidadPantalla.swift` (nuevo) y las 3 vistas de la ficha | La ficha se tapa en el selector de apps. |
| `CruzRojaTests/SeguridadTests.swift` (nuevo) | Prueba de la vigencia del token. |

Los archivos Swift no se compilaron aquí. El proyecto usa carpetas sincronizadas, así que Xcode toma los archivos nuevos solo; hay que compilar (Cmd+B) para confirmar que no haya errores.

## Certificate pinning

Está construido pero apagado: `ConexionSegura.pines` está vacío y en Debug nunca se usa. Cuando exista el dominio real:

1. Sacar la huella SPKI (SHA-256 en base64) del certificado de producción.
2. Ponerla en `pines`, idealmente con una huella de respaldo del certificado siguiente.
3. Probar un build Release antes de publicar. Un pin equivocado deja la app sin conexión.

## Límites agregados

- 120 peticiones por minuto por dispositivo en `/api`.
- 30 llamadas de emergencia cada 10 minutos por dispositivo.
- 200 registros de dispositivo por día por IP, además del límite por minuto que ya existía.
- 30 peticiones por minuto por IP en `/api/auth`.
- 5 SMS por hora por teléfono.

## Otras notas

- Si falta la tabla `refresh_token` en modo compatible, el registro responde como antes y el refresco responde 503. En modo estricto el servidor no arranca.
- En producción el arranque avisa si `AUTH_MODO` sigue en compatible, si `SMS_MODO=consola` o si falta `TRUST_PROXY`.
- Queda pendiente el aviso de `zod` que reporta `npm audit`; no se tocó para no cambiar versiones del proyecto.
- Los zips no incluyen `.env`, `.env.local` ni `ca.pem`.
