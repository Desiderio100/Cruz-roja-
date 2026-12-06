import { Router } from 'express';
import { llamar } from '../db.js';
import { paqueteDeTokens } from './auth.js';

/**
 * Registro provisional de dispositivos (hasta que la pantalla 1 tenga el suyo).   Dueño: Luis
 *   POST /api/dispositivos   crea un dispositivo y devuelve su id
 */
export function rutasDispositivos(pool, seguridad) {
  const router = Router();

  router.post('/', async (req, res) => {
    const telefono = (req.body && req.body.telefono) || null;
    const filas = await llamar(pool, 'CALL dispositivo_registrar(?)', [telefono]);
    const dispositivo = filas[0];
    if (!seguridad || !dispositivo?.id) return res.status(201).json(dispositivo);

    try {
      const refresh = await seguridad.refresco.emitir(dispositivo.id);
      res.set('Cache-Control', 'no-store');
      return res.status(201).json({ ...dispositivo, ...(await paqueteDeTokens(seguridad, dispositivo.id, refresh)) });
    } catch (error) {
      if (seguridad.modo === 'estricto') throw error;
      console.warn('No se emitieron tokens para el dispositivo nuevo (¿falta correr db/22_tokens.sql?):', error.code ?? error.message);
      res.status(201).json(dispositivo);
    }
  });

  return router;
}
