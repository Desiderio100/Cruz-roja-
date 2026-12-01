-- =====================================================================
-- 15_agregar_cursos.sql  (MySQL 8.0 o superior)
-- Da de alta cursos de capacitación. La app los muestra en Capacitación > Cursos en
-- cuanto se crean (jala la lista hacia abajo para actualizar).
-- Se puede correr las veces que quieras: cada corrida AGREGA los cursos que escribas abajo.
--
-- CÓMO USARLO (MySQL Workbench), conectado como avnadmin o como tu usuario dev:
--   1. Edita las líneas marcadas  <== EDITA  (una línea CALL por curso).
--   2. File > Open SQL Script... > este archivo > primer rayo amarillo (Execute all).
--   3. Al final aparece la lista de cursos con su número (id), inscritos y lugares.
--
-- CADA CALL curso_crear(...) LLEVA, EN ESTE ORDEN:
--   1. Sede          El nombre EXACTO de la delegación (ver la lista con la consulta de abajo).
--   2. Título        De 3 a 200 letras.
--   3. Descripción   Qué se aprende. Puede ser NULL.
--   4. Inicio        'AAAA-MM-DD HH:MM' en HORA DE MONTERREY. Debe ser una fecha futura.
--   5. Duración      En minutos (de 15 a 1440). Ejemplo: 240 = 4 horas.
--   6. Cupo          Lugares (1 o más).
--   7. Costo         En pesos, sin $ ni comas. 0 = gratuito.
--   8. Lugar         Aula o dirección, o NULL para usar la dirección de la delegación.
--
-- SEDES DISPONIBLES:
--     SELECT id, nombre, direccion FROM delegacion WHERE activa = 1;
--
-- OTRAS TAREAS FRECUENTES (cambia el 3 por el id del curso):
--   Ver inscritos de un curso:   SELECT * FROM curso_inscritos WHERE curso_id = 3;
--   Ocultar o cancelar un curso: UPDATE curso SET activo = 0 WHERE id = 3;   (no se borra)
--   Volver a mostrarlo:          UPDATE curso SET activo = 1 WHERE id = 3;
--   Cambiar el cupo:             UPDATE curso SET cupo = 30 WHERE id = 3;
--                                (no deja bajarlo por debajo de los inscritos confirmados)
--   Cambiar fecha y hora:        UPDATE curso SET inicio = CONVERT_TZ('2026-12-20 10:00', '-06:00', '+00:00') WHERE id = 3;
--   Cancelar una inscripción:    UPDATE inscripcion_curso SET estado = 'cancelada' WHERE folio = 'CAP-000001';
-- =====================================================================
USE cruzroja;
SET NAMES utf8mb4;

CALL curso_crear((SELECT id FROM delegacion WHERE nombre = 'Cruz Roja Monterrey (Sede Alfonso Reyes)'),   -- <== EDITA
                 'Primeros auxilios básicos',
                 'Valorar a una persona lesionada, controlar hemorragias, atender quemaduras y actuar mientras llega la ambulancia.',
                 '2026-12-12 10:00', 240, 20, 350, NULL);

CALL curso_crear((SELECT id FROM delegacion WHERE nombre = 'Cruz Roja San Pedro (Unidad Corregidora)'),   -- <== EDITA
                 'RCP para adultos',
                 'Reanimación cardiopulmonar paso a paso y uso del desfibrilador (DEA).',
                 '2026-12-13 09:00', 180, 15, 300, NULL);

CALL curso_crear((SELECT id FROM delegacion WHERE nombre = 'Cruz Roja Santa Catarina'),                   -- <== EDITA
                 'Primeros auxilios pediátricos',
                 'Atragantamiento, fiebre, caídas y RCP en bebés y niños.',
                 '2026-12-19 16:00', 180, 12, 300, NULL);

CALL curso_crear((SELECT id FROM delegacion WHERE nombre = 'Cruz Roja Escobedo'),                         -- <== EDITA
                 'Prevención de accidentes en el hogar',
                 'Identificar riesgos en casa y armar un botiquín básico.',
                 '2027-01-16 18:00', 90, 40, 0, NULL);

-- Revisa el resultado.
SELECT id, titulo, sede, inicio_monterrey, duracion_min, cupo, inscritos, lugares_disponibles, costo_mxn, estado
  FROM curso_resumen
 ORDER BY inicio_utc;
