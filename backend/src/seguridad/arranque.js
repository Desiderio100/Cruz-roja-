import { crearJwt, modoAuth } from './jwt.js';
import { crearRefresco } from './refresco.js';

export function crearSeguridad(pool, entorno = process.env) {
  const modo = modoAuth(entorno);
  const jwt = crearJwt(entorno);
  const refresco = crearRefresco(pool);
  return { modo, jwt, refresco };
}

export function avisosDeProduccion(entorno = process.env) {
  if (entorno.NODE_ENV !== 'production') return [];
  const avisos = [];
  if (modoAuth(entorno) !== 'estricto') avisos.push('AUTH_MODO=compatible en producción: acepta peticiones sin token. Cámbialo a estricto.');
  if ((entorno.SMS_MODO || 'consola').toLowerCase() === 'consola') avisos.push('SMS_MODO=consola en producción: los códigos de verificación salen en el log y no llegan por SMS.');
  if (!entorno.TRUST_PROXY) avisos.push('TRUST_PROXY no está definido: detrás de un proxy, el límite por IP verá solo la IP del proxy.');
  return avisos;
}
