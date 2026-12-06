USE cruzroja;
SET NAMES utf8mb4;

SET @zz_ya := (SELECT COUNT(*) FROM information_schema.COLUMNS
                WHERE table_schema = 'cruzroja' AND table_name = 'llamada' AND column_name = 'tipo_sangre');

SET @zz_sql := IF(@zz_ya > 0, 'DO 0', '
ALTER TABLE llamada
    ADD COLUMN contacto_nombre     VARCHAR(120) NULL,
    ADD COLUMN contacto_parentesco VARCHAR(60)  NULL,
    ADD COLUMN contacto_telefono   VARCHAR(20)  NULL,
    ADD COLUMN tipo_sangre         VARCHAR(10)  NULL,
    ADD COLUMN alergias            VARCHAR(500) NULL');

PREPARE zz_s FROM @zz_sql;
EXECUTE zz_s;
DEALLOCATE PREPARE zz_s;

SET @zz_ya := (SELECT COUNT(*) FROM information_schema.COLUMNS
                WHERE table_schema = 'cruzroja' AND table_name = 'cita' AND column_name = 'alergias');

SET @zz_sql := IF(@zz_ya > 0, 'DO 0', 'ALTER TABLE cita ADD COLUMN alergias VARCHAR(500) NULL');

PREPARE zz_s FROM @zz_sql;
EXECUTE zz_s;
DEALLOCATE PREPARE zz_s;

DELIMITER //

DROP PROCEDURE IF EXISTS llamada_detalle//
CREATE PROCEDURE llamada_detalle(IN p_personal CHAR(36), IN p_llamada CHAR(36))
BEGIN
    DECLARE v_deleg INT;
    SET v_deleg = personal_delegacion_de(p_personal, 'operador');
    IF v_deleg IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'solo un operador activo puede ver llamadas';
    END IF;

    SELECT l.id AS llamada_id, l.estado, l.canal, l.inicio, d.nombre AS delegacion,
           l.solicitante_telefono, l.telefono_verificado,
           l.latitud, l.longitud, l.precision_m,
           f.nombre, f.celular, f.motivo, f.num_lesionados, f.lesion_principal,
           f.lugar, f.ubicacion, f.comentarios,
           f.editado_por, f.actualizada AS ficha_actualizada,
           l.contacto_nombre, l.contacto_parentesco, l.contacto_telefono,
           l.tipo_sangre, l.alergias
      FROM llamada l
      JOIN delegacion d ON d.id = l.delegacion_id
      LEFT JOIN ficha f ON f.llamada_id = l.id
     WHERE l.id = p_llamada AND l.operador_id = p_personal;
END//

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
           e.id AS especialista_id, e.nombre AS especialista,
           IF(c.servicio = 'nutricion', c.alergias, NULL) AS alergias
      FROM cita c
      JOIN especialista e ON e.id = c.especialista_id
     WHERE e.delegacion_id = v_deleg
       AND (v_rol = 'administrativo' OR e.id = v_esp)
       AND c.inicio >= v_desde
       AND c.inicio <  v_desde + INTERVAL 1 DAY
     ORDER BY e.id, c.inicio;
END//

DROP PROCEDURE IF EXISTS zz_permisos_datos_medicos//
CREATE PROCEDURE zz_permisos_datos_medicos()
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.USER_PRIVILEGES WHERE grantee = '''cruzroja_web''@''%''') THEN
        GRANT EXECUTE ON PROCEDURE cruzroja.llamada_detalle TO 'cruzroja_web'@'%';
        GRANT EXECUTE ON PROCEDURE cruzroja.citas_del_dia   TO 'cruzroja_web'@'%';
    END IF;
END//

DELIMITER ;

CALL zz_permisos_datos_medicos();
DROP PROCEDURE zz_permisos_datos_medicos;

SELECT table_name AS tabla, column_name AS columna, column_type AS tipo
  FROM information_schema.COLUMNS
 WHERE table_schema = 'cruzroja'
   AND ((table_name = 'llamada' AND column_name IN ('contacto_nombre', 'contacto_parentesco', 'contacto_telefono', 'tipo_sangre', 'alergias'))
     OR (table_name = 'cita' AND column_name = 'alergias'))
 ORDER BY table_name, column_name;
