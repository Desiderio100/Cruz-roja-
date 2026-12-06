import { randomUUID } from 'node:crypto';

export function crearBaseSimulada({ sinTablaDeTokens = false } = {}) {
  const dispositivos = new Map();
  const citas = [];
  const llamadas = new Map();
  const tokens = new Map();
  const inscripciones = [];
  const registro = [];

  const normalizar = (sql) => sql.replace(/\s+/g, ' ').trim();

  function resolver(sqlOriginal, p = []) {
    const sql = normalizar(sqlOriginal);
    registro.push({ sql, p });

    if (sinTablaDeTokens && sql.includes('refresh_token')) {
      const error = new Error("Table 'cruzroja.refresh_token' doesn't exist");
      error.code = 'ER_NO_SUCH_TABLE';
      throw error;
    }

    if (sql === 'SELECT 1') return [[{ 1: 1 }]];
    if (sql.startsWith('SELECT 1 FROM refresh_token')) return [[]];
    if (sql.startsWith('SELECT 1 FROM dispositivo WHERE id = ?')) return [dispositivos.has(p[0]) ? [{ 1: 1 }] : []];

    if (sql.startsWith('CALL dispositivo_registrar')) {
      const id = randomUUID();
      dispositivos.set(id, { telefono: p[0] ?? null });
      return [[[{ id }], {}]];
    }
    if (sql.startsWith('UPDATE dispositivo SET telefono')) {
      if (dispositivos.has(p[1])) dispositivos.get(p[1]).telefono = p[0];
      return [{ affectedRows: 1 }];
    }
    if (sql.startsWith('INSERT INTO dispositivo')) {
      if (!dispositivos.has(p[0])) dispositivos.set(p[0], { telefono: p[1] });
      return [{ affectedRows: 1 }];
    }

    if (sql.startsWith('SELECT id, nombre, precio_mxn')) {
      return [[{ id: 1, nombre: 'Pulsera', precio_mxn: 99, causa: 'Ayuda', imagen_url: null, enlace_compra: 'https://ejemplo.mx/p' }]];
    }
    if (sql.startsWith('SELECT version FROM directorio_meta')) return [[{ version: 3 }]];
    if (sql.includes('FROM delegacion WHERE activa = 1 ORDER BY nombre')) {
      return [[{ id: 2, nombre: 'Monterrey', telefono: '8100000000', latitud: 25.6, longitud: -100.3, estado: 'NL' }]];
    }
    if (sql.startsWith('CALL delegacion_mas_cercana')) return [[[{ id: 2, nombre: 'Monterrey', telefono_cecom: '8100000000', distancia_km: 1.234 }], {}]];

    if (sql.startsWith('CALL horarios_disponibles')) return [[[{ inicio: '2026-12-10T16:00:00.000Z' }], {}]];
    if (sql.startsWith('CALL citas_del_dispositivo')) {
      return [[citas.filter((c) => c.dispositivo === p[0]).map((c) => ({ id: c.id, folio: c.folio, servicio: c.servicio })), {}]];
    }
    if (sql.startsWith('CALL cita_agendar')) {
      const cita = { id: randomUUID(), folio: `CITA-${citas.length + 1}`, dispositivo: p[0], servicio: p[2] };
      citas.push(cita);
      return [[[{ id: cita.id, folio: cita.folio, servicio: cita.servicio }], {}]];
    }
    if (sql.startsWith('CALL cita_cancelar')) return [[[], {}]];
    if (sql.startsWith('CALL cita_reprogramar')) return [[[{ id: p[0] }], {}]];
    if (sql.startsWith('UPDATE cita SET alergias')) return [{ affectedRows: 1 }];

    if (sql.startsWith('INSERT INTO consentimiento')) return [{ affectedRows: 1 }];

    if (sql.startsWith('SELECT id, nombre, distancia') || sql.includes('distancia_km(')) {
      return [[{ id: 2, nombre: 'Monterrey', phone: '8100000000', distancia: 1.2 }]];
    }
    if (sql.startsWith('INSERT INTO llamada')) {
      llamadas.set(p[0], { dispositivo: p[2], estado: 'entrante' });
      return [{ affectedRows: 1 }];
    }
    if (sql.startsWith('INSERT INTO ficha')) return [{ affectedRows: 1 }];
    if (sql.startsWith('CALL llamadas_marcar_perdidas')) return [[[], {}]];
    if (sql.startsWith('SELECT id, estado FROM llamada WHERE id = ? AND dispositivo_id = ?')) {
      const l = llamadas.get(p[0]);
      return [l && l.dispositivo === p[1] ? [{ id: p[0], estado: l.estado }] : []];
    }
    if (sql.startsWith('UPDATE llamada') || sql.startsWith('UPDATE ficha')) return [{ affectedRows: 1 }];
    if (sql.startsWith('INSERT INTO transcripcion')) return [{ affectedRows: 1 }];

    if (sql.startsWith('SELECT c.id, c.titulo')) {
      return [[{ id: 1, titulo: 'RCP', descripcion: null, inicio: '2026-12-20T16:00:00.000Z', cupo: 20, duracion_min: 240, costo_mxn: 0, inscritos: 1, delegacion_id: 2, sede: 'Monterrey', direccion: 'Calle 1' }]];
    }
    if (sql.startsWith('SELECT i.id, i.folio')) return [inscripciones.filter((i) => i.dispositivo === p[0])];
    if (sql.startsWith('SELECT id, titulo, inicio, cupo, activo FROM curso')) {
      return [[{ id: 1, titulo: 'RCP', inicio: new Date('2027-01-20T16:00:00Z'), cupo: 20, activo: 1 }]];
    }
    if (sql.startsWith("SELECT COUNT(*) AS inscritos FROM inscripcion_curso")) return [[{ inscritos: 1 }]];
    if (sql.startsWith('INSERT INTO inscripcion_curso')) {
      inscripciones.push({ id: p[0], dispositivo: p[4] });
      return [{ affectedRows: 1 }];
    }
    if (sql.startsWith('SELECT folio FROM inscripcion_curso')) return [[{ folio: 'CAP-000001' }]];
    if (sql.startsWith('CALL inscripcion_cancelar')) return [[[], {}]];

    if (sql.startsWith('INSERT INTO refresh_token')) {
      tokens.set(p[3], { id: p[0], familia: p[1], dispositivo_id: p[2], usado_en: null, revocado: 0, expira_en: p[4] });
      return [{ affectedRows: 1 }];
    }
    if (sql.startsWith('SELECT id, familia, dispositivo_id, usado_en, revocado, expira_en FROM refresh_token')) {
      const t = tokens.get(p[0]);
      return [t ? [{ ...t }] : []];
    }
    if (sql.startsWith('UPDATE refresh_token SET usado_en')) {
      for (const t of tokens.values()) if (t.id === p[1]) t.usado_en = p[0];
      return [{ affectedRows: 1 }];
    }
    if (sql.startsWith('UPDATE refresh_token SET revocado = 1 WHERE familia')) {
      for (const t of tokens.values()) if (t.familia === p[0]) t.revocado = 1;
      return [{ affectedRows: 1 }];
    }
    if (sql.startsWith('SELECT familia FROM refresh_token WHERE token_hash')) {
      const t = tokens.get(p[0]);
      return [t ? [{ familia: t.familia }] : []];
    }
    if (sql.startsWith('DELETE FROM refresh_token')) {
      for (const [k, t] of tokens) if (new Date(t.expira_en) < p[0]) tokens.delete(k);
      return [{ affectedRows: 0 }];
    }

    const error = new Error(`Consulta no prevista en la base simulada: ${sql.slice(0, 80)}`);
    error.code = 'SIMULADA_NO_PREVISTA';
    throw error;
  }

  const ejecutor = {
    async query(sql, p) { return resolver(sql, p); },
    async execute(sql, p) { return resolver(sql, p); },
  };

  const pool = {
    ...ejecutor,
    async getConnection() {
      return {
        ...ejecutor,
        async beginTransaction() {},
        async commit() {},
        async rollback() {},
        release() {},
      };
    },
    async end() {},
  };

  return { pool, dispositivos, citas, llamadas, tokens, registro };
}
