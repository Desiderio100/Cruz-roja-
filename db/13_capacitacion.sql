-- =====================================================================
-- 13_capacitacion.sql  (MySQL 8.0 o superior)
-- Capacitación (RF26, RF27): cursos, cupo, folios e inscripciones.
--
-- QUÉ HACE
--   1. Actualiza las tablas delegacion, curso e inscripcion_curso, columna por columna y sin
--      borrar datos. Lo que dejó 12_cursos_y_centros.sql se convierte: curso.duracion (texto,
--      "4 horas") pasa a curso.duracion_min (minutos) y curso.costo_mxn deja de aceptar vacío
--      (vacío = 0 = gratuito). La columna duracion se conserva, marcada como obsoleta, porque la
--      lee la versión anterior de backend/src/rutas/cursos.js.
--   2. Crea (o vuelve a crear) los disparadores, vistas y procedimientos de capacitación.
--
-- CÓMO CORRERLO (MySQL Workbench), conectado como avnadmin (los usuarios dev_ no pueden
-- crear procedimientos ni disparadores):
--   File > Open SQL Script... > este archivo > rayo amarillo solo (Execute all).
--   Se puede correr las veces que quieras: siempre deja el mismo resultado.
--   Va después del 12 (ver el orden completo en LEEME.md). Ya aplicado en Aiven el 26/nov/2026.
--
-- PARA EL PERSONAL QUE ADMINISTRA LOS CURSOS (desde Workbench)
--   Ver los cursos:        SELECT * FROM curso_resumen;
--   Ver los inscritos:     SELECT * FROM curso_inscritos WHERE curso_id = 3;
--   Crear un curso:        ver 15_agregar_cursos.sql
--   Las horas de las vistas y de curso_crear son de Monterrey (UTC-6, sin horario de verano);
--   en las tablas se guardan en UTC.
-- =====================================================================
USE cruzroja;
SET NAMES utf8mb4;

-- ---------------------------------------------------------------------
-- 1. Actualizar tablas de una base anterior (no hace nada en una base nueva)
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS zz_ejecutar;
DROP PROCEDURE IF EXISTS zz_si_falta_columna;
DROP PROCEDURE IF EXISTS zz_si_falta_check;
DROP PROCEDURE IF EXISTS zz_migrar_capacitacion;

DELIMITER //

CREATE PROCEDURE zz_ejecutar(IN p_sql TEXT)
BEGIN
    SET @zz_sql = p_sql;
    PREPARE zz_s FROM @zz_sql;
    EXECUTE zz_s;
    DEALLOCATE PREPARE zz_s;
END//

CREATE PROCEDURE zz_si_falta_columna(IN p_tabla VARCHAR(64), IN p_columna VARCHAR(64), IN p_sql TEXT)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.COLUMNS WHERE table_schema = 'cruzroja'
                    AND table_name = p_tabla AND column_name = p_columna) THEN
        CALL zz_ejecutar(p_sql);
    END IF;
END//

CREATE PROCEDURE zz_si_falta_check(IN p_nombre VARCHAR(64), IN p_sql TEXT)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.CHECK_CONSTRAINTS WHERE constraint_schema = 'cruzroja'
                    AND constraint_name = p_nombre) THEN
        CALL zz_ejecutar(p_sql);
    END IF;
END//

