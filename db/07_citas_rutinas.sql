-- =====================================================================
-- App Cruz Roja - Rutinas de dispositivos y citas que usa la API
-- (backend/src/rutas/dispositivos.js y backend/src/rutas/citas.js)   Dueño: Luis
-- =====================================================================
--   especialista_libre      (función) primer especialista libre de un servicio a una hora
--   dispositivo_registrar   alta de un dispositivo; devuelve su id
--   citas_del_dispositivo   citas vigentes de un dispositivo (pospuestas primero)
--   cita_agendar            agenda en un horario libre y devuelve la cita
--   cita_cancelar           cancela una cita del dispositivo y libera el horario
--   cita_reprogramar        mueve una cita del dispositivo a otro horario libre
--
-- Son las versiones QUE CORREN EN AIVEN, exportadas tal cual con mysqldump el 26/nov/2026
-- (la versión anterior de este archivo estaba reconstruida a partir de la API y usaba
-- CREATE ... IF NOT EXISTS, así que nunca actualizaba Aiven).
--   * Cada rutina se borra y se vuelve a crear: correrlo en Aiven deja lo mismo que ya hay.
--   * Se quitó DEFINER=dev_Luis: quien corre el script queda como dueño, y siguen
--     funcionando aunque algún día se borre esa cuenta.
--   * Cada rutina conserva el sql_mode con el que se creó. El de Aiven trae ANSI_QUOTES:
--     ahí "texto" con comillas dobles es un nombre de columna; los textos van con comillas simples.
--   * Para cambiar una rutina, edítala AQUÍ y vuelve a correr el archivo (no solo en Aiven).
--
-- Necesita 01_esquema.sql. Córrelo con avnadmin (o una cuenta que pueda crear rutinas).
-- Errores (los convierte backend/src/errores.js):
--   SQLSTATE 22023  datos inválidos                         -> HTTP 400
--   SQLSTATE 45000  "... no existe" -> 404; lo demás        -> HTTP 409
-- =====================================================================
USE cruzroja;

