const FORMATO_CELULAR = /^\+?[0-9]{10,15}$/;
const FORMATO_NUMERO = /^[0-9]{1,5}$/;

const LIMITES = {
  nombre: 120,
  motivo: 500,
  lesionPrincipal: 200,
  lugar: 300,
  ubicacion: 300,
  comentarios: 2000,
};

function textoOpcional(valor) {
  return typeof valor === 'string' ? valor : null;
}

export function fichaDeCuerpo(cuerpo) {
  for (const [campo, limite] of Object.entries(LIMITES)) {
    const valor = textoOpcional(cuerpo[campo]);
    if (valor !== null && valor.trim().length > limite) {
      return { fallo: { campo, error: `Escriba máximo ${limite} caracteres` } };
    }
  }

  const celular = (textoOpcional(cuerpo.celular) ?? '').replace(/ /g, '').replace(/-/g, '');
  if (celular.length > 0 && !FORMATO_CELULAR.test(celular)) {
    return { fallo: { campo: 'celular', error: 'Escriba el celular con 10 dígitos, por ejemplo 55 5501 0142' } };
  }

  const lesionados = String(cuerpo.lesionados ?? '').trim();
  if (lesionados.length > 0 && !FORMATO_NUMERO.test(lesionados)) {
    return { fallo: { campo: 'lesionados', error: 'Escriba solo dígitos, por ejemplo 2' } };
  }

  return {
    ficha: {
      nombre: textoOpcional(cuerpo.nombre),
      celular: celular.length === 0 ? null : celular,
      motivo: textoOpcional(cuerpo.motivo),
      lesionados: lesionados.length === 0 ? null : Number.parseInt(lesionados, 10),
      lesionPrincipal: textoOpcional(cuerpo.lesionPrincipal),
      lugar: textoOpcional(cuerpo.lugar),
      ubicacion: textoOpcional(cuerpo.ubicacion),
      comentarios: textoOpcional(cuerpo.comentarios),
    },
  };
}