CREATE PROCEDURE zz_migrar_capacitacion()
BEGIN
    DECLARE v_fin   TINYINT DEFAULT 0;
    DECLARE v_id    CHAR(36);
    DECLARE c_sin_folio CURSOR FOR
        SELECT id FROM inscripcion_curso WHERE folio = '' ORDER BY creado_en, id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_fin = 1;

    -- delegacion: dirección, referencia y horario. Cada columna se revisa por separado:
    -- en Aiven ya existían direccion y referencia (más cortas).
    CALL zz_si_falta_columna('delegacion', 'direccion',
        'ALTER TABLE delegacion ADD COLUMN direccion VARCHAR(300) NULL AFTER estado');
    IF (SELECT character_maximum_length FROM information_schema.COLUMNS WHERE table_schema = 'cruzroja'
         AND table_name = 'delegacion' AND column_name = 'direccion') < 300 THEN
        ALTER TABLE delegacion MODIFY COLUMN direccion VARCHAR(300) NULL;
    END IF;
    CALL zz_si_falta_columna('delegacion', 'referencia',
        'ALTER TABLE delegacion ADD COLUMN referencia VARCHAR(200) NULL AFTER direccion');
    CALL zz_si_falta_columna('delegacion', 'horario',
        'ALTER TABLE delegacion ADD COLUMN horario VARCHAR(120) NULL AFTER referencia');

    -- curso: duración en minutos. Si había una columna de texto "duracion" ("4 horas",
    -- "1 hora 30 min"), se convierte. Esa columna se queda (marcada como obsoleta) por si
    -- algún programa fuera del repositorio todavía la lee.
    IF NOT EXISTS (SELECT 1 FROM information_schema.COLUMNS WHERE table_schema = 'cruzroja'
                    AND table_name = 'curso' AND column_name = 'duracion_min') THEN
        ALTER TABLE curso ADD COLUMN duracion_min SMALLINT UNSIGNED NOT NULL DEFAULT 60 AFTER inicio;
        IF EXISTS (SELECT 1 FROM information_schema.COLUMNS WHERE table_schema = 'cruzroja'
                    AND table_name = 'curso' AND column_name = 'duracion') THEN
            CALL zz_ejecutar('UPDATE curso
                SET duracion_min = IF(
                      COALESCE(CAST(REGEXP_SUBSTR(REGEXP_SUBSTR(duracion, ''[0-9]+ *h''), ''[0-9]+'') AS UNSIGNED), 0) * 60
                    + COALESCE(CAST(REGEXP_SUBSTR(REGEXP_SUBSTR(duracion, ''[0-9]+ *m''), ''[0-9]+'') AS UNSIGNED), 0)
                    BETWEEN 15 AND 1440,
                      COALESCE(CAST(REGEXP_SUBSTR(REGEXP_SUBSTR(duracion, ''[0-9]+ *h''), ''[0-9]+'') AS UNSIGNED), 0) * 60
                    + COALESCE(CAST(REGEXP_SUBSTR(REGEXP_SUBSTR(duracion, ''[0-9]+ *m''), ''[0-9]+'') AS UNSIGNED), 0),
                    60)
                WHERE id > 0 AND duracion IS NOT NULL');
            CALL zz_ejecutar('ALTER TABLE curso MODIFY COLUMN duracion VARCHAR(40) NULL
                COMMENT ''OBSOLETA: usa duracion_min. Se conserva solo por compatibilidad.''');
        END IF;
    END IF;

    -- curso: costo. Si ya existía y aceptaba null (null = gratuito), los null pasan a 0.
    CALL zz_si_falta_columna('curso', 'costo_mxn',
        'ALTER TABLE curso ADD COLUMN costo_mxn DECIMAL(10,2) NOT NULL DEFAULT 0 AFTER cupo');
    IF (SELECT is_nullable FROM information_schema.COLUMNS WHERE table_schema = 'cruzroja'
         AND table_name = 'curso' AND column_name = 'costo_mxn') = 'YES' THEN
        UPDATE curso SET costo_mxn = 0 WHERE id > 0 AND costo_mxn IS NULL;
        IF EXISTS (SELECT 1 FROM information_schema.CHECK_CONSTRAINTS WHERE constraint_schema = 'cruzroja'
                    AND constraint_name = 'curso_costo') THEN
            ALTER TABLE curso DROP CHECK curso_costo;
        END IF;
        ALTER TABLE curso MODIFY COLUMN costo_mxn DECIMAL(10,2) NOT NULL DEFAULT 0;
    END IF;

    CALL zz_si_falta_columna('curso', 'lugar',
        'ALTER TABLE curso ADD COLUMN lugar VARCHAR(300) NULL AFTER costo_mxn');
    CALL zz_si_falta_columna('curso', 'creado_en',
        'ALTER TABLE curso ADD COLUMN creado_en DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)) AFTER activo');
    IF NOT EXISTS (SELECT 1 FROM information_schema.STATISTICS WHERE table_schema = 'cruzroja'
                    AND table_name = 'curso' AND index_name = 'curso_activo_inicio_idx') THEN
        ALTER TABLE curso ADD KEY curso_activo_inicio_idx (activo, inicio);
    END IF;
    CALL zz_si_falta_check('curso_duracion', 'ALTER TABLE curso ADD CONSTRAINT curso_duracion CHECK (duracion_min BETWEEN 15 AND 1440)');
    CALL zz_si_falta_check('curso_costo',    'ALTER TABLE curso ADD CONSTRAINT curso_costo CHECK (costo_mxn >= 0)');
    CALL zz_si_falta_check('curso_titulo',   'ALTER TABLE curso ADD CONSTRAINT curso_titulo CHECK (CHAR_LENGTH(TRIM(titulo)) >= 3)');

    -- Tabla de folios de inscripción
    CREATE TABLE IF NOT EXISTS inscripcion_folio_seq (
        id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
        PRIMARY KEY (id)
    ) ENGINE=InnoDB;

    -- inscripcion_curso: folio, estado y cancelación (también columna por columna)
    CALL zz_si_falta_columna('inscripcion_curso', 'folio',
        'ALTER TABLE inscripcion_curso ADD COLUMN folio VARCHAR(16) NOT NULL DEFAULT '''' AFTER id');
    CALL zz_si_falta_columna('inscripcion_curso', 'estado',
        'ALTER TABLE inscripcion_curso ADD COLUMN estado ENUM(''confirmada'', ''cancelada'') NOT NULL DEFAULT ''confirmada'' AFTER dispositivo_id');
    CALL zz_si_falta_columna('inscripcion_curso', 'cancelada_en',
        'ALTER TABLE inscripcion_curso ADD COLUMN cancelada_en DATETIME(3) NULL AFTER creado_en');
    CALL zz_si_falta_columna('inscripcion_curso', 'vigente',
        'ALTER TABLE inscripcion_curso ADD COLUMN vigente TINYINT GENERATED ALWAYS AS (IF(estado = ''confirmada'', 1, NULL)) STORED');

    -- Folio para las inscripciones que ya existían, en el orden en que se hicieron.
    OPEN c_sin_folio;
    bucle: LOOP
        FETCH c_sin_folio INTO v_id;
        IF v_fin = 1 THEN LEAVE bucle; END IF;
        INSERT INTO inscripcion_folio_seq () VALUES ();
        UPDATE inscripcion_curso
           SET folio = CONCAT('CAP-', IF(LAST_INSERT_ID() < 1000000, LPAD(LAST_INSERT_ID(), 6, '0'), LAST_INSERT_ID()))
         WHERE id = v_id;
    END LOOP;
    CLOSE c_sin_folio;

    IF NOT EXISTS (SELECT 1 FROM information_schema.STATISTICS WHERE table_schema = 'cruzroja'
                    AND table_name = 'inscripcion_curso' AND index_name = 'inscripcion_folio_uq') THEN
        ALTER TABLE inscripcion_curso ADD UNIQUE KEY inscripcion_folio_uq (folio);
    END IF;

    -- Una cancelación libera el teléfono: la llave única pasa a contar solo las confirmadas.
    IF NOT EXISTS (SELECT 1 FROM information_schema.STATISTICS WHERE table_schema = 'cruzroja'
                    AND table_name = 'inscripcion_curso' AND index_name = 'inscripcion_curso_vigente_uq') THEN
        ALTER TABLE inscripcion_curso ADD UNIQUE KEY inscripcion_curso_vigente_uq (curso_id, telefono, vigente);
    END IF;
    IF EXISTS (SELECT 1 FROM information_schema.STATISTICS WHERE table_schema = 'cruzroja'
                AND table_name = 'inscripcion_curso' AND index_name = 'inscripcion_curso_telefono_uq') THEN
        ALTER TABLE inscripcion_curso DROP KEY inscripcion_curso_telefono_uq;
    END IF;

    -- Borrar un curso ya no borra en silencio a sus inscritos (antes era ON DELETE CASCADE).
    IF EXISTS (SELECT 1 FROM information_schema.REFERENTIAL_CONSTRAINTS WHERE constraint_schema = 'cruzroja'
                AND constraint_name = 'inscripcion_curso_fk' AND delete_rule = 'CASCADE') THEN
        ALTER TABLE inscripcion_curso DROP FOREIGN KEY inscripcion_curso_fk;
        ALTER TABLE inscripcion_curso
            ADD CONSTRAINT inscripcion_curso_fk FOREIGN KEY (curso_id) REFERENCES curso (id);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.CHECK_CONSTRAINTS WHERE constraint_schema = 'cruzroja'
                    AND constraint_name = 'inscripcion_cancelada_con_fecha') THEN
        ALTER TABLE inscripcion_curso
            ADD CONSTRAINT inscripcion_cancelada_con_fecha CHECK ((estado = 'cancelada') = (cancelada_en IS NOT NULL));
    END IF;

    -- Comentario de la tabla (igual que el de cita)
    CALL zz_ejecutar('ALTER TABLE inscripcion_curso COMMENT = ''El folio es consecutivo y adivinable: la API nunca devuelve una inscripción solo por su folio.''');
