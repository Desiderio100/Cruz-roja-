// Crea un curso de prueba LLENO para probar en el iPhone que no deja inscribirse (HU14, CP-HU14-08).
// El curso tiene 1 lugar y ese lugar queda ocupado por una inscripción de prueba.
//
//   node --env-file=.env scripts/curso_lleno_prueba.js            crea el curso lleno
//   node --env-file=.env scripts/curso_lleno_prueba.js --ocultar  lo oculta al terminar la prueba
//   node --env-file=.env scripts/curso_lleno_prueba.js --cancelar CAP-000069 CAP-000070
//        cancela inscripciones de prueba por folio y libera sus lugares
//   node --env-file=.env scripts/curso_lleno_prueba.js --limpiar 8112345678
//        al terminar: cancela lo inscrito con ese celular y oculta el curso de prueba
//
// Usa la cuenta del .env (cruzroja_app), que solo puede llamar los procedimientos de la base:
// no borra nada. Ocultar el curso (activo = 0) lo quita de la app sin perder el registro.
import { crearPool } from '../src/db.js';

const TITULO = 'Curso de prueba (lleno)';
const SEDE = 'Cruz Roja Monterrey (Sede Alfonso Reyes)';
const INICIO_MONTERREY = '2026-12-20 10:00';
const TELEFONO_PRUEBA = '+528100000001';

async function crearCursoLleno(pool) {
  const [[sede]] = await pool.query('SELECT id FROM delegacion WHERE nombre = ? AND activa = 1', [SEDE]);
  if (!sede) throw new Error(`No existe la delegación activa "${SEDE}"`);

  const [[yaExiste]] = await pool.query(
    'SELECT id FROM curso WHERE titulo = ? AND activo = 1 AND inicio > UTC_TIMESTAMP(3)', [TITULO]);
  if (yaExiste) {
    console.log(`Ya existe el curso de prueba (id ${yaExiste.id}). No se creó otro.`);
    return yaExiste.id;
  }

  const [resultado] = await pool.query('CALL curso_crear(?, ?, ?, ?, ?, ?, ?, ?)', [
    sede.id, TITULO, 'Curso para probar que la app no deja inscribirse cuando ya no hay lugares.',
    INICIO_MONTERREY, 60, 1, 0, null,
  ]);
  const cursoId = resultado[0][0].id;

  // Un dispositivo de prueba ocupa el único lugar.
  const [[{ dispositivo }]] = await pool.query('SELECT UUID() AS dispositivo');
  await pool.query('INSERT INTO dispositivo (id) VALUES (?)', [dispositivo]);
  const [inscripcion] = await pool.query('CALL curso_inscribir(?, ?, ?, ?)', [
    cursoId, dispositivo, 'Lugar ocupado (prueba)', TELEFONO_PRUEBA,
  ]);
  console.log(`Curso de prueba creado (id ${cursoId}), lleno con el folio ${inscripcion[0][0].folio}.`);
  return cursoId;
}

async function ocultarCurso(pool) {
  const [r] = await pool.query('UPDATE curso SET activo = 0 WHERE titulo = ? AND activo = 1', [TITULO]);
  console.log(r.affectedRows ? 'Curso de prueba oculto: ya no aparece en la app.' : 'No había curso de prueba visible.');
}

async function cancelarFolios(pool, folios) {
  if (!folios.length) throw new Error('Escribe los folios a cancelar, por ejemplo: --cancelar CAP-000069');
  for (const folio of folios) {
    const [[fila]] = await pool.query(
      'SELECT id, dispositivo_id, estado FROM inscripcion_curso WHERE folio = ?', [folio]);
    if (!fila) { console.log(`${folio}: no existe.`); continue; }
    if (fila.estado !== 'confirmada') { console.log(`${folio}: ya estaba ${fila.estado}.`); continue; }
    await pool.query('CALL inscripcion_cancelar(?, ?)', [fila.id, fila.dispositivo_id]);
    console.log(`${folio}: cancelada, el lugar quedó libre.`);
  }
}

async function limpiar(pool, celular) {
  const diez = String(celular ?? '').replace(/\D/g, '').slice(-10);
  if (diez.length !== 10) throw new Error('Escribe el celular de 10 dígitos que usaste, por ejemplo: --limpiar 8112345678');
  const [filas] = await pool.query(
    "SELECT folio FROM inscripcion_curso WHERE estado = 'confirmada' AND RIGHT(telefono, 10) = ?", [diez]);
  if (filas.length) await cancelarFolios(pool, filas.map((f) => f.folio));
  else console.log('No había inscripciones confirmadas con ese celular.');
  await ocultarCurso(pool);
}

const pool = crearPool();
try {
  const i = process.argv.indexOf('--cancelar');
  const l = process.argv.indexOf('--limpiar');
  if (l !== -1) await limpiar(pool, process.argv[l + 1]);
  else if (i !== -1) await cancelarFolios(pool, process.argv.slice(i + 1).map((f) => f.toUpperCase()));
  else if (process.argv.includes('--ocultar')) await ocultarCurso(pool);
  else await crearCursoLleno(pool);
} catch (error) {
  console.error('No se pudo:', error.message);
  process.exitCode = 1;
} finally {
  await pool.end();
}
