import { randomUUID } from 'node:crypto';
import { Router } from 'express';
import rateLimit from 'express-rate-limit';
import { z } from 'zod';
import { llamar } from '../db.js';
import { ErrorHttp } from '../errores.js';

/**
 * HU14 — Inscripción a capacitación (RF29).   Dueño: Desiderio
 *   GET  /api/cursos                                próximos cursos con fecha, sede y lugares disponibles
 *   POST /api/cursos/:id/inscripcion                aparta un lugar y devuelve el folio de confirmación
 *   GET  /api/cursos/inscripciones                  inscripciones vigentes hechas desde este dispositivo
 *   POST /api/cursos/inscripciones/:id/cancelar     cancela una inscripción propia y libera el lugar
 *
 * Necesita db/13_capacitacion.sql. Los cursos los da de alta el personal desde la base
 * (db/15_agregar_cursos.sql); aquí solo se leen.
 * El cupo se comprueba dentro de una transacción con el curso bloqueado (SELECT ... FOR UPDATE),
 * así dos personas no pueden quedarse con el último lugar; además la base lo vuelve a revisar
 * (disparador inscripcion_antes_de_insertar), también para quien inserte a mano. Solo cuentan
 * las inscripciones confirmadas: una cancelada libera su lugar. Un mismo celular no puede tener
 * dos inscripciones confirmadas al mismo curso. El folio (CAP-000001) lo asigna la base.
 * El header X-Dispositivo-Id es opcional al inscribirse; si llega, la inscripción queda ligada al
 * dispositivo para poder consultarla y cancelarla después.
 */

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const datosInscripcion = z.object({
  nombre: z.string().trim().min(3).max(120),
  telefono: z.string().max(20),
});

/** Deja solo los 10 dígitos del celular (quita espacios, guiones y la lada +52). */
function celular(valor) {
  let digitos = String(valor).replace(/\D/g, '');
  if (digitos.length === 12 && digitos.startsWith('52')) digitos = digitos.slice(2);
  if (digitos.length !== 10) throw new ErrorHttp(400, 'Escribe un celular de 10 dígitos.');
  return digitos;
}

function dispositivoOpcional(req) {
  const id = String(req.get('X-Dispositivo-Id') || '').toLowerCase();
  return UUID.test(id) ? id : null;
}

/** 240 → "4 horas"; 90 → "1 hora 30 min"; 45 → "45 min" (el texto que muestra la app). */
export function textoDuracion(minutos) {
  if (!minutos) return null;
  const horas = Math.floor(minutos / 60);
  const resto = minutos % 60;
  const textoHoras = horas === 1 ? '1 hora' : `${horas} horas`;
  if (horas === 0) return `${resto} min`;
  return resto === 0 ? textoHoras : `${textoHoras} ${resto} min`;
}