END//

DELIMITER ;

CALL zz_migrar_capacitacion();
DROP PROCEDURE zz_migrar_capacitacion;
DROP PROCEDURE zz_si_falta_columna;
DROP PROCEDURE zz_si_falta_check;
DROP PROCEDURE zz_ejecutar;

-- ---------------------------------------------------------------------
-- 2. Disparadores
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS curso_actualizado;            -- el de la versión anterior del 01
DROP TRIGGER IF EXISTS curso_antes_de_actualizar;
DROP TRIGGER IF EXISTS inscripcion_antes_de_insertar;
DROP TRIGGER IF EXISTS inscripcion_antes_de_actualizar;

DELIMITER //

-- RNF14: cualquier cambio (también una baja con activo = 0) actualiza la fecha.
-- Además no deja bajar el cupo por debajo de las inscripciones confirmadas.
CREATE TRIGGER curso_antes_de_actualizar BEFORE UPDATE ON curso
FOR EACH ROW
BEGIN
    DECLARE v_inscritos INT;
    DECLARE v_mensaje   VARCHAR(128);

    SET NEW.actualizado_en = UTC_TIMESTAMP(3);
    IF NEW.cupo < OLD.cupo THEN
        SELECT COUNT(*) INTO v_inscritos
          FROM inscripcion_curso
         WHERE curso_id = NEW.id AND estado = 'confirmada';
        IF NEW.cupo < v_inscritos THEN
            SET v_mensaje = CONCAT('el cupo no puede ser menor que las ', v_inscritos, ' inscripciones confirmadas');
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_mensaje;
        END IF;
    END IF;
