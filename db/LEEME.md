# Base de datos de la App Cruz Roja – MySQL 8.0 o superior

Scripts para crear la base `cruzroja` en Aiven (MySQL 8.4) y, más adelante, en la máquina virtual de la escuela.

| Orden | Archivo | Qué hace |
|---|---|---|
| 1 | `01_esquema.sql` | Crea la base (si no existe), tablas, vistas, funciones, procedimientos y disparadores |
| 2 | `02_datos_prueba.sql` | Datos ficticios para desarrollo (delegaciones, especialistas, productos, tutoriales, un curso) |
| 3 | `03_permisos_app.sql` | Deja a `cruzroja_app` con los permisos mínimos y muestra la lista al final |
| 4 | `04_pruebas.sql` | 18 pruebas + una comprobación final. No deja datos. Funciona en Aiven y en local (guarda los resultados en una variable: Aiven no permite tablas `MEMORY` ni tablas sin llave primaria). Córrelo al final, después del 15 |
| 5 (opcional) | `05_usuarios_desarrollo.sql` | Da permisos de desarrollo (crear y cambiar tablas) a los compañeros del equipo |
| 6 (opcional) | `06_agregar_productos.sql` | Plantilla para agregar productos al catálogo "Productos con causa". Se puede repetir; cada corrida agrega lo que escribas |
| 7 | `07_citas_rutinas.sql` | Rutinas que usa la API para dispositivos y citas (`especialista_libre`, `dispositivo_registrar`, `citas_del_dispositivo`, `cita_agendar`, `cita_cancelar`, `cita_reprogramar`). Son las versiones **que corren en Aiven** (exportadas el 26/nov/2026); cada una se borra y se vuelve a crear, así que correrlo en Aiven deja lo mismo. Para cambiar una, edítala aquí y vuelve a correr el archivo. Se puede repetir. Necesita avnadmin |
| 8 | `08_pedidos.sql` | Pagos con Stripe: tablas `pedido` y `evento_stripe`. Se puede repetir. **Después corre otra vez el `03`** para darle permisos a `cruzroja_app` sobre las tablas nuevas |
| 9 | `09_pedidos_admin.sql` | Sitio de administración de pedidos: agrega a `pedido` el estado de envío, la guía y el reembolso (columnas, reglas e índice). Corre **después del `08`**. Se puede repetir: si ya está aplicado, no hace nada. No cambia permisos, así que no hace falta volver a correr el `03`. Las cuentas del personal se crean con `npm run crear:personal` (en `backend/`) |
| 10 | `10_modo_personal.sql` | Panel del personal (llamadas y citas, carpeta `personal/`): entrada con matrícula en `personal`, tablas `intento_acceso` y `transcripcion`, y los 11 procedimientos del panel. Es copia exacta de lo que **ya está en Aiven**: ahí no hace falta correrlo (si lo corres no pasa nada). Sirve para una base nueva. Se puede repetir y no cambia permisos |
| 11 | `11_llamada_en_vivo.sql` | Llamada en vivo (HU09): deja que `cruzroja_app` guarde y lea la transcripción de la llamada (`GRANT SELECT, INSERT` sobre `transcripcion`). Ya está aplicado en Aiven. Necesita avnadmin. Se puede repetir |
| 12 | `12_cursos_y_centros.sql` | HU11 y HU14: agrega `duracion` y `costo_mxn` a `curso`, `direccion` y `referencia` a `delegacion`, los 8 centros de Monterrey que tenía la app como delegaciones (desde aquí la app toma todos los centros de la base) y los 4 cursos de Capacitación con sus lugares ocupados ("RCP para adultos" queda lleno). Se puede repetir. Necesita avnadmin o un usuario dev; desde `backend/`: `npm run db:correr -- ../db/12_cursos_y_centros.sql`. No cambia permisos |
| 13 | `13_capacitacion.sql` | HU14: inscripciones con folio `CAP-000001`, estado (confirmada o cancelada) y cupo cuidado por la base aunque alguien inserte a mano; duración en minutos (`duracion_min`); vistas `curso_resumen` y `curso_inscritos` para el personal y los procedimientos `curso_crear`, `cursos_proximos`, `curso_inscribir`, `inscripciones_del_dispositivo` e `inscripcion_cancelar`. Convierte lo del 12 sin borrar datos. Se puede repetir. Necesita avnadmin |
| 14 | `14_directorio_nuevo_leon.sql` | HU11: el directorio **oficial** de Cruz Roja Nuevo León (6 unidades con línea de urgencias 24 h, teléfono de la unidad, dirección, referencia y horario). Convierte la de prueba de Monterrey (id 2) en la Sede Alfonso Reyes, desactiva las inventadas del 02 y del 12 y oculta sus cursos. Se puede repetir |
| 15 (opcional) | `15_agregar_cursos.sql` | Plantilla para que el personal dé de alta cursos (con la hora de Monterrey). Cada corrida agrega los que escribas |
| 16 | `16_contestar_llamada.sql` | La llamada ya no entra sola: suena hasta 60 segundos y el operador la contesta. Crea `llamada_actual`, `llamadas_entrantes_listar` y `llamada_contestar`, y les da EXECUTE a `cruzroja_web` si esa cuenta existe con permisos por procedimiento. Se puede repetir. Necesita avnadmin |
| 17 | `17_historial_llamadas.sql` | Historial de llamadas del sitio del personal: crea `llamadas_historial_listar` (las últimas 50 llamadas de la delegación, contestadas y perdidas) y le da EXECUTE a `cruzroja_web` si esa cuenta existe con permisos por procedimiento. Se puede repetir. Necesita avnadmin. Reemplaza a `llamadas_perdidas_listar`, que queda sin uso. El `18` lo vuelve a crear para que cada operador vea solo sus llamadas |
| 18 | `18_acceso_por_persona.sql` | Cada persona del sitio del personal ve solo lo suyo: agrega el rol `especialista` y la columna `personal.especialista_id`, y vuelve a crear `citas_del_dia`, `cita_posponer_personal` y `llamadas_historial_listar`. Corre **después del 16 y el 17**. Se puede repetir (si la columna ya existe no cambia la tabla). Necesita avnadmin. Detalles y cómo dar de alta cuentas en `CAMBIOS_ACCESO_POR_PERSONA.md` |
| 19 | `19_fichas_sin_llamada.sql` | Fichas sin llamada y lista de fichas para los operadores: `ficha.llamada_id` pasa a ser opcional y la tabla guarda delegación, quién la creó y cuándo; crea el disparador `ficha_antes_de_insertar` y los procedimientos `ficha_crear`, `fichas_listar`, `ficha_leer` y `ficha_actualizar`, con EXECUTE para `cruzroja_web` si esa cuenta existe con permisos por procedimiento. Corre **después del 18**. Se puede repetir. Necesita avnadmin. Detalles en `CAMBIOS_FICHAS_SIN_LLAMADA.md` |
| 21 | `21_datos_medicos.sql` | Datos médicos en llamadas y citas: `llamada` gana `contacto_nombre`, `contacto_parentesco`, `contacto_telefono`, `tipo_sangre` y `alergias`; `cita` gana `alergias`. `llamada_detalle` devuelve esos cinco datos al final y `citas_del_dia` devuelve `alergias` solo con valor para nutrición. Corre **después del 19**. Se puede repetir. No cambia permisos, así que no hace falta volver a correr el `03` |
| 22 | `22_tokens.sql` | Seguridad de la API (JWT): crea la tabla `refresh_token` (solo guarda la huella de cada token de renovación) y le da permisos a `cruzroja_app` solo sobre esa tabla. Corre **después del 21**. Se puede repetir. Necesita avnadmin; desde `backend/`: `npm run db:correr -- ../db/22_tokens.sql`. Si vuelves a correr el `03`, corre este otra vez |
| – | `99_borrar_todo_SOLO_DESARROLLO.sql` | Borra la base completa. Solo para volver a empezar |
| – | `diagrama/er.py`, `diagrama/er.png` | Diagrama entidad-relación y el programa que lo dibuja |

