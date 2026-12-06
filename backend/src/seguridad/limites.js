import { ErrorHttp } from '../errores.js';

const envios = new Map();

export function topeDeSmsPorTelefono(telefono, { maximo = 5, ventanaMs = 60 * 60_000, ahora = Date.now() } = {}) {
  for (const [numero, marcas] of envios) {
    const vigentes = marcas.filter((m) => ahora - m < ventanaMs);
    if (vigentes.length === 0) envios.delete(numero);
    else envios.set(numero, vigentes);
  }
  const marcas = envios.get(telefono) ?? [];
  if (marcas.length >= maximo) {
    throw new ErrorHttp(429, 'Demasiados códigos para este número. Intenta más tarde');
  }
  marcas.push(ahora);
  envios.set(telefono, marcas);
}

export function reiniciarTopes() {
  envios.clear();
}