DROP FUNCTION IF EXISTS especialista_libre;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = utf8mb4 */ ;
/*!50003 SET character_set_results = utf8mb4 */ ;
/*!50003 SET collation_connection  = utf8mb4_0900_ai_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'REAL_AS_FLOAT,PIPES_AS_CONCAT,ANSI_QUOTES,IGNORE_SPACE,ONLY_FULL_GROUP_BY,ANSI,STRICT_TRANS_TABLES,STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
CREATE FUNCTION "especialista_libre"(p_delegacion_id INT, p_servicio VARCHAR(20), p_inicio DATETIME(3)) RETURNS int
    READS SQL DATA
BEGIN
    DECLARE v_id INT DEFAULT NULL;
    SELECT e.id INTO v_id
      FROM especialista e
     WHERE e.delegacion_id = p_delegacion_id
       AND e.servicio      = p_servicio
       AND e.activo        = 1
       AND NOT EXISTS (SELECT 1 FROM cita c
                        WHERE c.especialista_id = e.id
                          AND c.inicio          = p_inicio
                          AND c.confirmada      = 1)
     ORDER BY e.id
     LIMIT 1;
    RETURN v_id;
END ;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;

DROP PROCEDURE IF EXISTS dispositivo_registrar;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = utf8mb4 */ ;
/*!50003 SET character_set_results = utf8mb4 */ ;
/*!50003 SET collation_connection  = utf8mb4_0900_ai_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'REAL_AS_FLOAT,PIPES_AS_CONCAT,ANSI_QUOTES,IGNORE_SPACE,ONLY_FULL_GROUP_BY,ANSI,STRICT_TRANS_TABLES,STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
CREATE PROCEDURE "dispositivo_registrar"(IN p_telefono VARCHAR(16))
BEGIN
    DECLARE v_id CHAR(36);
    DECLARE v_telefono VARCHAR(16) DEFAULT NULLIF(TRIM(p_telefono), '');

    IF v_telefono IS NOT NULL AND NOT REGEXP_LIKE(v_telefono, '^[+]?[0-9]{10,15}$') THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'teléfono no válido';
    END IF;

    SET v_id = lower(concat_ws('-',
        hex(random_bytes(4)),
        hex(random_bytes(2)),
        concat('4', substr(hex(random_bytes(2)), 2)),
        concat(substr('89ab', 1 + (ord(random_bytes(1)) & 3), 1), substr(hex(random_bytes(2)), 2)),
        hex(random_bytes(6))));

    INSERT INTO dispositivo (id, telefono) VALUES (v_id, v_telefono);

    SELECT v_id AS id;
END ;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;

DROP PROCEDURE IF EXISTS citas_del_dispositivo;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = utf8mb4 */ ;
/*!50003 SET character_set_results = utf8mb4 */ ;
/*!50003 SET collation_connection  = utf8mb4_0900_ai_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'REAL_AS_FLOAT,PIPES_AS_CONCAT,ANSI_QUOTES,IGNORE_SPACE,ONLY_FULL_GROUP_BY,ANSI,STRICT_TRANS_TABLES,STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
CREATE PROCEDURE "citas_del_dispositivo"(IN p_dispositivo_id CHAR(36))
BEGIN
    SELECT c.id, c.folio, c.servicio, c.inicio, c.estado,
           d.id AS delegacion_id, d.nombre AS delegacion
      FROM cita c
      JOIN especialista e ON e.id = c.especialista_id
      JOIN delegacion d   ON d.id = e.delegacion_id
     WHERE c.dispositivo_id = p_dispositivo_id
       AND (c.estado = 'pospuesta'
            OR (c.estado = 'confirmada' AND c.inicio > UTC_TIMESTAMP(3)))
     ORDER BY c.estado = 'pospuesta' DESC, c.inicio;
END ;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;

DROP PROCEDURE IF EXISTS cita_agendar;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = utf8mb4 */ ;
/*!50003 SET character_set_results = utf8mb4 */ ;
/*!50003 SET collation_connection  = utf8mb4_0900_ai_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'REAL_AS_FLOAT,PIPES_AS_CONCAT,ANSI_QUOTES,IGNORE_SPACE,ONLY_FULL_GROUP_BY,ANSI,STRICT_TRANS_TABLES,STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
CREATE PROCEDURE "cita_agendar"(
    IN p_dispositivo_id CHAR(36),
    IN p_delegacion_id  INT,
    IN p_servicio       VARCHAR(20),
    IN p_inicio         DATETIME(3),
    IN p_zona           VARCHAR(40),
    IN p_nombre         VARCHAR(120),
    IN p_telefono       VARCHAR(16)
)
BEGIN
    DECLARE v_especialista INT DEFAULT NULL;
    DECLARE v_nombre       VARCHAR(120) DEFAULT TRIM(p_nombre);
    DECLARE EXIT HANDLER FOR 1062
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el horario ya no está disponible';

    IF p_servicio IS NULL OR p_servicio NOT IN ('nutricion', 'psicologia') THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'servicio no válido';
    END IF;
    IF v_nombre IS NULL OR v_nombre = '' THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'falta el nombre';
    END IF;
    IF p_telefono IS NULL OR NOT REGEXP_LIKE(p_telefono, '^[+]?[0-9]{10,15}$') THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'teléfono no válido';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM dispositivo WHERE id = p_dispositivo_id) THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'dispositivo no registrado';
    END IF;

    CALL horarios_calcular(p_delegacion_id, p_servicio, DATE(CONVERT_TZ(p_inicio, '+00:00', p_zona)), p_zona);
    IF NOT EXISTS (SELECT 1 FROM cr_horarios WHERE inicio = p_inicio) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el horario ya no está disponible';
    END IF;

    SET v_especialista = especialista_libre(p_delegacion_id, p_servicio, p_inicio);

    INSERT INTO cita (especialista_id, servicio, inicio, nombre, telefono, dispositivo_id)
    VALUES (v_especialista, p_servicio, p_inicio, v_nombre, p_telefono, p_dispositivo_id);

    SELECT c.id, c.folio, c.servicio, c.inicio, c.estado
      FROM cita c
     WHERE c.especialista_id = v_especialista
       AND c.inicio          = p_inicio
       AND c.confirmada      = 1;
END ;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;

DROP PROCEDURE IF EXISTS cita_cancelar;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = utf8mb4 */ ;
/*!50003 SET character_set_results = utf8mb4 */ ;
/*!50003 SET collation_connection  = utf8mb4_0900_ai_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'REAL_AS_FLOAT,PIPES_AS_CONCAT,ANSI_QUOTES,IGNORE_SPACE,ONLY_FULL_GROUP_BY,ANSI,STRICT_TRANS_TABLES,STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
CREATE PROCEDURE "cita_cancelar"(IN p_cita_id CHAR(36), IN p_dispositivo_id CHAR(36))
BEGIN
    UPDATE cita
       SET estado = 'cancelada'
     WHERE id             = p_cita_id
       AND dispositivo_id = p_dispositivo_id
       AND (estado = 'pospuesta'
            OR (estado = 'confirmada' AND inicio > UTC_TIMESTAMP(3)));

    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la cita no existe o ya no se puede cancelar';
    END IF;
END ;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;

DROP PROCEDURE IF EXISTS cita_reprogramar;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = utf8mb4 */ ;
/*!50003 SET character_set_results = utf8mb4 */ ;
/*!50003 SET collation_connection  = utf8mb4_0900_ai_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'REAL_AS_FLOAT,PIPES_AS_CONCAT,ANSI_QUOTES,IGNORE_SPACE,ONLY_FULL_GROUP_BY,ANSI,STRICT_TRANS_TABLES,STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
CREATE PROCEDURE "cita_reprogramar"(
    IN p_cita_id        CHAR(36),
    IN p_dispositivo_id CHAR(36),
    IN p_inicio         DATETIME(3),
    IN p_zona           VARCHAR(40)
)
BEGIN
    DECLARE v_servicio     VARCHAR(20) DEFAULT NULL;
    DECLARE v_delegacion   INT DEFAULT NULL;
    DECLARE v_especialista INT DEFAULT NULL;
    DECLARE EXIT HANDLER FOR 1062
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el horario ya no está disponible';

    SELECT c.servicio, e.delegacion_id INTO v_servicio, v_delegacion
      FROM cita c
      JOIN especialista e ON e.id = c.especialista_id
     WHERE c.id             = p_cita_id
       AND c.dispositivo_id = p_dispositivo_id
       AND c.estado         = 'pospuesta';

    IF v_servicio IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la cita no existe o no está pospuesta';
    END IF;

    CALL horarios_calcular(v_delegacion, v_servicio, DATE(CONVERT_TZ(p_inicio, '+00:00', p_zona)), p_zona);
    IF NOT EXISTS (SELECT 1 FROM cr_horarios WHERE inicio = p_inicio) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el horario ya no está disponible';
    END IF;

    SET v_especialista = especialista_libre(v_delegacion, v_servicio, p_inicio);

    UPDATE cita
       SET especialista_id = v_especialista,
           inicio          = p_inicio,
           estado          = 'confirmada'
     WHERE id = p_cita_id;

    SELECT c.id, c.folio, c.servicio, c.inicio, c.estado
      FROM cita c
     WHERE c.id = p_cita_id;
END ;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;