END//

-- Cuida el cupo y asigna el folio. Bloquea la fila del curso (FOR UPDATE) hasta que termina
-- la inscripción: si dos personas piden el último lugar al mismo tiempo, la segunda espera
-- y luego ve el curso lleno. Aplica igual a la app y a quien inserte a mano en Workbench.
CREATE TRIGGER inscripcion_antes_de_insertar BEFORE INSERT ON inscripcion_curso
FOR EACH ROW
BEGIN
    DECLARE v_cupo      INT;
    DECLARE v_activo    TINYINT;
    DECLARE v_inscritos INT;

    SELECT cupo, activo INTO v_cupo, v_activo FROM curso WHERE id = NEW.curso_id FOR UPDATE;
    IF v_cupo IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el curso no existe';
    END IF;

    IF NEW.estado = 'confirmada' THEN
        IF v_activo = 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el curso ya no está disponible';
        END IF;
        SELECT COUNT(*) INTO v_inscritos
          FROM inscripcion_curso
         WHERE curso_id = NEW.curso_id AND estado = 'confirmada';
        IF v_inscritos >= v_cupo THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el curso ya no tiene lugares';
        END IF;
        SET NEW.cancelada_en = NULL;
    ELSEIF NEW.cancelada_en IS NULL THEN
        SET NEW.cancelada_en = UTC_TIMESTAMP(3);
    END IF;

    IF NEW.folio IS NULL OR NEW.folio = '' THEN
        INSERT INTO inscripcion_folio_seq () VALUES ();
        SET NEW.folio = CONCAT('CAP-', IF(LAST_INSERT_ID() < 1000000, LPAD(LAST_INSERT_ID(), 6, '0'), LAST_INSERT_ID()));
    END IF;
