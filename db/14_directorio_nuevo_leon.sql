-- =====================================================================
-- 14_directorio_nuevo_leon.sql  (MySQL 8.0 o superior)
-- Carga en la tabla delegacion las unidades REALES de Cruz Roja Mexicana en Nuevo León.
-- La app las baja de GET /api/delegaciones. CruzRoja/CentroCercano/delegaciones.json es la
-- copia que trae la app para la primera vez sin internet: si cambias el directorio, vuelve
-- a generarla (ver LEEME.md).
--
-- FUENTE: https://cruzrojanuevoleon.org/contacto y https://cruzrojanuevoleon.org/linares
--         (consultadas el 26 de noviembre de 2026). Coordenadas de OpenStreetMap.
--   * telefono_cecom es la línea de urgencias 24 h, que es a donde se llama en una emergencia
--     (81 1477 1477 en el área metropolitana). telefono_unidad es el de cada unidad, que
--     atiende en su horario.
--   * Linares: el sitio oficial da dos números distintos; confirmarlos con la delegación.
--
-- QUÉ HACE
--   1. Si existe 'Cruz Roja Monterrey (prueba)' (de 02_datos_prueba.sql), la convierte en la
--      sede real de Alfonso Reyes. Conserva su id (2), así la agenda de citas y los cursos de
--      prueba siguen apuntando a ella.
--   2. Agrega o corrige las 6 unidades (se busca por nombre).
--   3. Desactiva las delegaciones de prueba y las de 12_cursos_y_centros.sql (teléfonos
--      inventados); no se borran. Así Emergencia solo ofrece unidades reales.
--      04_pruebas.sql sigue usando las de prueba dentro de su transacción.
--   4. Oculta (activo = 0) los cursos cuya sede quedó desactivada, como los 4 de ejemplo del 12.
--
-- CÓMO CORRERLO (MySQL Workbench), conectado como avnadmin o como tu usuario dev:
--   File > Open SQL Script... > este archivo > rayo amarillo solo (Execute all).
--   Se puede correr las veces que quieras. Va después de 13_capacitacion.sql (que agrega
--   la columna horario).
-- =====================================================================
USE cruzroja;
SET NAMES utf8mb4;

-- 0. Teléfono de la unidad (si todavía no existe la columna).
SET @zz_ya := (SELECT COUNT(*) FROM information_schema.COLUMNS
                WHERE table_schema = 'cruzroja' AND table_name = 'delegacion' AND column_name = 'telefono_unidad');
