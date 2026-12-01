import { Router } from 'express';
import { requiereRol } from '../sesion.js';
import { cuando } from '../zona.js';
import { ErrorHttp } from '../errores.js';
import { fichaDeCuerpo } from '../ficha.js';
import { paginaFicha } from '../vistas/fichas.js';

const LIMITE_FICHAS = 100;

export function rutasFichas(repositorio) {
  const router = Router();
  router.use('/Fichas', requiereRol('operador'));

  router.get('/Fichas/Nueva', (req, res) => {
    res.type('html').send(paginaFicha({ token: req.session.csrf, ficha: null, cuando: null }));
  });

  router.get('/Fichas/Lista', async (req, res) => {
    const fichas = await repositorio.fichas(req.session.usuario.id, LIMITE_FICHAS);
    res.json(
      fichas.map((f) => ({
        id: f.id,
        cuando: cuando(f.creada),
        nombre: f.nombre,
        celular: f.celular,
        motivo: f.motivo,
      })),
    );
  });

  router.get('/Fichas/:id', async (req, res) => {
    const id = req.params.id;
    const ficha = id.length <= 36 ? await repositorio.ficha(req.session.usuario.id, id) : null;
    if (!ficha) throw new ErrorHttp(404, 'La ficha no existe');
    res.type('html').send(paginaFicha({ token: req.session.csrf, ficha, cuando: cuando(ficha.creada) }));
  });

  router.post('/Fichas/Crear', async (req, res) => {
    const revisada = fichaDeCuerpo(req.body ?? {});
    if (revisada.fallo) return res.status(400).json(revisada.fallo);
    const id = await repositorio.crearFicha(req.session.usuario.id, revisada.ficha);
    res.json({ ok: true, id });
  });

  router.post('/Fichas/Guardar', async (req, res) => {
    const cuerpo = req.body ?? {};
    if (typeof cuerpo.ficha !== 'string' || !cuerpo.ficha || cuerpo.ficha.length > 36) {
      throw new ErrorHttp(400, 'Falta la ficha');
    }
    const revisada = fichaDeCuerpo(cuerpo);
    if (revisada.fallo) return res.status(400).json(revisada.fallo);
    await repositorio.actualizarFicha(req.session.usuario.id, cuerpo.ficha, revisada.ficha);
    res.json({ ok: true });
  });

  return router;
}
