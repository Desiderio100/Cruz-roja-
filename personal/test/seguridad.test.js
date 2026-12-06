import { describe, test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import express from 'express';
import { middlewareSesion, prepararSesion, validarCsrf } from '../src/sesion.js';
import { rutasAcceso } from '../src/rutas/acceso.js';
import { auditar } from '../src/auditoria.js';

const MATRICULA = 'A'.repeat(25);

describe('Sitio del personal: sesión y auditoría', () => {
  let servidor, url;
  const registros = [];
  const repositorio = {
    async acceso(huella) {
      if (huella.length === 64 && huellaOk) return { estado: 'ok', personalId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', rol: 'operador', delegacionId: 1, delegacion: 'Monterrey', permisoContenido: false };
      return { estado: 'incorrecta' };
    },
  };
  let huellaOk = true;

  before(async () => {
    const app = express();
    app.use(express.urlencoded({ extended: false, limit: '4kb' }));
    app.use(middlewareSesion());
    app.use(prepararSesion);
    app.use(validarCsrf);
    app.use(auditar({ escribir: (r) => registros.push(r) }));
    app.use(rutasAcceso(repositorio, { maximoIntentos: 5, bloqueoMinutos: 3 }));
    app.get('/Fichas/:id', (req, res) => res.send('ficha'));
    app.get('/Llamadas/Actual', (req, res) => res.json({}));
    app.get('/token', (req, res) => res.send(req.session.csrf));
    servidor = await new Promise((listo) => { const s = app.listen(0, '127.0.0.1', () => listo(s)); });
    url = `http://127.0.0.1:${servidor.address().port}`;
  });
  after(() => new Promise((listo) => servidor.close(listo)));

  function cookies(respuesta, previas = '') {
    const mapa = new Map(previas.split('; ').filter(Boolean).map((c) => [c.split('=')[0], c]));
    for (const c of respuesta.headers.getSetCookie()) {
      const par = c.split(';')[0];
      mapa.set(par.split('=')[0], par);
    }
    return [...mapa.values()].join('; ');
  }

  async function iniciar() {
    const pagina = await fetch(`${url}/Acceso`);
    const jar = cookies(pagina);
    const token = /name="_token" value="([^"]+)"/.exec(await pagina.text())[1];
    const respuesta = await fetch(`${url}/Acceso`, {
      method: 'POST',
      redirect: 'manual',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded', Cookie: jar },
      body: new URLSearchParams({ matricula: MATRICULA, _token: token }),
    });
    return { respuesta, jar: cookies(respuesta, jar) };
  }

  test('la cookie de sesión es HttpOnly y SameSite=Strict', async () => {
    const pagina = await fetch(`${url}/Acceso`);
    const crudas = pagina.headers.getSetCookie().join('\n');
    assert.match(crudas, /cruzroja\.sesion=/);
    assert.match(crudas, /httponly/i);
    assert.match(crudas, /samesite=strict/i);
  });

  test('entrar bien y mal queda registrado sin datos personales', async () => {
    registros.length = 0;
    huellaOk = false;
    const mala = await iniciar();
    assert.equal(mala.respuesta.status, 200);
    huellaOk = true;
    const buena = await iniciar();
    assert.equal(buena.respuesta.status, 302);
    assert.deepEqual(registros.map((r) => r.evento), ['acceso_fallido', 'acceso_correcto']);
    assert.equal(registros[1].usuario, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    assert.equal(registros[1].rol, 'operador');
    assert.equal(registros[0].usuario, null);
    assert.ok(!JSON.stringify(registros).includes(MATRICULA));
  });

  test('consultar una ficha queda en la bitácora; sin sesión no se registra', async () => {
    const { jar } = await iniciar();
    registros.length = 0;
    await fetch(`${url}/Fichas/abc`);
    assert.equal(registros.length, 0);
    await fetch(`${url}/Fichas/abc`, { headers: { Cookie: jar } });
    assert.equal(registros.length, 1);
    assert.deepEqual([registros[0].evento, registros[0].ruta, registros[0].metodo, registros[0].estado], ['consulta', '/Fichas/abc', 'GET', 200]);
  });

  test('el sondeo de la llamada actual se registra una vez, no en cada consulta', async () => {
    const { jar } = await iniciar();
    registros.length = 0;
    for (let i = 0; i < 5; i++) await fetch(`${url}/Llamadas/Actual`, { headers: { Cookie: jar } });
    assert.equal(registros.filter((r) => r.ruta === '/Llamadas/Actual').length, 1);
  });

  test('un POST sin el token anti falsificación se rechaza', async () => {
    const respuesta = await fetch(`${url}/Acceso`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ matricula: MATRICULA }),
    });
    assert.equal(respuesta.status, 400);
  });

  test('salir cierra la sesión y queda registrado', async () => {
    const { jar } = await iniciar();
    registros.length = 0;
    const token = await (await fetch(`${url}/token`, { headers: { Cookie: jar } })).text();
    const respuesta = await fetch(`${url}/Acceso/Salir`, {
      method: 'POST',
      redirect: 'manual',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded', Cookie: jar },
      body: new URLSearchParams({ _token: token }),
    });
    assert.equal(respuesta.status, 302);
    assert.equal(registros.at(-1).evento, 'salida');
    assert.equal(registros.at(-1).usuario, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    const despues = await fetch(`${url}/Fichas/abc`, { headers: { Cookie: cookies(respuesta, jar) } });
    assert.equal(despues.status, 200);
    assert.equal(registros.filter((r) => r.ruta === '/Fichas/abc').length, 0);
  });
});
