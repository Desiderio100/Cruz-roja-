USE cruzroja;
SET NAMES utf8mb4;

SET @zz_ya := (SELECT COUNT(*) FROM information_schema.COLUMNS
                WHERE table_schema = 'cruzroja' AND table_name = 'personal' AND column_name = 'especialista_id');

SET @zz_sql := IF(@zz_ya > 0, 'DO 0', '
ALTER TABLE personal
    MODIFY COLUMN rol ENUM(''operador'', ''administrativo'', ''especialista'') NOT NULL,
    ADD COLUMN    especialista_id INT NULL AFTER delegacion_id,
    ADD KEY       personal_especialista_idx (especialista_id),
    ADD CONSTRAINT personal_especialista_fk FOREIGN KEY (especialista_id) REFERENCES especialista (id),
    ADD CONSTRAINT personal_especialista_segun_rol
        CHECK ((rol = ''especialista'' AND especialista_id IS NOT NULL)
            OR (rol <> ''especialista'' AND especialista_id IS NULL))');

PREPARE zz_s FROM @zz_sql;
EXECUTE zz_s;
DEALLOCATE PREPARE zz_s;

DELIMITER //

DROP PROCEDURE IF EXISTS citas_del_dia//
CREATE PROCEDURE citas_del_dia(IN p_personal CHAR(36), IN p_fecha DATE, IN p_zona VARCHAR(40))
BEGIN
    DECLARE v_deleg INT         DEFAULT NULL;
    DECLARE v_rol   VARCHAR(20) DEFAULT NULL;
    DECLARE v_esp   INT         DEFAULT NULL;
    DECLARE v_desde DATETIME;

    SELECT delegacion_id, rol, especialista_id INTO v_deleg, v_rol, v_esp
      FROM personal
     WHERE id = p_personal AND activo = 1 AND rol IN ('administrativo', 'especialista');
    IF v_deleg IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'solo el personal de citas activo puede ver citas';
    END IF;

    SET v_desde = CONVERT_TZ(TIMESTAMP(p_fecha, '00:00:00'), p_zona, '+00:00');
    IF v_desde IS NULL THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'zona horaria desconocida: usa un desfase como -06:00';
    END IF;

    SELECT c.folio, c.inicio, c.servicio, c.estado, c.nombre, c.telefono,
           e.id AS especialista_id, e.nombre AS especialista
      FROM cita c
      JOIN especialista e ON e.id = c.especialista_id
     WHERE e.delegacion_id = v_deleg
       AND (v_rol = 'administrativo' OR e.id = v_esp)
       AND c.inicio >= v_desde
       AND c.inicio <  v_desde + INTERVAL 1 DAY
     ORDER BY e.id, c.inicio;
END//

DROP PROCEDURE IF EXISTS cita_posponer_personal//
CREATE PROCEDURE cita_posponer_personal(IN p_personal CHAR(36), IN p_folio VARCHAR(16))
BEGIN
    DECLARE v_deleg INT      DEFAULT NULL;
    DECLARE v_esp   INT      DEFAULT NULL;
    DECLARE v_id    CHAR(36) DEFAULT NULL;

    SELECT delegacion_id, especialista_id INTO v_deleg, v_esp
      FROM personal
     WHERE id = p_personal AND activo = 1 AND rol = 'especialista';
    IF v_esp IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'solo un especialista activo puede posponer citas';
    END IF;

    SELECT c.id INTO v_id
      FROM cita c
      JOIN especialista e ON e.id = c.especialista_id
     WHERE c.folio = p_folio AND e.id = v_esp AND e.delegacion_id = v_deleg;
    IF v_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la cita no es de este especialista';
    END IF;

    UPDATE cita SET estado = 'pospuesta' WHERE id = v_id AND estado = 'confirmada';
    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'solo se puede posponer una cita confirmada';
    END IF;
END//

DROP PROCEDURE IF EXISTS llamadas_historial_listar//
CREATE PROCEDURE llamadas_historial_listar(IN p_personal CHAR(36), IN p_limite INT)
BEGIN
    DECLARE v_deleg INT;

    SET v_deleg = personal_delegacion_de(p_personal, 'operador');
    IF v_deleg IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'solo un operador activo puede ver llamadas';
    END IF;

    IF p_limite IS NULL OR p_limite < 1 OR p_limite > 200 THEN
        SET p_limite = 50;
    END IF;

    CALL llamadas_marcar_perdidas(60);

    SELECT l.id AS llamada_id, l.inicio, l.solicitante_nombre, l.solicitante_telefono, l.telefono_verificado,
           IF(l.estado = 'perdida', 'perdida', 'contestada') AS resultado
      FROM llamada l
     WHERE l.delegacion_id = v_deleg
       AND l.estado IN ('finalizada', 'cortada', 'perdida')
       AND (l.estado = 'perdida' OR l.operador_id = p_personal)
     ORDER BY l.inicio DESC, l.id DESC
     LIMIT p_limite;
END//

DROP PROCEDURE IF EXISTS zz_permisos_acceso//
CREATE PROCEDURE zz_permisos_acceso()
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.USER_PRIVILEGES WHERE grantee = '''cruzroja_web''@''%''') THEN
        GRANT EXECUTE ON PROCEDURE cruzroja.citas_del_dia             TO 'cruzroja_web'@'%';
        GRANT EXECUTE ON PROCEDURE cruzroja.cita_posponer_personal    TO 'cruzroja_web'@'%';
        GRANT EXECUTE ON PROCEDURE cruzroja.llamadas_historial_listar TO 'cruzroja_web'@'%';
    END IF;
END//

DELIMITER ;

CALL zz_permisos_acceso();
DROP PROCEDURE zz_permisos_acceso;

SELECT routine_name AS nombre
  FROM information_schema.ROUTINES
 WHERE routine_schema = 'cruzroja'
   AND routine_name IN ('citas_del_dia', 'cita_posponer_personal', 'llamadas_historial_listar')
 ORDER BY routine_name;

SELECT column_name AS columna, column_type AS tipo
  FROM information_schema.COLUMNS
 WHERE table_schema = 'cruzroja' AND table_name = 'personal' AND column_name IN ('rol', 'especialista_id');
