USE cruzroja;
SET NAMES utf8mb4;

DELIMITER //

DROP PROCEDURE IF EXISTS llamada_actual//
CREATE PROCEDURE llamada_actual(IN p_personal CHAR(36))
BEGIN
    DECLARE v_deleg   INT;
    DECLARE v_llamada CHAR(36) DEFAULT NULL;

    SET v_deleg = personal_delegacion_de(p_personal, 'operador');
    IF v_deleg IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'solo un operador activo puede ver llamadas';
    END IF;

    SELECT id INTO v_llamada
      FROM llamada
     WHERE operador_id = p_personal AND estado IN ('entrante', 'en_curso')
     ORDER BY inicio, id
     LIMIT 1;

    IF v_llamada IS NOT NULL THEN
        CALL llamada_detalle(p_personal, v_llamada);
    END IF;
END//

DROP PROCEDURE IF EXISTS llamadas_entrantes_listar//
CREATE PROCEDURE llamadas_entrantes_listar(IN p_personal CHAR(36))
BEGIN
    DECLARE v_deleg INT;

    SET v_deleg = personal_delegacion_de(p_personal, 'operador');
    IF v_deleg IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'solo un operador activo puede ver llamadas';
    END IF;

    CALL llamadas_marcar_perdidas(60);

    SELECT l.id AS llamada_id, l.inicio, l.solicitante_nombre, l.solicitante_telefono, l.telefono_verificado
      FROM llamada l
     WHERE l.delegacion_id = v_deleg
       AND l.operador_id IS NULL
       AND l.estado = 'entrante'
     ORDER BY l.inicio, l.id;
END//

DROP PROCEDURE IF EXISTS llamada_contestar//
CREATE PROCEDURE llamada_contestar(IN p_personal CHAR(36), IN p_llamada CHAR(36))
BEGIN
    DECLARE v_deleg INT;
    DECLARE v_ahora DATETIME(3);

    SET v_deleg = personal_delegacion_de(p_personal, 'operador');
    IF v_deleg IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'solo un operador activo puede contestar llamadas';
    END IF;

    CALL llamadas_marcar_perdidas(60);

    IF EXISTS (SELECT 1 FROM llamada WHERE operador_id = p_personal AND estado IN ('entrante', 'en_curso')) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ya tiene una llamada en curso';
    END IF;

    SET v_ahora = UTC_TIMESTAMP(3);
    UPDATE llamada
       SET operador_id = p_personal,
           estado = 'en_curso',
           conectada_en = v_ahora,
           datos_recibidos_en = v_ahora
     WHERE id = p_llamada
       AND delegacion_id = v_deleg
       AND operador_id IS NULL
       AND estado = 'entrante';

    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la llamada ya fue contestada o ya no está disponible';
    END IF;

    CALL llamada_detalle(p_personal, p_llamada);
END//

DROP PROCEDURE IF EXISTS zz_permisos_contestar//
CREATE PROCEDURE zz_permisos_contestar()
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.USER_PRIVILEGES WHERE grantee = '''cruzroja_web''@''%''') THEN
        GRANT EXECUTE ON PROCEDURE cruzroja.llamada_actual            TO 'cruzroja_web'@'%';
        GRANT EXECUTE ON PROCEDURE cruzroja.llamadas_entrantes_listar TO 'cruzroja_web'@'%';
        GRANT EXECUTE ON PROCEDURE cruzroja.llamada_contestar         TO 'cruzroja_web'@'%';
    END IF;
END//

DELIMITER ;

CALL zz_permisos_contestar();
DROP PROCEDURE zz_permisos_contestar;

SELECT routine_name AS nombre
  FROM information_schema.ROUTINES
 WHERE routine_schema = 'cruzroja'
   AND routine_name IN ('llamada_actual', 'llamadas_entrantes_listar', 'llamada_contestar')
 ORDER BY routine_name;
