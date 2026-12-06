# Cada persona del personal ve solo lo suyo

## Qué cambia

- Hay tres tipos de cuenta en el sitio del personal:
  - **Operador:** contesta llamadas. Ve las llamadas que suenan (son de todos hasta que alguien contesta), su propia llamada en curso y su propio historial. Las llamadas perdidas aparecen en el historial de todos los operadores de la delegación, porque nadie las atendió. Las que contestó otro operador no aparecen.
  - **Especialista (nuevo):** nutriólogo o psicólogo. Está ligado a un especialista de la tabla `especialista`. Ve en Citas solo la agenda de ese especialista y solo él o ella puede posponer sus citas.
  - **Recepción (el rol `administrativo` de siempre):** ve las citas de todos los especialistas de su delegación, pero solo para consultar. No tiene botón Posponer y, aunque alguien lo intente a mano, el servidor lo rechaza.
- Un operador no puede abrir Citas y un especialista o recepción no puede abrir Llamadas ni contestar.
- Para el especialista, la pantalla de Citas no muestra el filtro de Servicio, porque solo tiene un servicio.
- Las llamadas ya eran de cada operador desde antes (ficha, transcripción, finalizar, audio). Se probó que otro operador recibe error al intentar leerlas o cambiarlas.

## Dónde se aplica

La regla vive en la base de datos, no solo en las pantallas. Si alguien manda una solicitud a mano con la sesión de otra persona o de otro rol, el procedimiento la rechaza.

## Archivos

- `db/18_acceso_por_persona.sql` (nuevo): agrega el valor `especialista` al rol de `personal`, la columna `especialista_id` (obligatoria para especialistas y vacía para los demás) y vuelve a crear `citas_del_dia`, `cita_posponer_personal` y `llamadas_historial_listar`.
- `personal/src/sesion.js`, `personal/src/rutas/citas.js`, `personal/src/vistas/citas.js`, `personal/publico/css/estilos.css`: permisos por rol, tabla sin columna de acción para recepción y filtro de servicio oculto para el especialista.

## Para ponerlo a funcionar

1. En MySQL Workbench, conectado como avnadmin a Aiven, ejecuta completo `db/18_acceso_por_persona.sql`. Debe terminar mostrando los tres procedimientos y las columnas `rol` y `especialista_id`. Se puede repetir.
2. Reinicia el sitio del personal (puerto 4000).
3. Las cuentas de especialista y de recepción se dan de alta aparte, cada una con su propia matrícula de 25 letras y números. La base guarda solo su huella. Para dar de baja a alguien: `UPDATE personal SET activo = 0 WHERE id = '<id de la cuenta>';`.
4. Si hoy hay cuentas `administrativo` que en realidad son de un especialista, déjalas como recepción solo si deben ver todo. Para que sean de un especialista, crea la cuenta nueva y dale de baja a la anterior.

## Pruebas hechas

Base MySQL 8.0.46 local con el sitio del personal y el backend corriendo, y 25 comprobaciones con cuentas distintas:

- Recepción ve las 8 citas de la delegación, sin botón ni columna de acción, y recibe 403 si intenta posponer.
- Un especialista ve solo sus citas, tanto en la pantalla como en la lista que pide el navegador. Al intentar posponer una cita de otro especialista (de otro servicio o del mismo) recibe "la cita no es de este especialista". Pospone bien las suyas.
- Un especialista recibe 403 en el historial de llamadas y al contestar. Un operador recibe 403 en citas y es redirigido si abre la pantalla.
- Un operador contesta una llamada: el otro operador no la ve en su historial y recibe error al intentar leer su transcripción, finalizarla o editar su ficha. Las llamadas perdidas las ven los dos.

## Límites

- Las pantallas de la tienda (`/admin`) no cambiaron. Las cuentas de especialista se crean solo con matrícula, sin usuario ni contraseña, así que no pueden entrar a la tienda.
- La tienda y el sitio del personal comparten la tabla `personal`. El rol nuevo `especialista` no tiene ningún permiso en la tienda.

## Alergias en las citas de nutrición

- Al agendar una cita de Nutrición, la app manda `allergies` (alergias de tipo Alimentos, separadas por coma) solo si la persona las llenó y tiene prendido "Compartir con el operador en llamadas". Psicología no manda nada y el backend ignora el campo aunque llegue.
- El backend guarda el texto en `cita.alergias` justo después de `cita_agendar`, con `UPDATE cita SET alergias = ? WHERE id = ? AND dispositivo_id = ?`.
- En "Citas del día" la columna "Alergias" (entre Teléfono y Estado) solo existe en la tabla de Nutrición; queda vacía si la persona no mandó alergias. Psicología se ve igual que antes. Lo ve cada persona según su acceso, igual que el resto de la fila.
