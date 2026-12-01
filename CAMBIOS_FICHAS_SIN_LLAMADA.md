# Fichas sin llamada y lista de fichas

## Qué cambia

- En la pantalla Llamadas hay un botón "Nueva ficha" junto al título. Abre su propia pantalla con la misma Ficha de emergencia de siempre, sin nada de la llamada, y una barra con Cancelar y Guardar ficha. Sirve para quien llama por teléfono porque no tiene internet.
- No se puede guardar una ficha totalmente vacía.
- Al guardar, el operador regresa a la lista de fichas y la nueva aparece arriba.
- Hay una tercera pestaña, Fichas (junto a Entrantes e Historial), con una tabla de Fecha, Nombre, Celular y Motivo. Se actualiza sola cada 10 segundos.
- La lista junta las fichas capturadas a mano y las de llamadas que ya se contestaron (en curso o terminadas). No aparecen las de llamadas que siguen sonando ni las perdidas.
- Todos los operadores de una delegación ven todas las fichas de esa delegación y todos pueden abrirlas y modificarlas. Una delegación no ve las fichas de otra.
- Al hacer clic en una fila se abre la ficha con sus datos, la fecha arriba a la derecha y la barra Volver a Fichas y Guardar ficha. Guardar muestra "Ficha guardada a las HH:MM".
- Si el operador está en una llamada y abre una ficha de la lista, esta se abre en otra pestaña del navegador para no cerrar la llamada.
- Mientras alguien está en la pantalla de una ficha no le suenan las llamadas nuevas, porque el timbre vive en la pantalla Llamadas.
- Las fichas de llamadas por internet se siguen llenando solas con la IA mientras nadie las haya modificado a mano; ahora cualquier operador de la delegación que las modifique cuenta como modificación.

## Qué guarda la base

La tabla `ficha` sigue siendo una sola. Ahora `llamada_id` puede estar vacío (ficha a mano) y la tabla guarda la delegación, quién la creó y cuándo. A las fichas que ya existían se les pone la delegación y la fecha de su llamada. Un disparador pone la delegación a las fichas que el backend crea con una llamada, así que el backend no cambió.

## Archivos

- `db/19_fichas_sin_llamada.sql` (nuevo): cambia la tabla `ficha`, crea el disparador `ficha_antes_de_insertar` y los procedimientos `ficha_crear`, `fichas_listar`, `ficha_leer` y `ficha_actualizar`, con EXECUTE para `cruzroja_web` si esa cuenta existe con permisos por procedimiento.
- `personal/src/ficha.js`, `personal/src/rutas/fichas.js`, `personal/src/vistas/fichas.js`, `personal/src/repositorio.js`, `personal/src/server.js`, `personal/src/zona.js`: rutas `/Fichas/Nueva`, `/Fichas/Lista`, `/Fichas/:id`, `/Fichas/Crear` y `/Fichas/Guardar`. Solo entra el rol operador.
- `personal/publico/js/fichas.js` (nuevo), `personal/publico/js/llamadas.js`, `personal/src/vistas/llamadas.js`, `personal/publico/css/estilos.css`: pantalla de ficha, pestaña Fichas y botón Nueva ficha.

## Para ponerlo a funcionar

1. En MySQL Workbench, conectado como avnadmin a Aiven, ejecuta completo `db/19_fichas_sin_llamada.sql` (después del 16, 17 y 18). Debe terminar mostrando los cuatro procedimientos y `llamada_id` con `acepta_nulo` en YES. Se puede repetir.
2. Reinicia el sitio del personal (puerto 4000). El backend no se toca.

## Pruebas hechas

Base MySQL 8.0.46 local con el sitio del personal y el backend corriendo, 31 comprobaciones en navegador más pruebas directas a la base:

- Botón y pestañas, columnas de la tabla, flechas del teclado entre las tres pestañas.
- Ficha vacía rechazada; celular y lesionados no válidos marcados; nombre demasiado largo rechazado.
- Guardar una ficha nueva, verla arriba de la lista, abrirla con clic, editarla, recargar y confirmar que quedó guardada.
- Otro operador de la misma delegación la ve y la modifica, y el primero ve el cambio. Un operador de otra delegación ve la lista vacía, recibe 404 al abrirla y error al intentar guardarla.
- Recepción y especialista reciben redirección o 403 en todas las rutas de fichas. Sin sesión se redirige al acceso.
- La ficha de una llamada que suena no aparece; al contestarla sí. Abierta desde la lista durante la llamada, se abre en otra pestaña y la llamada sigue.
- Se repitió la prueba de pestañas Entrantes e Historial sin cambios.
- El script 16 se corrió dos veces seguidas sin error.
- No se probó la app de iPhone.

## Límites

- La lista muestra las 100 fichas más recientes de la delegación.
- Dos operadores que modifican la misma ficha a la vez: gana el último que guarda.
- Las fichas no se pueden borrar.
