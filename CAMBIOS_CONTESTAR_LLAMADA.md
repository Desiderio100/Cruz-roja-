# La llamada ya no entra sola: el operador la contesta

## Qué cambia

- Al tocar Emergencia, el teléfono muestra "Llamando a la delegación" y la llamada suena en la pantalla del operador hasta por 60 segundos.
- El operador ve quién llama (nombre, teléfono, si el teléfono está verificado) y decide cuándo presionar Contestar. Hasta entonces no se abre la sala de audio.
- Al contestar, el teléfono pasa solo a la llamada normal (audio, cámara bajo petición, transcripción y ficha).
- Si la persona cancela mientras suena, la llamada queda como perdida. Si nadie contesta en 60 segundos, también queda como perdida y el teléfono ofrece "Llamar por teléfono" (el respaldo con la línea de la delegación).
- En el sitio del operador hay pestañas: Entrantes (con un contador rojo), Historial y Fichas (ver `CAMBIOS_FICHAS_SIN_LLAMADA.md`). Entrantes es una tabla (Persona, Teléfono, Estado) con un punto rojo, el tiempo que llevan sonando y el botón Contestar; la más antigua lleva el botón relleno. Historial muestra las últimas 50 llamadas de la persona que lo ve (las que contestó, más las perdidas de la delegación; ver `CAMBIOS_ACCESO_POR_PERSONA.md`), cada una como Contestada o Perdida (las dos en negritas) con su fecha y hora. Si llega una llamada nueva mientras se ve otra pestaña, la página pasa sola a Entrantes. Ya no hay tabla de perdidas ni botón Devolver llamada en esas tablas.
- Se quitaron los textos de instrucción y descripción del sitio del personal y de la administración de la tienda, la palabra "Llamadas" o "Citas" junto a Cruz Roja Mexicana en el encabezado y el rol y la delegación junto a Cerrar sesión. El encabezado "Acción" de la tabla de Entrantes y de la de Citas sigue ahí pero oculto a la vista, para lectores de pantalla. Se conservaron los avisos de Stripe, la confirmación de reembolso y los mensajes de error.
- Si dos operadores presionan Contestar al mismo tiempo, solo uno se queda con la llamada. El otro recibe el aviso "La llamada ya no está disponible".
- Un operador no puede contestar otra llamada mientras tiene una abierta.

## Cómo funciona

```
iPhone                         backend (3000)                 operador (4000)
  | POST /api/llamadas  ------>  llamada = 'entrante'
  | GET  .../estado cada 2 s     (suena)  <---- /Llamadas/Entrantes cada 2 s
  |                                              botón Contestar
  |                              llamada = 'en_curso'  <---- POST /Llamadas/Contestar
  | estado = en_curso
  | POST .../sala  ----------->  token de LiveKit
```

- El teléfono no puede poner la llamada en 'en_curso'. Solo el operador, a través del procedimiento `llamada_contestar`.
- Mientras la llamada está 'entrante', el backend no entrega token de sala (responde 409).
- El sitio del operador suena con dos pitidos cortos cada 2 segundos y cambia el título de la pestaña. El navegador solo deja sonar después de un primer clic en la página.

## Archivos

- `db/17_historial_llamadas.sql` (nuevo): procedimiento `llamadas_historial_listar` para la tabla del historial.
- `db/16_contestar_llamada.sql` (nuevo): procedimientos `llamada_actual`, `llamadas_entrantes_listar` y `llamada_contestar`. Si existe la cuenta `cruzroja_web` con permisos por procedimiento, el mismo script le da EXECUTE sobre los tres.
- `backend/src/rutas/llamadas.js`: la llamada nace 'entrante'; nueva ruta `GET /api/llamadas/:id/estado`; el teléfono ya no puede mandar 'en_curso'; cortar mientras suena la deja 'perdida'.
- `personal/src/repositorio.js`, `personal/src/rutas/llamadas.js`: rutas `/Llamadas/Entrantes`, `/Llamadas/Contestar` y `/Llamadas/Historial`. Se quitó la asignación automática y la ruta de perdidas (y la variable `PERDIDAS_HORAS`).
- `personal/src/vistas/llamadas.js`, `personal/publico/js/llamadas.js`, `personal/publico/css/estilos.css`: pestañas Entrantes e Historial, el botón Contestar y el timbre.
- `CruzRoja/Emergencia/EmergencyAPI.swift`, `EmergencyCallView.swift`, `EmergenciaInicio.swift`: pantalla de espera, consulta del estado cada 2 segundos (hasta 75 s), botón Cancelar, y pantalla "Nadie contestó".

## Para ponerlo a funcionar

1. En MySQL Workbench, conectado como avnadmin a Aiven, ejecuta completos `db/16_contestar_llamada.sql` y después `db/17_historial_llamadas.sql`. Se pueden repetir. Cada uno lista al final lo que creó.
2. Reinicia el backend (puerto 3000) y el sitio del personal (puerto 4000).
3. Compila la app en Xcode.

## Pruebas hechas

- Base de datos: MySQL 8.0.46 local con el esquema del proyecto. Se probó llamar, contestar, doble contestación, llamada vencida a los 60 segundos y operador con llamada abierta.
- Backend: llamada nueva 'entrante'; consulta de estado desde otro dispositivo (404) y sin encabezado (400); PATCH 'en_curso' rechazado; cortar mientras suena queda 'perdida'; sala bloqueada con 409 hasta contestar; después de contestar, 'en_curso' y luego 'finalizada'.
- Sitio del operador: Playwright contra la base local. pestañas sin llamadas sonando, historial con ambos estados en negritas, llegada de una llamada estando en Historial (pasa a Entrantes y sube el contador), dos llamadas sonando a la vez (la más antigua con botón relleno), cambio de pestaña con las flechas del teclado, contestar la primera (la segunda sigue sonando), pantalla de llamada con la ficha y recarga que retoma la llamada. De la limpieza de textos, solo se revisó en navegador el sitio del personal; las pantallas de la tienda con sesión iniciada solo se revisaron por sintaxis.
- No se probó: la app de iPhone. Aquí no hay Xcode, así que los cambios en Swift no se compilaron.

## Detalles a tener en cuenta

- Si el operador deja una llamada ya terminada en pantalla sin presionar Finalizar, no le suenan llamadas nuevas hasta que la cierre.
- Los procedimientos anteriores `llamada_abrir_siguiente` y `llamadas_perdidas_listar` siguen en la base pero ya nada los usa.
- El botón Devolver llamada que aparece en la pantalla de una llamada en curso (barra de abajo) no se tocó.
