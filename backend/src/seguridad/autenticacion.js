const PUBLICAS = [
  ['GET', /^\/productos\/?$/i],
  ['GET', /^\/delegaciones(\/cercana)?\/?$/i],
  ['GET', /^\/cursos\/?$/i],
  ['GET', /^\/citas\/horarios\/?$/i],
  ['GET', /^\/pedidos\/condiciones\/?$/i],
  ['POST', /^\/dispositivos\/?$/i],
  ['POST', /^\/registro\/codigo\/?$/i],
  ['POST', /^\/auth\/(iniciar|refrescar|salir)\/?$/i],
];

const IDENTIDAD_OPCIONAL = [
  ['POST', /^\/cursos\/\d+\/inscripcion\/?$/i],
];

const coincide = (lista, req) => lista.some(([metodo, patron]) => metodo === req.method && patron.test(req.path));

function rechazo(res, estado, codigo, mensaje) {
  res.set('WWW-Authenticate', 'Bearer');
  return res.status(estado).json({ error: mensaje, codigo });
}

export function autenticar({ modo, jwt }) {
  let sinToken = 0;
  setInterval(() => {
    if (sinToken > 0) {
      console.warn(`Modo compatible: ${sinToken} petición(es) sin token en los últimos 10 minutos.`);
      sinToken = 0;
    }
  }, 10 * 60_000).unref();

  return async (req, res, next) => {
    if (coincide(PUBLICAS, req)) return next();

    const cabecera = req.get('authorization') ?? '';
    const bearer = /^Bearer\s+(\S+)$/i.exec(cabecera);

    if (bearer) {
      let identidad;
      try {
        identidad = await jwt.verificar(bearer[1]);
      } catch (error) {
        if (error.codigo) return rechazo(res, 401, error.codigo, error.message);
        throw error;
      }
      const sub = identidad.dispositivoId;
      const encabezado = String(req.get('x-dispositivo-id') ?? '').toLowerCase();
      if (encabezado && encabezado !== sub) return res.status(403).json({ error: 'el dispositivo no coincide con la sesión' });
      const enCuerpo = req.body && typeof req.body === 'object' ? req.body.deviceId : undefined;
      if (typeof enCuerpo === 'string' && enCuerpo.toLowerCase() !== sub) {
        return res.status(403).json({ error: 'el dispositivo no coincide con la sesión' });
      }
      req.headers['x-dispositivo-id'] = sub;
      if (/^\/llamadas(\/|$)/i.test(req.path) && req.body && typeof req.body === 'object' && enCuerpo === undefined) {
        req.body.deviceId = sub;
      }
      req.dispositivoId = sub;
      return next();
    }

    if (coincide(IDENTIDAD_OPCIONAL, req)) {
      if (modo === 'estricto') delete req.headers['x-dispositivo-id'];
      return next();
    }

    if (modo === 'estricto') return rechazo(res, 401, 'sin_token', 'falta iniciar sesión');
    sinToken += 1;
    next();
  };
}
