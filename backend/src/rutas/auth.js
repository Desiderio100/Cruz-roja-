import { Router } from 'express';
import { ErrorHttp } from '../errores.js';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export async function paqueteDeTokens(seguridad, dispositivoId, refresh) {
  return {
    token_type: 'Bearer',
    access_token: await seguridad.jwt.emitir(dispositivoId),
    expires_in: seguridad.jwt.vigenciaSegundos,
    refresh_token: refresh,
  };
}

function tablaFaltante(error) {
  return error?.code === 'ER_NO_SUCH_TABLE' || error?.code === 'ER_TABLEACCESS_DENIED_ERROR';
}

export function rutasAuth(pool, seguridad) {
  const router = Router();

  router.use((_req, res, next) => {
    res.set('Cache-Control', 'no-store');
    next();
  });

  router.post('/iniciar', async (req, res) => {
    if (seguridad.modo !== 'compatible') throw new ErrorHttp(403, 'este dispositivo debe registrarse de nuevo');
    const id = String(req.body?.deviceId ?? '').toLowerCase();
    if (!UUID.test(id)) throw new ErrorHttp(400, 'datos no válidos');
    const [filas] = await pool.execute('SELECT 1 FROM dispositivo WHERE id = ?', [id]);
    if (filas.length === 0) throw new ErrorHttp(404, 'el dispositivo no existe');
    try {
      const refresh = await seguridad.refresco.emitir(id);
      res.json(await paqueteDeTokens(seguridad, id, refresh));
    } catch (error) {
      if (tablaFaltante(error)) throw new ErrorHttp(503, 'la sesión segura no está disponible por ahora');
      throw error;
    }
  });

  router.post('/refrescar', async (req, res) => {
    try {
      const { dispositivoId, refresh } = await seguridad.refresco.rotar(req.body?.refresh_token);
      res.json(await paqueteDeTokens(seguridad, dispositivoId, refresh));
    } catch (error) {
      if (tablaFaltante(error)) throw new ErrorHttp(503, 'la sesión segura no está disponible por ahora');
      throw error;
    }
  });

  router.post('/salir', async (req, res) => {
    try {
      await seguridad.refresco.revocar(req.body?.refresh_token);
    } catch (error) {
      if (!tablaFaltante(error)) throw error;
    }
    res.status(204).end();
  });

  return router;
}
