USE cruzroja;
SET NAMES utf8mb4;

SET @zz_ya := (SELECT COUNT(*) FROM information_schema.COLUMNS
                WHERE table_schema = 'cruzroja' AND table_name = 'ficha' AND column_name = 'delegacion_id');

SET @zz_sql := IF(@zz_ya > 0, 'DO 0', '
ALTER TABLE ficha
    MODIFY COLUMN llamada_id    CHAR(36) NULL,
    ADD COLUMN    delegacion_id INT      NULL AFTER llamada_id,
    ADD COLUMN    creado_por    CHAR(36) NULL AFTER delegacion_id,
    ADD COLUMN    creada        DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)) AFTER comentarios,
    ADD KEY       ficha_delegacion_creada_idx (delegacion_id, creada),
    ADD CONSTRAINT ficha_delegacion_fk FOREIGN KEY (delegacion_id) REFERENCES delegacion (id),
    ADD CONSTRAINT ficha_creado_por_fk FOREIGN KEY (creado_por) REFERENCES personal (id)');

PREPARE zz_s FROM @zz_sql;
EXECUTE zz_s;
DEALLOCATE PREPARE zz_s;

UPDATE ficha f
  JOIN llamada l ON l.id = f.llamada_id
   SET f.delegacion_id = l.delegacion_id,
       f.creada        = l.inicio
 WHERE f.delegacion_id IS NULL;

DELIMITER //

DROP TRIGGER IF EXISTS ficha_antes_de_insertar//
CREATE TRIGGER ficha_antes_de_insertar BEFORE INSERT ON ficha
FOR EACH ROW
BEGIN
    IF NEW.delegacion_id IS NULL AND NEW.llamada_id IS NOT NULL THEN
        SET NEW.delegacion_id = (SELECT delegacion_id FROM llamada WHERE id = NEW.llamada_id);
    END IF;
END//

DROP PROCEDURE IF EXISTS ficha_crear//
CREATE PROCEDURE ficha_crear(
    IN p_personal         CHAR(36),
    IN p_nombre           VARCHAR(120),
    IN p_celular          VARCHAR(20),
    IN p_motivo           VARCHAR(500),
    IN p_num_lesionados   INT,
    IN p_lesion_principal VARCHAR(200),
    IN p_lugar            VARCHAR(300),
    IN p_ubicacion        VARCHAR(300),
    IN p_comentarios      TEXT
)
BEGIN
    DECLARE v_deleg   INT;
    DECLARE v_celular VARCHAR(20);
    DECLARE v_id      CHAR(36);

    SET v_deleg = personal_delegacion_de(p_personal, 'operador');
    IF v_deleg IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'solo un operador activo puede crear fichas';
    END IF;

    SET v_celular = NULLIF(REPLACE(REPLACE(TRIM(p_celular), ' ', ''), '-', ''), '');
    IF v_celular IS NOT NULL AND v_celular NOT REGEXP '^[+]?[0-9]{10,15}$' THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'celular no valido';
    END IF;
    IF p_num_lesionados IS NOT NULL AND (p_num_lesionados < 0 OR p_num_lesionados > 32767) THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'numero de lesionados no valido';
    END IF;
    IF v_celular IS NULL AND p_num_lesionados IS NULL
       AND NULLIF(TRIM(p_nombre), '') IS NULL
       AND NULLIF(TRIM(p_motivo), '') IS NULL
       AND NULLIF(TRIM(p_lesion_principal), '') IS NULL
       AND NULLIF(TRIM(p_lugar), '') IS NULL
       AND NULLIF(TRIM(p_ubicacion), '') IS NULL
       AND NULLIF(TRIM(p_comentarios), '') IS NULL THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'la ficha esta vacia';
    END IF;

    SET v_id = UUID();
    INSERT INTO ficha (id, llamada_id, delegacion_id, creado_por, nombre, celular, motivo, num_lesionados,
                       lesion_principal, lugar, ubicacion, comentarios)
    VALUES (v_id, NULL, v_deleg, p_personal, NULLIF(TRIM(p_nombre), ''), v_celular, NULLIF(TRIM(p_motivo), ''),
            p_num_lesionados, NULLIF(TRIM(p_lesion_principal), ''), NULLIF(TRIM(p_lugar), ''),
            NULLIF(TRIM(p_ubicacion), ''), NULLIF(TRIM(p_comentarios), ''));

    SELECT v_id AS ficha_id;
END//

