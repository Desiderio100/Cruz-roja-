import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { ErrorHttp } from '../errores.js';

const VIGENCIA_MS = 30 * 24 * 60 * 60 * 1000;
const GRACIA_MS = 30_000;
const FORMATO = /^rt_[A-Za-z0-9_-]{43}$/;

const huella = (token) => createHash('sha256').update(token).digest('hex');
const nuevoToken = () => `rt_${randomBytes(32).toString('base64url')}`;
const sesionInvalida = () => new ErrorHttp(401, 'sesión no válida');

export function crearRefresco(pool, { ahora = () => Date.now() } = {}) {
  async function insertar(ejecutor, dispositivoId, familia) {
    const token = nuevoToken();
    await ejecutor.execute(
      'INSERT INTO refresh_token (id, familia, dispositivo_id, token_hash, expira_en) VALUES (?, ?, ?, ?, ?)',
      [randomUUID(), familia, dispositivoId, huella(token), new Date(ahora() + VIGENCIA_MS)]
    );
    return token;
  }

  return {
    async emitir(dispositivoId) {
      return insertar(pool, dispositivoId, randomUUID());
    },

    async rotar(token) {
      if (!FORMATO.test(String(token ?? ''))) throw sesionInvalida();
      const conexion = await pool.getConnection();
      try {
        await conexion.beginTransaction();
        const [filas] = await conexion.execute(
          'SELECT id, familia, dispositivo_id, usado_en, revocado, expira_en FROM refresh_token WHERE token_hash = ? FOR UPDATE',
          [huella(token)]
        );
        const fila = filas[0];
        const ahoraMs = ahora();
        if (!fila || fila.revocado || new Date(fila.expira_en).getTime() <= ahoraMs) {
          await conexion.rollback();
          throw sesionInvalida();
        }
        if (fila.usado_en && ahoraMs - new Date(fila.usado_en).getTime() > GRACIA_MS) {
          await conexion.execute('UPDATE refresh_token SET revocado = 1 WHERE familia = ?', [fila.familia]);
          await conexion.commit();
          throw sesionInvalida();
        }
        if (!fila.usado_en) {
          await conexion.execute('UPDATE refresh_token SET usado_en = ? WHERE id = ?', [new Date(ahoraMs), fila.id]);
        }
        const nuevo = await insertar(conexion, fila.dispositivo_id, fila.familia);
        await conexion.commit();
        return { dispositivoId: fila.dispositivo_id, refresh: nuevo };
      } catch (error) {
        await conexion.rollback().catch(() => {});
        throw error;
      } finally {
        conexion.release();
      }
    },

    async revocar(token) {
      if (!FORMATO.test(String(token ?? ''))) return;
      const [filas] = await pool.execute('SELECT familia FROM refresh_token WHERE token_hash = ?', [huella(token)]);
      if (filas[0]) await pool.execute('UPDATE refresh_token SET revocado = 1 WHERE familia = ?', [filas[0].familia]);
    },

    async podar() {
      await pool.execute('DELETE FROM refresh_token WHERE expira_en < ?', [new Date(ahora() - 7 * 24 * 60 * 60 * 1000)]);
    },

    async disponible() {
      await pool.execute('SELECT 1 FROM refresh_token LIMIT 1');
    },
  };
}
