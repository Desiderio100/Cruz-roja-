import { randomBytes, randomUUID } from 'node:crypto';
import { SignJWT, jwtVerify, errors } from 'jose';

const EMISOR = 'cruzroja-api';
const AUDIENCIA = 'cruzroja-app';
const TIPO = 'at+jwt';
const VIGENCIA_SEGUNDOS = 15 * 60;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

export class ErrorToken extends Error {
  constructor(codigo, mensaje) {
    super(mensaje);
    this.codigo = codigo;
  }
}

export function modoAuth(entorno = process.env) {
  const valor = (entorno.AUTH_MODO || 'compatible').trim().toLowerCase();
  if (valor !== 'compatible' && valor !== 'estricto') {
    throw new Error('AUTH_MODO debe ser "compatible" o "estricto"');
  }
  return valor;
}

function secretoJwt(entorno) {
  const valor = (entorno.JWT_SECRETO || '').trim();
  if (valor) {
    if (valor.length < 32) throw new Error('JWT_SECRETO debe tener al menos 32 caracteres (ver backend/.env.example)');
    return valor;
  }
  if (entorno.NODE_ENV === 'production') {
    throw new Error('Falta la variable de entorno JWT_SECRETO (al menos 32 caracteres)');
  }
  console.warn('JWT_SECRETO no está definido: se usa uno temporal y los tokens de acceso se invalidan al reiniciar (la app los renueva sola).');
  return randomBytes(32).toString('base64url');
}

export function crearJwt(entorno = process.env) {
  const clave = new TextEncoder().encode(secretoJwt(entorno));

  return {
    vigenciaSegundos: VIGENCIA_SEGUNDOS,

    async emitir(dispositivoId) {
      return new SignJWT({})
        .setProtectedHeader({ alg: 'HS256', typ: TIPO })
        .setIssuer(EMISOR)
        .setAudience(AUDIENCIA)
        .setSubject(dispositivoId)
        .setJti(randomUUID())
        .setIssuedAt()
        .setExpirationTime(`${VIGENCIA_SEGUNDOS}s`)
        .sign(clave);
    },

    async verificar(token) {
      let carga;
      try {
        ({ payload: carga } = await jwtVerify(token, clave, {
          algorithms: ['HS256'],
          issuer: EMISOR,
          audience: AUDIENCIA,
          typ: TIPO,
          requiredClaims: ['sub', 'exp', 'jti'],
          clockTolerance: 5,
        }));
      } catch (error) {
        if (error instanceof errors.JWTExpired) throw new ErrorToken('token_expirado', 'la sesión expiró');
        throw new ErrorToken('token_invalido', 'sesión no válida');
      }
      if (typeof carga.sub !== 'string' || !UUID.test(carga.sub)) {
        throw new ErrorToken('token_invalido', 'sesión no válida');
      }
      return { dispositivoId: carga.sub, jti: carga.jti };
    },
  };
}
