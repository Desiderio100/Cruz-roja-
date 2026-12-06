-- =====================================================================
-- 22_tokens.sql  (MySQL 8.0 o superior)
-- Seguridad de la API: tokens de renovación (refresh) de los dispositivos.
--
-- QUÉ HACE
--   Crea la tabla refresh_token. Guarda solo la huella (SHA-256) de cada token, nunca el token.
--   Cada renovación gasta el token y entrega otro de la misma familia; si alguien reutiliza uno
--   ya gastado, la familia entera se revoca. Le da permisos a cruzroja_app solo sobre esa tabla.
--
-- CÓMO CORRERLO, conectado como avnadmin (desde backend/):
--   npm run db:correr -- ../db/22_tokens.sql
--   Corre después del 21. Se puede repetir: si la tabla ya existe, no cambia nada.
--   Si vuelves a correr el 03 (que quita y reasigna permisos), corre este otra vez para devolverle
--   el permiso sobre refresh_token a cruzroja_app.
-- =====================================================================
USE cruzroja;
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS refresh_token (
    id             CHAR(36)    NOT NULL,
    familia        CHAR(36)    NOT NULL,
    dispositivo_id CHAR(36)    NOT NULL,
    token_hash     CHAR(64)    NOT NULL,
    creado_en      DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
    expira_en      DATETIME(3) NOT NULL,
    usado_en       DATETIME(3) NULL,
    revocado       TINYINT(1)  NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    UNIQUE KEY refresh_token_hash_uq (token_hash),
    KEY refresh_token_familia_ix (familia),
    KEY refresh_token_dispositivo_ix (dispositivo_id),
    KEY refresh_token_expira_ix (expira_en),
    CONSTRAINT refresh_token_dispositivo_fk FOREIGN KEY (dispositivo_id) REFERENCES dispositivo (id) ON DELETE CASCADE
) ENGINE=InnoDB;

GRANT SELECT, INSERT, UPDATE, DELETE ON cruzroja.refresh_token TO 'cruzroja_app'@'%';

SELECT table_name AS tabla, column_name AS columna, column_type AS tipo
  FROM information_schema.COLUMNS
 WHERE table_schema = 'cruzroja' AND table_name = 'refresh_token'
 ORDER BY ordinal_position;