**Base nueva:** 01 → 02 → 03 → 07 → 08 → 03 → 09 → 10 → 11 → 12 → 13 → 14 → (15) → 16 → 17 → 18 → 19 → 21 → 22 → 04.
**Aiven ya está al día** (26/nov/2026: se corrieron 07, 13, 14 y 15, y el 04 dio 19/19 OK). Los scripts 16 a 19 (llamada contestada por el operador, historial, acceso por persona y fichas sin llamada) todavía no están corridos en Aiven. Desde ese día
estos scripts reconstruyen exactamente la base de Aiven. Para que siga así, **cualquier cambio de
estructura o de rutinas se hace en estos archivos y luego se corre en Aiven**, no al revés.

Cosas de Aiven que conviene saber:
- Su `sql_mode` incluye `ANSI`: las comillas dobles son nombres de columna. Los textos van con comillas simples.
- Exige llave primaria en toda tabla (también en las temporales) y no permite el motor `MEMORY`.

## Administrar los cursos de capacitación (personal de Cruz Roja)

Todo se hace desde MySQL Workbench; la app solo muestra los cursos y recibe inscripciones.
Las horas que escribes y las que ves en las vistas son **de Monterrey**; en las tablas se guardan en UTC.

| Para | Escribe |
|---|---|
| Ver todos los cursos, con inscritos, lugares y estado (`abierto`, `lleno`, `ya_empezo`, `oculto`) | `SELECT * FROM curso_resumen;` |
| Ver quién se inscribió a un curso | `SELECT * FROM curso_inscritos WHERE curso_id = 3;` |
| Crear un curso | Edita y corre `15_agregar_cursos.sql`, o una línea `CALL curso_crear(...)` |
| Ocultar o cancelar un curso (no se borra) | `UPDATE curso SET activo = 0 WHERE id = 3;` |
| Cambiar el cupo | `UPDATE curso SET cupo = 30 WHERE id = 3;` |
| Cancelar una inscripción | `UPDATE inscripcion_curso SET estado = 'cancelada' WHERE folio = 'CAP-000001';` |