/** @param {{ limitePorMinuto?: number }} [opciones] las pruebas suben el límite. */
export function rutasCursos(pool, { limitePorMinuto = 10 } = {}) {
  const router = Router();

  // Cada inscripción o cancelación escribe en la base: límite más estricto que el general.
  const limiteInscripciones = rateLimit({ windowMs: 60_000, limit: limitePorMinuto, standardHeaders: 'draft-7', legacyHeaders: false });

  router.get('/', async (_req, res) => {
    const [filas] = await pool.query(
      `SELECT c.id, c.titulo, c.descripcion, c.inicio, c.cupo, c.duracion_min, c.costo_mxn,
              (SELECT COUNT(*) FROM inscripcion_curso i
                WHERE i.curso_id = c.id AND i.estado = 'confirmada') AS inscritos,
              d.id AS delegacion_id, d.nombre AS sede, COALESCE(c.lugar, d.direccion) AS direccion
         FROM curso c
         JOIN delegacion d ON d.id = c.delegacion_id
        WHERE c.activo = 1 AND c.inicio > UTC_TIMESTAMP(3)
        ORDER BY c.inicio, c.id`
    );
    res.set('Cache-Control', 'no-cache');
    res.json({
      cursos: filas.map(({ duracion_min: minutos, ...c }) => ({
        ...c,
        duracion: textoDuracion(minutos),
        inscritos: Number(c.inscritos),
      })),
    });
  });

  router.get('/inscripciones', async (req, res) => {
    const dispositivo = dispositivoOpcional(req);
    if (!dispositivo) throw new ErrorHttp(401, 'falta el dispositivo');
    // Solo las confirmadas: una cancelada (por la persona o por el personal) ya no aparta lugar.
    const [filas] = await pool.query(
      `SELECT i.id, i.folio, i.curso_id, c.titulo, c.inicio, d.nombre AS sede, c.activo AS curso_activo
         FROM inscripcion_curso i
         JOIN curso c ON c.id = i.curso_id
         JOIN delegacion d ON d.id = c.delegacion_id
        WHERE i.dispositivo_id = ? AND i.estado = 'confirmada'
        ORDER BY c.inicio`,
      [dispositivo]
    );
    res.json({ inscripciones: filas.map((f) => ({ ...f, curso_activo: f.curso_activo === 1 })) });
  });

  router.post('/inscripciones/:id/cancelar', limiteInscripciones, async (req, res) => {
    const dispositivo = dispositivoOpcional(req);
    if (!dispositivo) throw new ErrorHttp(401, 'falta el dispositivo');
    if (!UUID.test(req.params.id)) throw new ErrorHttp(404, 'la inscripción no existe');
    // Solo el dispositivo que la hizo; si el curso ya empezó, la base responde 409.
    await llamar(pool, 'CALL inscripcion_cancelar(?, ?)', [req.params.id.toLowerCase(), dispositivo]);
    res.status(204).end();
  });

  router.post('/:id/inscripcion', limiteInscripciones, async (req, res) => {
    const cursoId = Number(req.params.id);
    if (!Number.isInteger(cursoId) || cursoId < 1) throw new ErrorHttp(404, 'El curso no existe.');
    const datos = datosInscripcion.safeParse(req.body ?? {});
    if (!datos.success) throw new ErrorHttp(400, 'Escribe tu nombre y un celular de 10 dígitos.');
    const telefono = celular(datos.data.telefono);
    const dispositivo = dispositivoOpcional(req);

    const conexion = await pool.getConnection();
    try {
      await conexion.beginTransaction();

      const [[curso]] = await conexion.query(
        'SELECT id, titulo, inicio, cupo, activo FROM curso WHERE id = ? FOR UPDATE',
        [cursoId]
      );
      if (!curso || !curso.activo) throw new ErrorHttp(404, 'El curso no existe.');
      if (curso.inicio <= new Date()) throw new ErrorHttp(409, 'Este curso ya empezó.');

      const [[{ inscritos }]] = await conexion.query(
        "SELECT COUNT(*) AS inscritos FROM inscripcion_curso WHERE curso_id = ? AND estado = 'confirmada'",
        [cursoId]
      );
      if (Number(inscritos) >= curso.cupo) {
        throw new ErrorHttp(409, 'Este curso ya no tiene lugares. Revisa otras fechas.');
      }

      const id = randomUUID();
      try {
        await conexion.execute(
          'INSERT INTO inscripcion_curso (id, curso_id, nombre, telefono, dispositivo_id) VALUES (?, ?, ?, ?, ?)',
          [id, cursoId, datos.data.nombre, telefono, dispositivo]
        );
      } catch (error) {
        if (error.code === 'ER_DUP_ENTRY') throw new ErrorHttp(409, 'Ese celular ya está inscrito en este curso.');
        if (error.code === 'ER_NO_REFERENCED_ROW_2') throw new ErrorHttp(400, 'dispositivo no registrado');
        throw error;
      }

      // El folio lo asigna la base al insertar (CAP-000001...).
      const [[{ folio }]] = await conexion.query('SELECT folio FROM inscripcion_curso WHERE id = ?', [id]);

      await conexion.commit();
      res.status(201).json({
        id,
        folio,
        curso_id: cursoId,
        inscritos: Number(inscritos) + 1,
        cupo: curso.cupo,
      });
    } catch (error) {
      await conexion.rollback().catch(() => {});
      throw error;
    } finally {
      conexion.release();
    }
  });

  return router;
}