END//

-- Una inscripción solo pasa de confirmada a cancelada. Volver a confirmarla podría pasarse
-- del cupo: para eso se hace una inscripción nueva. El folio y el curso no cambian.
CREATE TRIGGER inscripcion_antes_de_actualizar BEFORE UPDATE ON inscripcion_curso
FOR EACH ROW
BEGIN
    IF OLD.estado = 'cancelada' AND NEW.estado = 'confirmada' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'una inscripción cancelada no se reactiva: haz una nueva';
    END IF;
    IF NEW.curso_id <> OLD.curso_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'una inscripción no cambia de curso: cancélala y haz una nueva';
    END IF;
    IF OLD.folio <> '' THEN
        SET NEW.folio = OLD.folio;
    END IF;
    IF OLD.estado = 'confirmada' AND NEW.estado = 'cancelada' THEN
        SET NEW.cancelada_en = UTC_TIMESTAMP(3);
    END IF;
END//

DELIMITER ;

-- ---------------------------------------------------------------------
-- 3. Vistas para el personal (Workbench). La app no tiene permiso sobre ellas: usa los
--    procedimientos de abajo. Las horas *_monterrey están en UTC-6.
-- ---------------------------------------------------------------------

-- Todos los cursos con sus lugares. estado: abierto, lleno, ya_empezo u oculto (activo = 0).
CREATE OR REPLACE VIEW curso_resumen AS
SELECT c.id,
       c.titulo,
       c.descripcion,
       c.delegacion_id,
       d.nombre                                     AS sede,
       COALESCE(c.lugar, d.direccion)               AS direccion,
       CONVERT_TZ(c.inicio, '+00:00', '-06:00')     AS inicio_monterrey,
       c.inicio                                     AS inicio_utc,
       c.duracion_min,
       c.cupo,
       COALESCE(i.inscritos, 0)                     AS inscritos,
       GREATEST(c.cupo - COALESCE(i.inscritos, 0), 0) AS lugares_disponibles,
       c.costo_mxn,
       c.activo,
       CASE
           WHEN c.activo = 0                       THEN 'oculto'
           WHEN c.inicio <= UTC_TIMESTAMP(3)       THEN 'ya_empezo'
           WHEN COALESCE(i.inscritos, 0) >= c.cupo THEN 'lleno'
           ELSE 'abierto'
       END                                          AS estado,
       c.actualizado_en
  FROM curso c
  JOIN delegacion d ON d.id = c.delegacion_id
  LEFT JOIN (SELECT curso_id, COUNT(*) AS inscritos
               FROM inscripcion_curso
              WHERE estado = 'confirmada'
              GROUP BY curso_id) i ON i.curso_id = c.id;

-- Lista de inscritos de cada curso (datos personales: solo para el personal).
CREATE OR REPLACE VIEW curso_inscritos AS
SELECT i.curso_id,
       c.titulo,
       CONVERT_TZ(c.inicio, '+00:00', '-06:00')     AS inicio_monterrey,
       i.folio,
       i.nombre,
       i.telefono,
       i.estado,
       CONVERT_TZ(i.creado_en, '+00:00', '-06:00')  AS inscrito_monterrey,
       CONVERT_TZ(i.cancelada_en, '+00:00', '-06:00') AS cancelada_monterrey,
       i.id                                         AS inscripcion_id
  FROM inscripcion_curso i
  JOIN curso c ON c.id = i.curso_id;

