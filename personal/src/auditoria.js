import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const RAIZ = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const SONDEOS = new Set(['/llamadas/actual', '/llamadas/entrantes', '/llamadas/transcripcion']);
const ESPERA_SONDEO_MS = 10 * 60_000;
const MAXIMO_SONDEOS = 2000;

function origenDe(req) {
  const ip = req.ip ?? '';
  return ip.startsWith('::ffff:') ? ip.slice(7) : ip || 'desconocido';
}

function carpetaDeRegistro() {
  const carpeta = process.env.AUDITORIA_CARPETA || path.join(RAIZ, 'logs');
  try {
    fs.mkdirSync(carpeta, { recursive: true, mode: 0o700 });
  } catch (error) {
    console.error('No se pudo crear la carpeta de auditoría:', error.code ?? error.message);
    return null;
  }
  return carpeta;
}

export function auditar({ escribir } = {}) {
  const carpeta = escribir ? null : carpetaDeRegistro();
  const archivo = carpeta ? path.join(carpeta, 'auditoria.log') : null;
  const sondeos = new Map();

  const anotar = escribir ?? ((registro) => {
    const linea = JSON.stringify(registro);
    console.log(`AUDITORIA ${linea}`);
    if (archivo) fs.appendFile(archivo, `${linea}\n`, { mode: 0o600 }, () => {});
  });

  return (req, res, next) => {
    const ruta = req.path;
    const usuarioInicial = req.session?.usuario ?? null;

    res.on('finish', () => {
      const usuario = req.session?.usuario ?? usuarioInicial;
      const clave = ruta.toLowerCase();
      let evento = 'consulta';
      if (req.method === 'POST' && clave === '/acceso') evento = usuario && res.statusCode === 302 ? 'acceso_correcto' : 'acceso_fallido';
      else if (clave === '/acceso/salir') evento = 'salida';
      else if (req.method !== 'GET') evento = 'cambio';
      else if (!usuario) return;

      if (evento === 'consulta' && SONDEOS.has(clave) && usuario) {
        const llave = `${usuario.id}|${clave}`;
        const ahora = Date.now();
        if (ahora - (sondeos.get(llave) ?? 0) < ESPERA_SONDEO_MS) return;
        if (sondeos.size >= MAXIMO_SONDEOS) sondeos.clear();
        sondeos.set(llave, ahora);
      }

      anotar({
        t: new Date().toISOString(),
        evento,
        usuario: usuario?.id ?? null,
        rol: usuario?.rol ?? null,
        ip: origenDe(req),
        metodo: req.method,
        ruta,
        estado: res.statusCode,
      });
    });
    next();
  };
}