Reglas que cuida la base: nunca se pasa del cupo, ni con dos inscripciones al mismo tiempo; el cupo
no baja de los inscritos confirmados; un celular no se inscribe dos veces al mismo curso; un curso con
inscripciones no se puede borrar; una inscripción cancelada no se reactiva (se hace una nueva). La vista
`curso_inscritos` tiene nombres y teléfonos: `cruzroja_app` no tiene permiso para leerla.

## Directorio de delegaciones

Se cambia en la base (`14_directorio_nuevo_leon.sql` o un `UPDATE delegacion ...`); la app lo baja sola
de `GET /api/delegaciones`. Después regenera la copia que trae la app, `CruzRoja/CentroCercano/delegaciones.json`
(se usa solo si el teléfono nunca ha tenido internet), con la respuesta de esa ruta.

## Antes de empezar

1. En MySQL Workbench, abre tu conexión de Aiven **con el usuario `avnadmin`** (doble clic en la tarjeta de la conexión; te pide la contraseña de `avnadmin`).
2. En Aiven (pestaña **Users** del servicio) ya debe existir el usuario `cruzroja_app`. Solo se necesita para el paso 3.

## Cómo correr cada archivo (se repite igual con los 4)

1. Menú **File > Open SQL Script…** (Mac: ⌘⇧O) y elige el archivo. Se abre en una pestaña nueva con el código.
2. Pulsa el **primer rayo amarillo** de la barra de la pestaña (el que dice *Execute the selected portion of the script or everything if there is no selection*; Mac: ⌘⇧↵). **No** el rayo con la "I".
3. Abajo, en **Output > Action Output**, cada línea debe tener un círculo verde. Si alguna sale roja, copia el texto del error y mándamelo.
4. Para ver las tablas nuevas: en el panel izquierdo, pestaña **Schemas**, clic derecho > **Refresh All** y abre `cruzroja`.

Qué esperar en cada uno:

- **01**: todo verde. En Schemas aparecen 17 tablas, 4 vistas y 8 rutinas (procedimientos y funciones).
- **02**: todo verde.
- **03**: al final se abre una tabla "Grants for cruzroja_app@%". Debe empezar con `GRANT USAGE ON *.*` y tener solo líneas de `` `cruzroja`.`...` `` y `GRANT EXECUTE ON `cruzroja`.*`. **No** debe aparecer `WITH GRANT OPTION`, `DELETE`, ni nada sobre otras bases.
- **04**: al final se abre una tabla con una fila por prueba. Todas deben decir `OK` y la última fila (99) debe decir `TODO BIEN`. Si una dice `FALLÓ`, la columna `detalle` explica por qué.

## Si algo sale mal