-- ---------------------------------------------------------------------
-- 4. Procedimientos
--    Ninguno abre ni cierra transacciones: el backend llama cada uno por separado y las
--    pruebas (04) los corren dentro de la suya.
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS curso_crear;
DROP PROCEDURE IF EXISTS cursos_proximos;
DROP PROCEDURE IF EXISTS curso_inscribir;
DROP PROCEDURE IF EXISTS inscripciones_del_dispositivo;
DROP PROCEDURE IF EXISTS inscripcion_cancelar;

DELIMITER //

-- Para el personal: da de alta un curso con la fecha y hora de Monterrey y lo devuelve.
--     CALL curso_crear(2, 'RCP para adultos', 'Descripción...', '2026-12-12 10:00', 180, 20, 300, NULL);
-- p_lugar en NULL = se usa la dirección de la delegación. p_costo_mxn en 0 = gratuito.
CREATE PROCEDURE curso_crear(
    IN p_delegacion_id    INT,
    IN p_titulo           VARCHAR(200),
    IN p_descripcion      TEXT,
    IN p_inicio_monterrey DATETIME,
    IN p_duracion_min     INT,
    IN p_cupo             INT,
    IN p_costo_mxn        DECIMAL(10,2),
    IN p_lugar            VARCHAR(300)
)
BEGIN
    DECLARE v_inicio DATETIME(3);

    IF NOT EXISTS (SELECT 1 FROM delegacion WHERE id = p_delegacion_id AND activa = 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la delegación no existe o está inactiva (revisa SELECT id, nombre FROM delegacion)';
    END IF;
    IF CHAR_LENGTH(TRIM(COALESCE(p_titulo, ''))) < 3 THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'el título debe tener al menos 3 letras';
    END IF;
    IF p_inicio_monterrey IS NULL THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'falta la fecha y hora de inicio';
    END IF;
    SET v_inicio = CONVERT_TZ(p_inicio_monterrey, '-06:00', '+00:00');
    IF v_inicio <= UTC_TIMESTAMP(3) THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'la fecha de inicio ya pasó (escríbela en hora de Monterrey)';
    END IF;
    IF p_cupo IS NULL OR p_cupo < 1 THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'el cupo debe ser de al menos 1 lugar';
    END IF;

    INSERT INTO curso (delegacion_id, titulo, descripcion, inicio, duracion_min, cupo, costo_mxn, lugar)
    VALUES (p_delegacion_id, TRIM(p_titulo), NULLIF(TRIM(p_descripcion), ''), v_inicio,
            COALESCE(p_duracion_min, 60), p_cupo, COALESCE(p_costo_mxn, 0), NULLIF(TRIM(p_lugar), ''));

    SELECT * FROM curso_resumen WHERE id = LAST_INSERT_ID();
END//

-- Para la app: cursos activos que todavía no empiezan, del más próximo al más lejano.
-- Las fechas van en UTC; la app las muestra en la hora del teléfono.
CREATE PROCEDURE cursos_proximos()
BEGIN
    SELECT r.id, r.titulo, r.descripcion, r.delegacion_id, r.sede, r.direccion,
           r.inicio_utc AS inicio, r.duracion_min, r.cupo, r.inscritos, r.lugares_disponibles,
           r.costo_mxn, r.actualizado_en
      FROM curso_resumen r
     WHERE r.activo = 1 AND r.inicio_utc > UTC_TIMESTAMP(3)
     ORDER BY r.inicio_utc, r.id;
END//

-- Inscribe a una persona y devuelve la inscripción con su folio.
-- p_telefono ya viene normalizado por el backend (+528112345678).
CREATE PROCEDURE curso_inscribir(
    IN p_curso_id    INT,
    IN p_dispositivo CHAR(36),
    IN p_nombre      VARCHAR(120),
    IN p_telefono    VARCHAR(16)
)
BEGIN
    DECLARE v_inicio DATETIME(3);
    DECLARE v_activo TINYINT;
    DECLARE v_id     CHAR(36) DEFAULT (LOWER(CONCAT_WS('-', HEX(RANDOM_BYTES(4)), HEX(RANDOM_BYTES(2)), CONCAT('4', SUBSTR(HEX(RANDOM_BYTES(2)), 2)), CONCAT(SUBSTR('89ab', 1 + (ORD(RANDOM_BYTES(1)) & 3), 1), SUBSTR(HEX(RANDOM_BYTES(2)), 2)), HEX(RANDOM_BYTES(6)))));
    -- Dos peticiones casi simultáneas con el mismo teléfono: la llave única detiene la segunda.
    DECLARE EXIT HANDLER FOR 1062
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ya hay una inscripción con ese teléfono en este curso';

    IF CHAR_LENGTH(TRIM(COALESCE(p_nombre, ''))) < 3 THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'escribe tu nombre completo';
    END IF;
    IF p_telefono IS NULL OR p_telefono NOT REGEXP '^[+]?[0-9]{10,15}$' THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'teléfono no válido';
    END IF;
    IF p_dispositivo IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dispositivo WHERE id = p_dispositivo) THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'dispositivo no registrado';
    END IF;

    SELECT inicio, activo INTO v_inicio, v_activo FROM curso WHERE id = p_curso_id;
    IF v_inicio IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el curso no existe';
    END IF;
    IF v_activo = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el curso ya no está disponible';
    END IF;
    IF v_inicio <= UTC_TIMESTAMP(3) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el curso ya empezó: revisa otras fechas';
    END IF;
    IF EXISTS (SELECT 1 FROM inscripcion_curso
                WHERE curso_id = p_curso_id AND telefono = p_telefono AND estado = 'confirmada') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ya hay una inscripción con ese teléfono en este curso';
    END IF;

    -- El disparador revisa el cupo con el curso bloqueado y asigna el folio.
    INSERT INTO inscripcion_curso (id, curso_id, nombre, telefono, dispositivo_id)
    VALUES (v_id, p_curso_id, TRIM(p_nombre), p_telefono, p_dispositivo);

    SELECT i.id, i.folio, i.estado, i.curso_id, r.titulo, r.inicio_utc AS inicio, r.duracion_min,
           r.sede, r.direccion, r.activo AS curso_activo, i.creado_en
      FROM inscripcion_curso i
      JOIN curso_resumen r ON r.id = i.curso_id
     WHERE i.id = v_id;
