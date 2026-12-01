USE cruzroja;
SET NAMES utf8mb4;

DELIMITER //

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
     ORDER BY l.inicio DESC, l.id DESC
     LIMIT p_limite;
END//

DROP PROCEDURE IF EXISTS zz_permisos_historial//
CREATE PROCEDURE zz_permisos_historial()
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.USER_PRIVILEGES WHERE grantee = '''cruzroja_web''@''%''') THEN
        GRANT EXECUTE ON PROCEDURE cruzroja.llamadas_historial_listar TO 'cruzroja_web'@'%';
    END IF;
END//

DELIMITER ;

CALL zz_permisos_historial();
DROP PROCEDURE zz_permisos_historial;

SELECT routine_name AS nombre
  FROM information_schema.ROUTINES
 WHERE routine_schema = 'cruzroja' AND routine_name = 'llamadas_historial_listar';