- **Error 1046 "No database selected"**: no corriste el archivo completo. Cierra la pestaña, ábrelo de nuevo y usa el rayo de todo el script.
- **Error 1044, 1142 o 1227 "Access denied"**: no estás conectado como `avnadmin`.
- **03 dice "el usuario no existe"**: crea `cruzroja_app` en la consola de Aiven y vuelve a correr el 03.
- **El 01 se detuvo a la mitad**: corre `99_borrar_todo_SOLO_DESARROLLO.sql` y empieza otra vez desde el 01.
- **Cualquier archivo se puede volver a correr** salvo el 01 y el 02 (esos fallan si ya hay datos); el 03 y el 04 sí se pueden repetir las veces que quieras.

## Comprobación opcional de que la app no puede de más

Abre una conexión nueva en Workbench con el usuario `cruzroja_app` (la contraseña es la que Aiven mostró) y corre esto, que **debe dar error**:

```sql
DELETE FROM cruzroja.llamada WHERE id = 'x';
```

Debe responder `Error Code: 1142. DELETE command denied to user 'cruzroja_app'...`. Si en cambio dice "0 row(s) affected", la app sí puede borrar y hay que revisar el 03.

## Usuarios de desarrollo para el equipo (opcional)

Para que todos en el equipo puedan ver y editar datos y crear o cambiar tablas, sin darles `avnadmin`:

1. En Aiven, pestaña **Users** del servicio > **Add service user**: crea un usuario por persona (por ejemplo `dev_ana`, `dev_luis`). Copia la contraseña de cada uno.
2. Abre `05_usuarios_desarrollo.sql` y edita **solo** la línea `SET @zz_usuarios = '...'` con los nombres separados por comas.
3. Córrelo como `avnadmin` (igual que los demás). Al final aparece una tabla con los permisos de cada persona.
4. Pásale a cada quien su usuario, su contraseña, el host, el puerto, la base `cruzroja` y el `ca.pem`.

Pueden crear, cambiar y borrar **tablas e índices** y editar datos. No pueden crear ni cambiar disparadores, procedimientos, funciones ni vistas, ni crear usuarios. Esas piezas guardan el nombre de quien las crea, y si esa persona se borra después, dejan de funcionar; las cambia `avnadmin` con el `01`. También pueden vaciar tablas y borrar la base completa, así que acuerden no hacerlo. Los cambios de estructura que hagan deben anotarse en el `01`, para que la base y los scripts no se desfasen. Para quitar a alguien: `DROP USER 'dev_ana'@'%';`

## Agregar productos al catálogo (opcional)

1. Abre `06_agregar_productos.sql` y edita las líneas marcadas `<== EDITA`: nombre, precio, causa, dirección de la foto (o `NULL`) y enlace oficial de compra. Los enlaces deben empezar con `https://`; si no, el servidor no se los entrega a la app.
2. Córrelo como `avnadmin` o con tu usuario dev, igual que los demás. Al final aparece la lista con el `id` de cada producto.
3. Para quitar un producto de la app sin borrarlo: `UPDATE producto SET activo = 0 WHERE id = 5;` (cambia el 5 por su `id`).
4. La app tarda hasta 1 minuto en verlo (el servidor guarda la lista 60 segundos). Jala la pantalla hacia abajo para actualizar.

## Para el backend

- Conexión siempre con TLS: usa el certificado `ca.pem` de Aiven y el modo `VERIFY_CA`.
- Guarda las fechas y horas en UTC (`DATETIME(3)`) y conviértelas a hora local al mostrarlas.
- No cambies el `sql_mode` de tu conexión (debe seguir en modo estricto).
- Los ids son UUID versión 4 (`CHAR(36)`). Genera el tuyo y pásalo en el INSERT cuando necesites conocerlo al instante.
- Usa `CALL` para los procedimientos: `delegacion_mas_cercana`, `horarios_disponibles`, `personal_login_fallido`, `personal_login_exitoso`.

## Migrar a la máquina virtual

Ver la sección 8 del PDF de diseño (`Diseno_backend_ciberseguridad_Cruz_Roja_v2_MySQL.pdf`). Resumen: confirma la versión de MySQL o MariaDB de la VM, saca un `mysqldump --routines --triggers --events --single-transaction --set-gtid-purged=OFF --ssl-ca=ca.pem`, quita los `DEFINER=avnadmin@%` o crea ese usuario allá, crea `cruzroja_app` con tu contraseña y corre `03` y `04`.