END//

-- Inscripciones hechas desde un dispositivo (confirmadas y canceladas), por fecha del curso.
CREATE PROCEDURE inscripciones_del_dispositivo(IN p_dispositivo CHAR(36))
BEGIN
    SELECT i.id, i.folio, i.estado, i.curso_id, r.titulo, r.inicio_utc AS inicio, r.duracion_min,
           r.sede, r.direccion, r.activo AS curso_activo, i.creado_en
      FROM inscripcion_curso i
      JOIN curso_resumen r ON r.id = i.curso_id
     WHERE i.dispositivo_id = p_dispositivo
     ORDER BY r.inicio_utc, i.creado_en;
END//

-- Cancela una inscripción del dispositivo y libera su lugar. Cancelar dos veces no falla.
CREATE PROCEDURE inscripcion_cancelar(IN p_id CHAR(36), IN p_dispositivo CHAR(36))
BEGIN
    DECLARE v_estado VARCHAR(12);
    DECLARE v_inicio DATETIME(3);

    SELECT i.estado, c.inicio INTO v_estado, v_inicio
      FROM inscripcion_curso i
      JOIN curso c ON c.id = i.curso_id
     WHERE i.id = p_id AND i.dispositivo_id = p_dispositivo
       FOR UPDATE;
    IF v_estado IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la inscripción no existe';
    END IF;
    IF v_estado = 'confirmada' THEN
        IF v_inicio <= UTC_TIMESTAMP(3) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el curso ya empezó: ya no se puede cancelar';
        END IF;
        UPDATE inscripcion_curso SET estado = 'cancelada' WHERE id = p_id;
    END IF;
END//

DELIMITER ;

-- Revisa el resultado: deben aparecer los cursos con sus lugares.
SELECT id, titulo, sede, inicio_monterrey, cupo, inscritos, lugares_disponibles, estado
  FROM curso_resumen
 ORDER BY inicio_utc;
