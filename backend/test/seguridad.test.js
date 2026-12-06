import { describe, test, before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import express from 'express';
import { SignJWT } from 'jose';
import { crearJwt, modoAuth } from '../src/seguridad/jwt.js';
import { crearRefresco } from '../src/seguridad/refresco.js';
import { autenticar } from '../src/seguridad/autenticacion.js';
import { avisosDeProduccion } from '../src/seguridad/arranque.js';
import { reiniciarTopes, topeDeSmsPorTelefono } from '../src/seguridad/limites.js';
import { rutasAuth } from '../src/rutas/auth.js';
import { rutasDispositivos } from '../src/rutas/dispositivos.js';
import { rutasCitas } from '../src/rutas/citas.js';
import { manejadorDeErrores } from '../src/errores.js';
import { crearBaseSimulada } from './ayudas/baseSimulada.js';

const SECRETO = 'una-clave-de-prueba-de-mas-de-32-caracteres';
const ID = '11111111-1111-4111-8111-111111111111';
const OTRO = '22222222-2222-4222-8222-222222222222';
const entorno = { JWT_SECRETO: SECRETO };

async function firmar({ secreto = SECRETO, alg = 'HS256', typ = 'at+jwt', iss = 'cruzroja-api', aud = 'cruzroja-app', sub = ID, exp = '5m' } = {}) {
  return new SignJWT({})
    .setProtectedHeader({ alg, typ })
    .setIssuer(iss).setAudience(aud).setSubject(sub).setJti('j1').setIssuedAt().setExpirationTime(exp)
    .sign(new TextEncoder().encode(secreto));
}

describe('JWT de acceso', () => {
  const jwt = crearJwt(entorno);

  test('un token emitido se verifica y devuelve el dispositivo', async () => {
    const token = await jwt.emitir(ID);
    assert.equal((await jwt.verificar(token)).dispositivoId, ID);
  });

  test('un token con la firma alterada se rechaza', async () => {
    const token = await jwt.emitir(ID);
    const partes = token.split('.');
    partes[2] = partes[2].slice(0, -2) + (partes[2].endsWith('AA') ? 'BB' : 'AA');
    await assert.rejects(jwt.verificar(partes.join('.')), { codigo: 'token_invalido' });
  });

  test('un token con otro secreto se rechaza', async () => {
    await assert.rejects(jwt.verificar(await firmar({ secreto: 'otro-secreto-distinto-de-mas-de-32-caracteres' })), { codigo: 'token_invalido' });
  });

  test('un token vencido se distingue como expirado', async () => {
    await assert.rejects(jwt.verificar(await firmar({ exp: Math.floor(Date.now() / 1000) - 3600 })), { codigo: 'token_expirado' });
  });

  test('algoritmo none, audiencia, emisor, tipo y sub incorrectos se rechazan', async () => {
    const sinFirma = `${Buffer.from('{"alg":"none","typ":"at+jwt"}').toString('base64url')}.${Buffer.from(JSON.stringify({ sub: ID, iss: 'cruzroja-api', aud: 'cruzroja-app', jti: 'j', exp: Math.floor(Date.now() / 1000) + 300 })).toString('base64url')}.`;
    await assert.rejects(jwt.verificar(sinFirma), { codigo: 'token_invalido' });
    await assert.rejects(jwt.verificar(await firmar({ aud: 'otra' })), { codigo: 'token_invalido' });
    await assert.rejects(jwt.verificar(await firmar({ iss: 'otro' })), { codigo: 'token_invalido' });
    await assert.rejects(jwt.verificar(await firmar({ typ: 'JWT' })), { codigo: 'token_invalido' });
    await assert.rejects(jwt.verificar(await firmar({ sub: 'no-es-uuid' })), { codigo: 'token_invalido' });
    await assert.rejects(jwt.verificar(await firmar({ alg: 'HS512' })), { codigo: 'token_invalido' });
    await assert.rejects(jwt.verificar('basura'), { codigo: 'token_invalido' });
  });

  test('el secreto debe tener 32 caracteres y es obligatorio en producción', () => {
    assert.throws(() => crearJwt({ JWT_SECRETO: 'corto' }), /32 caracteres/);
    assert.throws(() => crearJwt({ NODE_ENV: 'production' }), /JWT_SECRETO/);
  });

  test('AUTH_MODO solo acepta compatible o estricto', () => {
    assert.equal(modoAuth({}), 'compatible');
    assert.equal(modoAuth({ AUTH_MODO: 'ESTRICTO' }), 'estricto');
    assert.throws(() => modoAuth({ AUTH_MODO: 'abierto' }), /AUTH_MODO/);
  });
});

describe('Token de renovación', () => {
  let base, reloj, refresco;
  beforeEach(() => {
    base = crearBaseSimulada();
    reloj = Date.now();
    refresco = crearRefresco(base.pool, { ahora: () => reloj });
  });

  test('rota: entrega un token nuevo del mismo dispositivo y guarda solo la huella', async () => {
    const t1 = await refresco.emitir(ID);
    for (const clave of base.tokens.keys()) assert.notEqual(clave, t1);
    const { dispositivoId, refresh: t2 } = await refresco.rotar(t1);
    assert.equal(dispositivoId, ID);
    assert.notEqual(t1, t2);
    assert.equal((await refresco.rotar(t2)).dispositivoId, ID);
  });

  test('reutilizar un token ya gastado después de la gracia revoca toda la familia', async () => {
    const t1 = await refresco.emitir(ID);
    const { refresh: t2 } = await refresco.rotar(t1);
    reloj += 60_000;
    await assert.rejects(refresco.rotar(t1), { estado: 401 });
    await assert.rejects(refresco.rotar(t2), { estado: 401 });
  });

  test('reintentar dentro de la gracia (respuesta perdida) sigue funcionando', async () => {
    const t1 = await refresco.emitir(ID);
    await refresco.rotar(t1);
    reloj += 5_000;
    const { refresh } = await refresco.rotar(t1);
    assert.equal((await refresco.rotar(refresh)).dispositivoId, ID);
  });

  test('un token vencido, inventado o mal formado se rechaza', async () => {
    const t1 = await refresco.emitir(ID);
    reloj += 31 * 24 * 60 * 60 * 1000;
    await assert.rejects(refresco.rotar(t1), { estado: 401 });
    await assert.rejects(refresco.rotar(`rt_${'a'.repeat(43)}`), { estado: 401 });
    await assert.rejects(refresco.rotar('hola'), { estado: 401 });
    await assert.rejects(refresco.rotar(undefined), { estado: 401 });
  });

  test('revocar invalida la familia', async () => {
    const t1 = await refresco.emitir(ID);
    await refresco.revocar(t1);
    await assert.rejects(refresco.rotar(t1), { estado: 401 });
  });
});

async function levantar(montar) {
  const app = express();
  app.use(express.json());
  montar(app);
  app.use(manejadorDeErrores);
  const servidor = await new Promise((listo) => { const s = app.listen(0, '127.0.0.1', () => listo(s)); });
  return { url: `http://127.0.0.1:${servidor.address().port}`, cerrar: () => new Promise((listo) => servidor.close(listo)) };
}

async function pedir(url, ruta, { metodo = 'GET', cabeceras = {}, cuerpo } = {}) {
  const r = await fetch(url + ruta, {
    method: metodo,
    headers: { ...(cuerpo ? { 'Content-Type': 'application/json' } : {}), ...cabeceras },
    body: cuerpo ? JSON.stringify(cuerpo) : undefined,
  });
  const texto = await r.text();
  let json = null;
  try { json = JSON.parse(texto); } catch {}
  return { estado: r.status, json };
}

describe('Autenticación de las peticiones', () => {
  const jwt = crearJwt(entorno);
  const servidores = {};

  function eco(app) {
    app.get('/api/productos', (_req, res) => res.json({ publica: true }));
    app.get('/api/citas', (req, res) => res.json({ dispositivo: req.get('x-dispositivo-id') ?? null }));
    app.post('/api/llamadas', (req, res) => res.json({ deviceId: req.body.deviceId ?? null }));
    app.post('/api/cursos/:id/inscripcion', (req, res) => res.json({ dispositivo: req.get('x-dispositivo-id') ?? null }));
  }

  before(async () => {
    servidores.compatible = await levantar((app) => { app.use('/api', autenticar({ modo: 'compatible', jwt })); eco(app); });
    servidores.estricto = await levantar((app) => { app.use('/api', autenticar({ modo: 'estricto', jwt })); eco(app); });
  });
  after(async () => { await servidores.compatible.cerrar(); await servidores.estricto.cerrar(); });

  test('modo compatible: sin token pasa como antes, con el encabezado de siempre', async () => {
    const r = await pedir(servidores.compatible.url, '/api/citas', { cabeceras: { 'X-Dispositivo-Id': ID } });
    assert.deepEqual([r.estado, r.json.dispositivo], [200, ID]);
  });

  test('con token válido el dispositivo sale del token aunque no mande encabezado', async () => {
    const token = await jwt.emitir(ID);
    for (const modo of ['compatible', 'estricto']) {
      const r = await pedir(servidores[modo].url, '/api/citas', { cabeceras: { Authorization: `Bearer ${token}` } });
      assert.deepEqual([r.estado, r.json.dispositivo], [200, ID]);
    }
  });

  test('si el encabezado o el cuerpo nombran a otro dispositivo, se rechaza con 403', async () => {
    const token = await jwt.emitir(ID);
    const cabeceras = { Authorization: `Bearer ${token}` };
    let r = await pedir(servidores.compatible.url, '/api/citas', { cabeceras: { ...cabeceras, 'X-Dispositivo-Id': OTRO } });
    assert.equal(r.estado, 403);
    r = await pedir(servidores.compatible.url, '/api/llamadas', { metodo: 'POST', cabeceras, cuerpo: { deviceId: OTRO } });
    assert.equal(r.estado, 403);
    r = await pedir(servidores.compatible.url, '/api/llamadas', { metodo: 'POST', cabeceras, cuerpo: { deviceId: ID.toUpperCase() } });
    assert.equal(r.estado, 200);
  });

  test('en llamadas, el deviceId que falta en el cuerpo se toma del token', async () => {
    const token = await jwt.emitir(ID);
    const r = await pedir(servidores.estricto.url, '/api/llamadas', { metodo: 'POST', cabeceras: { Authorization: `Bearer ${token}` }, cuerpo: { latitude: 1 } });
    assert.equal(r.json.deviceId, ID);
  });

  test('un token inválido o vencido da 401 incluso en modo compatible, con su código', async () => {
    let r = await pedir(servidores.compatible.url, '/api/citas', { cabeceras: { Authorization: 'Bearer basura', 'X-Dispositivo-Id': ID } });
    assert.deepEqual([r.estado, r.json.codigo], [401, 'token_invalido']);
    const vencido = await firmar({ exp: Math.floor(Date.now() / 1000) - 3600 });
    r = await pedir(servidores.compatible.url, '/api/citas', { cabeceras: { Authorization: `Bearer ${vencido}` } });
    assert.deepEqual([r.estado, r.json.codigo], [401, 'token_expirado']);
  });

  test('modo estricto: sin token o solo con el encabezado viejo da 401', async () => {
    let r = await pedir(servidores.estricto.url, '/api/citas', { cabeceras: { 'X-Dispositivo-Id': ID } });
    assert.deepEqual([r.estado, r.json.codigo], [401, 'sin_token']);
    r = await pedir(servidores.estricto.url, '/api/citas');
    assert.equal(r.estado, 401);
  });

  test('las rutas públicas no piden token ni se rompen con uno vencido', async () => {
    assert.equal((await pedir(servidores.estricto.url, '/api/productos')).estado, 200);
    const vencido = await firmar({ exp: Math.floor(Date.now() / 1000) - 3600 });
    assert.equal((await pedir(servidores.estricto.url, '/api/productos', { cabeceras: { Authorization: `Bearer ${vencido}` } })).estado, 200);
  });

  test('inscripción a cursos: anónima se permite y en estricto ignora el encabezado de dispositivo', async () => {
    let r = await pedir(servidores.estricto.url, '/api/cursos/1/inscripcion', { metodo: 'POST', cabeceras: { 'X-Dispositivo-Id': OTRO }, cuerpo: {} });
    assert.deepEqual([r.estado, r.json.dispositivo], [200, null]);
    r = await pedir(servidores.compatible.url, '/api/cursos/1/inscripcion', { metodo: 'POST', cabeceras: { 'X-Dispositivo-Id': OTRO }, cuerpo: {} });
    assert.equal(r.json.dispositivo, OTRO);
    const token = await jwt.emitir(ID);
    r = await pedir(servidores.estricto.url, '/api/cursos/1/inscripcion', { metodo: 'POST', cabeceras: { Authorization: `Bearer ${token}` }, cuerpo: {} });
    assert.equal(r.json.dispositivo, ID);
  });
});

describe('Registro, renovación y cierre de sesión', () => {
  async function montar(modo, opciones) {
    const base = crearBaseSimulada(opciones);
    const jwt = crearJwt(entorno);
    const refresco = crearRefresco(base.pool);
    const seguridad = { modo, jwt, refresco };
    const servidor = await levantar((app) => {
      app.use('/api', autenticar({ modo, jwt }));
      app.use('/api/dispositivos', rutasDispositivos(base.pool, seguridad));
      app.use('/api/auth', rutasAuth(base.pool, seguridad));
      app.use('/api/citas', rutasCitas(base.pool));
    });
    return { base, servidor };
  }

  test('registrar entrega el id de siempre más los tokens, sin guardarlos en cache', async () => {
    const { servidor } = await montar('estricto');
    const r = await pedir(servidor.url, '/api/dispositivos', { metodo: 'POST', cuerpo: {} });
    assert.equal(r.estado, 201);
    assert.match(r.json.id, /^[0-9a-f-]{36}$/);
    assert.equal(r.json.token_type, 'Bearer');
    assert.equal(r.json.expires_in, 900);
    assert.match(r.json.refresh_token, /^rt_/);
    await servidor.cerrar();
  });

  test('flujo completo en estricto: usar, renovar, cerrar sesión', async () => {
    const { servidor } = await montar('estricto');
    const r = await pedir(servidor.url, '/api/dispositivos', { metodo: 'POST', cuerpo: {} });
    const bearer = (t) => ({ Authorization: `Bearer ${t}` });

    assert.equal((await pedir(servidor.url, '/api/citas', { cabeceras: bearer(r.json.access_token) })).estado, 200);
    assert.equal((await pedir(servidor.url, '/api/citas', { cabeceras: { 'X-Dispositivo-Id': r.json.id } })).estado, 401);

    const renovado = await pedir(servidor.url, '/api/auth/refrescar', { metodo: 'POST', cuerpo: { refresh_token: r.json.refresh_token } });
    assert.equal(renovado.estado, 200);
    assert.notEqual(renovado.json.refresh_token, r.json.refresh_token);
    assert.equal((await pedir(servidor.url, '/api/citas', { cabeceras: bearer(renovado.json.access_token) })).estado, 200);

    const salir = await pedir(servidor.url, '/api/auth/salir', { metodo: 'POST', cuerpo: { refresh_token: renovado.json.refresh_token } });
    assert.equal(salir.estado, 204);
    assert.equal((await pedir(servidor.url, '/api/auth/refrescar', { metodo: 'POST', cuerpo: { refresh_token: renovado.json.refresh_token } })).estado, 401);
    await servidor.cerrar();
  });

  test('iniciar sesión de un dispositivo ya registrado solo existe en modo compatible', async () => {
    const compatible = await montar('compatible');
    const r = await pedir(compatible.servidor.url, '/api/dispositivos', { metodo: 'POST', cuerpo: {} });
    const iniciado = await pedir(compatible.servidor.url, '/api/auth/iniciar', { metodo: 'POST', cuerpo: { deviceId: r.json.id } });
    assert.equal(iniciado.estado, 200);
    assert.equal((await pedir(compatible.servidor.url, '/api/auth/iniciar', { metodo: 'POST', cuerpo: { deviceId: OTRO } })).estado, 404);
    assert.equal((await pedir(compatible.servidor.url, '/api/auth/iniciar', { metodo: 'POST', cuerpo: { deviceId: 'x' } })).estado, 400);
    await compatible.servidor.cerrar();

    const estricto = await montar('estricto');
    const e = await pedir(estricto.servidor.url, '/api/auth/iniciar', { metodo: 'POST', cuerpo: { deviceId: ID } });
    assert.equal(e.estado, 403);
    await estricto.servidor.cerrar();
  });

  test('sin la tabla de tokens, el modo compatible registra igual y sin tokens', async () => {
    const { servidor } = await montar('compatible', { sinTablaDeTokens: true });
    const r = await pedir(servidor.url, '/api/dispositivos', { metodo: 'POST', cuerpo: {} });
    assert.equal(r.estado, 201);
    assert.ok(r.json.id);
    assert.equal(r.json.access_token, undefined);
    const renovar = await pedir(servidor.url, '/api/auth/refrescar', { metodo: 'POST', cuerpo: { refresh_token: `rt_${'a'.repeat(43)}` } });
    assert.equal(renovar.estado, 503);
    await servidor.cerrar();
  });
});

describe('Límites y avisos', () => {
  test('un teléfono no recibe más de 5 códigos por hora', () => {
    reiniciarTopes();
    const t0 = Date.now();
    for (let i = 0; i < 5; i++) topeDeSmsPorTelefono('+528112345678', { ahora: t0 + i });
    assert.throws(() => topeDeSmsPorTelefono('+528112345678', { ahora: t0 + 10 }), { estado: 429 });
    assert.doesNotThrow(() => topeDeSmsPorTelefono('+528199999999', { ahora: t0 + 10 }));
    assert.doesNotThrow(() => topeDeSmsPorTelefono('+528112345678', { ahora: t0 + 61 * 60_000 }));
    reiniciarTopes();
  });

  test('en producción avisa si queda en modo compatible, con SMS en consola o sin proxy', () => {
    assert.deepEqual(avisosDeProduccion({}), []);
    const avisos = avisosDeProduccion({ NODE_ENV: 'production' });
    assert.equal(avisos.length, 3);
    assert.deepEqual(avisosDeProduccion({ NODE_ENV: 'production', AUTH_MODO: 'estricto', SMS_MODO: 'twilio', TRUST_PROXY: '1' }), []);
  });
});
