import { layout } from './layout.js';
import { esc } from './util.js';
import { telefono } from '../formato.js';

const CAMPOS = [
  { clave: 'nombre', etiqueta: 'Nombre', max: 120, sinCorrector: true },
  { clave: 'celular', etiqueta: 'Celular', tipo: 'tel', ancho: 'medio', sinCorrector: true },
  { clave: 'motivo', etiqueta: 'Motivo de la emergencia', area: true, max: 500 },
  { clave: 'lesionados', etiqueta: 'Número de lesionados', modoNumerico: true, ancho: 'corto', max: 5, sinCorrector: true },
  { clave: 'lesionPrincipal', etiqueta: 'Lesión principal', max: 200 },
  { clave: 'lugar', etiqueta: 'Lugar', max: 300 },
  { clave: 'ubicacion', etiqueta: 'Ubicación', max: 300, sinCorrector: true },
  { clave: 'comentarios', etiqueta: 'Comentarios', area: true, max: 2000 },
];

function valorDe(ficha, clave) {
  if (!ficha) return '';
  const valor = ficha[clave];
  if (valor === null || valor === undefined) return '';
  return clave === 'celular' && /^[0-9]{10}$/.test(valor) ? telefono(valor) : String(valor);
}

function campo(definicion, ficha) {
  const id = `campo-${definicion.clave}`;
  const idError = `error-${definicion.clave}`;
  const valor = valorDe(ficha, definicion.clave);
  const comunes = `id="${id}" name="${definicion.clave}" aria-describedby="${idError}"${definicion.sinCorrector ? ' spellcheck="false"' : ''}${definicion.max ? ` maxlength="${definicion.max}"` : ''}`;
  const entrada = definicion.area
    ? `<textarea ${comunes} rows="2">${esc(valor)}</textarea>`
    : `<input ${comunes} type="${definicion.tipo ?? 'text'}"${definicion.modoNumerico ? ' inputmode="numeric"' : ''} autocomplete="off" value="${esc(valor)}">`;
  const clase = definicion.ancho ? `campo campo-${definicion.ancho}` : 'campo';
  return `        <div class="${clase}">
          <div class="campo-cabecera"><label for="${id}">${esc(definicion.etiqueta)}</label></div>
          ${entrada}
          <p class="campo-error" id="${idError}"></p>
        </div>`;
}

export function paginaFicha({ token, ficha, cuando }) {
  const existente = Boolean(ficha);
  const cuerpo = `<main class="pagina pagina-ficha">
  <h1 class="titulo">Ficha</h1>

  <section class="panel" aria-labelledby="titulo-ficha">
    <div class="panel-cabecera panel-cabecera-doble">
      <h2 id="titulo-ficha">Ficha de emergencia</h2>${existente ? `
      <span class="fecha-ficha">${esc(cuando)}</span>` : ''}
    </div>
    <form class="panel-cuerpo" id="ficha" novalidate data-ficha="${existente ? esc(ficha.id) : ''}">
${CAMPOS.map((c) => campo(c, ficha)).join('\n')}
    </form>
  </section>
</main>

<footer class="acciones">
  <div class="acciones-contenido">
    <p class="estado-guardado" id="estado-guardado" role="status">Sin cambios por guardar.</p>
    <a class="boton" href="/Llamadas#fichas">${existente ? 'Volver a Fichas' : 'Cancelar'}</a>
    <button type="submit" class="boton boton-primario" form="ficha">Guardar ficha</button>
  </div>
</footer>`;
  return layout({ titulo: 'Ficha', token, cuerpo, scripts: ['/js/fichas.js'] });
}