DROP PROCEDURE IF EXISTS fichas_listar//
CREATE PROCEDURE fichas_listar(IN p_personal CHAR(36), IN p_limite INT)
BEGIN
    DECLARE v_deleg INT;

    SET v_deleg = personal_delegacion_de(p_personal, 'operador');
    IF v_deleg IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'solo un operador activo puede ver fichas';
    END IF;

    IF p_limite IS NULL OR p_limite < 1 OR p_limite > 200 THEN
        SET p_limite = 100;
    END IF;

    SELECT f.id AS ficha_id, f.creada, f.nombre, f.celular, f.motivo
      FROM ficha f
      LEFT JOIN llamada l ON l.id = f.llamada_id
     WHERE f.delegacion_id = v_deleg
       AND (f.llamada_id IS NULL OR l.estado IN ('en_curso', 'finalizada', 'cortada'))
     ORDER BY f.creada DESC, f.id DESC
     LIMIT p_limite;
END//

DROP PROCEDURE IF EXISTS ficha_leer//
CREATE PROCEDURE ficha_leer(IN p_personal CHAR(36), IN p_ficha CHAR(36))
BEGIN
    DECLARE v_deleg INT;

    SET v_deleg = personal_delegacion_de(p_personal, 'operador');
    IF v_deleg IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'solo un operador activo puede ver fichas';
    END IF;

    SELECT f.id AS ficha_id, f.creada, f.actualizada, f.nombre, f.celular, f.motivo, f.num_lesionados,
           f.lesion_principal, f.lugar, f.ubicacion, f.comentarios
      FROM ficha f
     WHERE f.id = p_ficha AND f.delegacion_id = v_deleg;
END//

DROP PROCEDURE IF EXISTS ficha_actualizar//
CREATE PROCEDURE ficha_actualizar(
    IN p_personal         CHAR(36),
    IN p_ficha            CHAR(36),
    IN p_nombre           VARCHAR(120),
    IN p_celular          VARCHAR(20),
    IN p_motivo           VARCHAR(500),
    IN p_num_lesionados   INT,
    IN p_lesion_principal VARCHAR(200),
    IN p_lugar            VARCHAR(300),
    IN p_ubicacion        VARCHAR(300),
    IN p_comentarios      TEXT
)
BEGIN
    DECLARE v_deleg   INT;
    DECLARE v_celular VARCHAR(20);

    SET v_deleg = personal_delegacion_de(p_personal, 'operador');
    IF v_deleg IS NULL OR NOT EXISTS (SELECT 1 FROM ficha WHERE id = p_ficha AND delegacion_id = v_deleg) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la ficha no es de esta delegacion';
    END IF;

    SET v_celular = NULLIF(REPLACE(REPLACE(TRIM(p_celular), ' ', ''), '-', ''), '');
    IF v_celular IS NOT NULL AND v_celular NOT REGEXP '^[+]?[0-9]{10,15}$' THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'celular no valido';
    END IF;
    IF p_num_lesionados IS NOT NULL AND (p_num_lesionados < 0 OR p_num_lesionados > 32767) THEN
        SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'numero de lesionados no valido';
    END IF;

    UPDATE ficha
       SET nombre           = NULLIF(TRIM(p_nombre), ''),
           celular          = v_celular,
           motivo           = NULLIF(TRIM(p_motivo), ''),
           num_lesionados   = p_num_lesionados,
           lesion_principal = NULLIF(TRIM(p_lesion_principal), ''),
           lugar            = NULLIF(TRIM(p_lugar), ''),
           ubicacion        = NULLIF(TRIM(p_ubicacion), ''),
           comentarios      = NULLIF(TRIM(p_comentarios), ''),
           editado_por      = p_personal
     WHERE id = p_ficha AND delegacion_id = v_deleg;

    SELECT actualizada AS ficha_actualizada FROM ficha WHERE id = p_ficha;
END//

DROP PROCEDURE IF EXISTS zz_permisos_fichas//
CREATE PROCEDURE zz_permisos_fichas()
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.USER_PRIVILEGES WHERE grantee = '''cruzroja_web''@''%''') THEN
        GRANT EXECUTE ON PROCEDURE cruzroja.ficha_crear      TO 'cruzroja_web'@'%';
        GRANT EXECUTE ON PROCEDURE cruzroja.fichas_listar    TO 'cruzroja_web'@'%';
        GRANT EXECUTE ON PROCEDURE cruzroja.ficha_leer       TO 'cruzroja_web'@'%';
        GRANT EXECUTE ON PROCEDURE cruzroja.ficha_actualizar TO 'cruzroja_web'@'%';
    END IF;
END//

DELIMITER ;

CALL zz_permisos_fichas();
DROP PROCEDURE zz_permisos_fichas;

SELECT routine_name AS nombre
  FROM information_schema.ROUTINES
 WHERE routine_schema = 'cruzroja'
   AND routine_name IN ('ficha_crear', 'fichas_listar', 'ficha_leer', 'ficha_actualizar')
 ORDER BY routine_name;

SELECT column_name AS columna, is_nullable AS acepta_nulo
  FROM information_schema.COLUMNS
 WHERE table_schema = 'cruzroja' AND table_name = 'ficha'
   AND column_name IN ('llamada_id', 'delegacion_id', 'creado_por', 'creada');
