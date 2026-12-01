// Pruebas de Capacitación (src/rutas/cursos.js) contra las reglas de db/13_capacitacion.sql:
// la lista de cursos, el folio, el cupo, el celular repetido y la cancelación.
//
// Usan un MySQL LOCAL de verdad. Se niegan a correr contra otra base que no sea local,
// porque crean y borran cursos, inscripciones y dispositivos de prueba.
//
// Cómo correrlas:  npm run probar:todo   (necesitas backend/.env.local, ver .env.local.example)

import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import express from 'express';
import { crearPool } from '../src/db.js';
import { manejadorDeErrores } from '../src/errores.js';
import { rutasCursos, textoDuracion } from '../src/rutas/cursos.js';
import { rutasDispositivos } from '../src/rutas/dispositivos.js';

const baseLocal = ['127.0.0.1', 'localhost'].includes(process.env.DB_HOST);

describe('Capacitación', { skip: baseLocal ? false : 'DB_HOST debe ser 127.0.0.1 o localhost (ver .env.local.example)' }, () => {
  let pool, servidor, url, delegacionId;
  const cursos = [];
  const dispositivos = [];

  before(async () => {
    pool = crearPool();
    const app = express();
    app.use(express.json({ limit: '16kb' }));
    app.use('/api/cursos', rutasCursos(pool, { limitePorMinuto: 1000 }));
    app.use('/api/dispositivos', rutasDispositivos(pool));
    app.use(manejadorDeErrores);
    servidor = await new Promise((listo) => { const s = app.listen(0, '127.0.0.1', () => listo(s)); });
    url = `http://127.0.0.1:${servidor.address().port}`;
    const [[fila]] = await pool.query('SELECT id FROM delegacion WHERE activa = 1 ORDER BY id LIMIT 1');
    delegacionId = fila.id;
  });

  after(async () => {
    if (servidor) await new Promise((listo) => servidor.close(listo));
    if (pool) {
      if (cursos.length) {
        await pool.query('DELETE FROM inscripcion_curso WHERE curso_id IN (?)', [cursos]);
        await pool.query('DELETE FROM curso WHERE id IN (?)', [cursos]);
      }
      if (dispositivos.length) await pool.query('DELETE FROM dispositivo WHERE id IN (?)', [dispositivos]);
      await pool.end();
    }
  });

  // ── ayudas ────────────────────────────────────────────────────────────────
  const pedir = async (metodo, ruta, { cuerpo, dispositivo } = {}) => {
    const r = await fetch(url + ruta, {
      method: metodo,
      headers: {
        ...(cuerpo ? { 'Content-Type': 'application/json' } : {}),
        ...(dispositivo ? { 'X-Dispositivo-Id': dispositivo } : {}),
      },
      body: cuerpo ? JSON.stringify(cuerpo) : undefined,
    });
    const texto = await r.text();
    return { estado: r.status, json: texto ? JSON.parse(texto) : null };
  };

  async function nuevoDispositivo() {
    const { estado, json } = await pedir('POST', '/api/dispositivos', { cuerpo: {} });
    assert.equal(estado, 201);
    dispositivos.push(json.id);
    return json.id;
  }

  /** Un curso de prueba que empieza en `dias` días. */
  async function nuevoCurso({ cupo = 2, dias = 10, duracion = 90 } = {}) {
    const [r] = await pool.query(
      `INSERT INTO curso (delegacion_id, titulo, descripcion, inicio, duracion_min, cupo, costo_mxn)
       VALUES (?, 'Curso de prueba', 'x', UTC_TIMESTAMP(3) + INTERVAL ? DAY, ?, ?, 0)`,
      [delegacionId, dias, duracion, cupo]);
    cursos.push(r.insertId);
    return r.insertId;
  }

  const inscribir = (cursoId, dispositivo, telefono, nombre = 'Ana Prueba') =>
    pedir('POST', `/api/cursos/${cursoId}/inscripcion`, { dispositivo, cuerpo: { nombre, telefono } });

  const delCurso = async (cursoId) => (await pedir('GET', '/api/cursos')).json.cursos.find((c) => c.id === cursoId);

  // ── pruebas ───────────────────────────────────────────────────────────────
  test('la duración en minutos se muestra como texto', () => {
    assert.equal(textoDuracion(240), '4 horas');
    assert.equal(textoDuracion(60), '1 hora');
    assert.equal(textoDuracion(90), '1 hora 30 min');
    assert.equal(textoDuracion(45), '45 min');
    assert.equal(textoDuracion(null), null);
  });

  test('la lista trae los cursos próximos con duración, sede y lugares', async () => {
    const id = await nuevoCurso({ duracion: 90 });
    const curso = await delCurso(id);
    assert.ok(curso, 'el curso nuevo debe aparecer');
    assert.equal(curso.duracion, '1 hora 30 min');
    assert.equal(curso.inscritos, 0);
    assert.equal(curso.cupo, 2);
    assert.equal(typeof curso.sede, 'string');
    assert.equal(curso.duracion_min, undefined);
  });

  test('inscribirse da un folio CAP- de la base y aparece en mis inscripciones', async () => {
    const id = await nuevoCurso();
    const d = await nuevoDispositivo();
    const alta = await inscribir(id, d, '81 1000 0001');
    assert.equal(alta.estado, 201);
    assert.match(alta.json.folio, /^CAP-\d{6,}$/);
    assert.equal(alta.json.inscritos, 1);

    const mias = await pedir('GET', '/api/cursos/inscripciones', { dispositivo: d });
    assert.equal(mias.estado, 200);
    assert.deepEqual(mias.json.inscripciones.map((i) => i.folio), [alta.json.folio]);
    assert.equal(mias.json.inscripciones[0].curso_activo, true);
    assert.equal((await delCurso(id)).inscritos, 1);
  });

  test('no deja pasarse del cupo ni repetir el celular', async () => {
    const id = await nuevoCurso({ cupo: 2 });
    assert.equal((await inscribir(id, null, '8110000011')).estado, 201);
    assert.equal((await inscribir(id, null, '8110000011')).estado, 409);       // mismo celular
    assert.equal((await inscribir(id, null, '8110000012')).estado, 201);
    const lleno = await inscribir(id, null, '8110000013');
    assert.equal(lleno.estado, 409);                                            // ya no hay lugares
    assert.match(lleno.json.error, /lugares/);
  });

  test('cancelar libera el lugar; solo lo puede hacer el dispositivo que se inscribió', async () => {
    const id = await nuevoCurso({ cupo: 1 });
    const d = await nuevoDispositivo();
    const otro = await nuevoDispositivo();
    const alta = await inscribir(id, d, '8110000021');
    assert.equal(alta.estado, 201);
    assert.equal((await inscribir(id, null, '8110000022')).estado, 409);       // lleno

    const ruta = `/api/cursos/inscripciones/${alta.json.id}/cancelar`;
    assert.equal((await pedir('POST', ruta, { dispositivo: otro })).estado, 404);
    assert.equal((await pedir('POST', ruta)).estado, 401);                      // sin dispositivo
    assert.equal((await pedir('POST', ruta, { dispositivo: d })).estado, 204);
    assert.equal((await pedir('POST', ruta, { dispositivo: d })).estado, 204); // dos veces no falla

    assert.deepEqual((await pedir('GET', '/api/cursos/inscripciones', { dispositivo: d })).json.inscripciones, []);
    assert.equal((await delCurso(id)).inscritos, 0);
    assert.equal((await inscribir(id, null, '8110000022')).estado, 201);       // el lugar quedó libre
    assert.equal((await inscribir(id, d, '8110000021')).estado, 409);          // y ya lo ocupó otra persona
  });

  test('rechaza datos no válidos, cursos que no existen y ocultos', async () => {
    const id = await nuevoCurso();
    assert.equal((await inscribir(id, null, '123')).estado, 400);
    assert.equal((await inscribir(id, null, '8110000031', 'Al')).estado, 400);
    assert.equal((await inscribir(999999, null, '8110000031')).estado, 404);
    assert.equal((await inscribir(id, randomUUID(), '8110000031')).estado, 400);   // dispositivo desconocido
    await pool.query('UPDATE curso SET activo = 0 WHERE id = ?', [id]);
    assert.equal(await delCurso(id), undefined);
    assert.equal((await inscribir(id, null, '8110000031')).estado, 404);
  });
});