SET @zz_sql := IF(@zz_ya > 0, 'DO 0', '
ALTER TABLE delegacion
    ADD COLUMN telefono_unidad VARCHAR(16) NULL AFTER telefono_cecom,
    ADD CONSTRAINT delegacion_telefono_unidad CHECK (telefono_unidad IS NULL OR telefono_unidad REGEXP ''^[+]?[0-9]{10,15}$'')');
PREPARE zz_s FROM @zz_sql;
EXECUTE zz_s;
DEALLOCATE PREPARE zz_s;

START TRANSACTION;

-- 1. La sede de prueba de Monterrey pasa a ser la sede real (solo la primera vez).
SET @zz_sede_ya_existe = (SELECT COUNT(*) FROM delegacion
                           WHERE nombre = 'Cruz Roja Monterrey (Sede Alfonso Reyes)');
UPDATE delegacion
   SET nombre = 'Cruz Roja Monterrey (Sede Alfonso Reyes)'
 WHERE id > 0
   AND nombre = 'Cruz Roja Monterrey (prueba)'
   AND @zz_sede_ya_existe = 0;

-- 2. Directorio oficial.
INSERT INTO delegacion (nombre, telefono_cecom, telefono_unidad, latitud, longitud, estado, direccion, referencia, horario, activa) VALUES
    ('Cruz Roja Monterrey (Sede Alfonso Reyes)', '+528114771477', '+528114771482', 25.698243, -100.316038, 'Nuevo León',
     'Av. Alfonso Reyes 2503 Nte., Col. Del Prado, Monterrey, N.L., C.P. 64410',
     'Sobre Av. Alfonso Reyes, junto a la calle Henry Dunant',
     'Lunes a domingo, 8:00 a 20:00', 1),
    ('Cruz Roja San Pedro (Unidad Corregidora)', '+528114771477', '+528114771921', 25.668600, -100.402950, 'Nuevo León',
     'Corregidora 521 Nte., Centro, San Pedro Garza García, N.L., C.P. 66200',
     'Sobre la calle Corregidora, en el centro de San Pedro',
     'Lunes a domingo, 24 horas', 1),
    ('Cruz Roja Escobedo',                       '+528114771477', '+528114932730', 25.798194, -100.311794, 'Nuevo León',
     'Av. Benito Juárez s/n, Col. Las Encinas, General Escobedo, N.L., C.P. 66050',
     'Sobre Av. Benito Juárez, cerca de Av. Donato Elizondo',
     'Lunes a domingo, 8:00 a 20:00', 1),
    ('Cruz Roja Monterrey (Unidad Lincoln)',     '+528114771477', '+528114932732', 25.760804, -100.408446, 'Nuevo León',
     'Av. Lincoln 4001, Col. Puerta de Hierro, Monterrey, N.L., C.P. 64346',
     'Cerca de Av. Abraham Lincoln y Prolongación Ruiz Cortines',
     'Lunes a viernes, 14:00 a 20:00; sábado, 8:00 a 20:00', 1),
    ('Cruz Roja Santa Catarina',                 '+528114771477', '+528114771927', 25.695938, -100.467103, 'Nuevo León',
     'Av. Luis Donaldo Colosio 150, Col. San Francisco, Santa Catarina, N.L., C.P. 66368',
     'Sobre Av. Luis Donaldo Colosio, en la colonia San Francisco',
     'Lunes a viernes, 14:00 a 20:00; sábado, 8:00 a 20:00', 1),
    ('Cruz Roja Linares',                        '+528212121515', '+528262681772', 24.858302,  -99.562954, 'Nuevo León',
     'Av. Jesús Ramal Garza 101, Col. Centro, Linares, N.L., C.P. 67700',
     'Sobre Av. Jesús Ramal Garza, en el centro de Linares',
     'Lunes a viernes, 12:00 a 20:00; sábado, 8:00 a 16:00', 1)
AS nueva
ON DUPLICATE KEY UPDATE
    telefono_cecom = nueva.telefono_cecom,
    telefono_unidad = nueva.telefono_unidad,
    latitud        = nueva.latitud,
    longitud       = nueva.longitud,
    estado         = nueva.estado,
    direccion      = nueva.direccion,
    referencia     = nueva.referencia,
    horario        = nueva.horario,
    activa         = 1;

-- 3. Dejan de ofrecerse (no se borran: conservan su historial de llamadas y cursos):
--    * las delegaciones de prueba de 02_datos_prueba.sql;
--    * las de 12_cursos_y_centros.sql (copiadas del centros.json viejo), con teléfonos inventados +52 81 1234 56xx
--      (en Aiven, ids 7 a 14; Santa Catarina y Escobedo ya se corrigieron arriba por nombre).
--    El WHERE id > 0 es por el modo seguro de Workbench.
UPDATE delegacion SET activa = 0
 WHERE id > 0 AND activa = 1
   AND (nombre LIKE '%(prueba)' OR telefono_cecom LIKE '+5281123456__');

-- 4. Cursos cuya sede ya no está activa: dejan de mostrarse en la app (no se borran).
UPDATE curso c JOIN delegacion d ON d.id = c.delegacion_id
   SET c.activo = 0
 WHERE c.id > 0 AND c.activo = 1 AND d.activa = 0;

COMMIT;

-- Revisa el resultado: las 6 unidades reales activas y las de prueba apagadas.
SELECT id, nombre, telefono_cecom, telefono_unidad, latitud, longitud, horario, activa
  FROM delegacion
 ORDER BY activa DESC, id;
