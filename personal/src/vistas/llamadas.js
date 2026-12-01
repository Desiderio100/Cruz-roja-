import { layout } from './layout.js';

export function paginaLlamadas({ usuario, token }) {
  const cuerpo = `<main class="pagina">
  <div id="sin-llamada" hidden>
    <div class="titulo-fila">
      <h1 class="titulo">Llamadas</h1>
      <a class="boton" href="/Fichas/Nueva">Nueva ficha</a>
    </div>

    <p class="aviso-entrantes" id="entrantes-aviso" role="alert"></p>
  </div>

  <div id="con-llamada" hidden>
    <h1 class="titulo" id="titulo-llamada">Llamada en curso</h1>

    <dl class="franja" id="franja"></dl>

    <div class="rejilla">
      <section class="panel" aria-labelledby="titulo-ficha">
        <div class="panel-cabecera">
          <h2 id="titulo-ficha">Ficha de emergencia</h2>
        </div>
        <form class="panel-cuerpo" id="ficha" novalidate></form>
      </section>

      <div class="columna">
        <section class="panel" aria-labelledby="titulo-voz">
          <div class="panel-cabecera">
            <h2 id="titulo-voz">Voz y cámara</h2>
            <p id="voz-estado" role="status">Sin llamada.</p>
          </div>
          <div class="panel-cuerpo">
            <div class="video-caja">
              <video id="video-persona" autoplay playsinline muted hidden></video>
              <p id="video-vacio">Sin video.</p>
            </div>
            <p class="estado-camara" id="camara-estado" role="status"></p>
            <div class="voz-botones">
              <button type="button" class="boton" id="voz-sonido" hidden>Activar sonido</button>
              <button type="button" class="boton" id="voz-microfono">Silenciar micrófono</button>
              <button type="button" class="boton boton-primario" id="voz-camara" disabled>Pedir cámara</button>
            </div>
            <div id="voz-audio" hidden></div>
          </div>
        </section>

        <section class="panel" aria-labelledby="titulo-mapa">
          <div class="panel-cabecera">
            <h2 id="titulo-mapa">Ubicación de la persona</h2>
          </div>
          <div class="panel-cuerpo">
            <dl class="datos" id="datos-ubicacion"></dl>
            <a class="enlace-mapa" id="enlace-mapa" href="#" target="_blank" rel="noopener" hidden>Abrir en el mapa</a>
          </div>
        </section>

        <section class="panel" aria-labelledby="titulo-transcripcion">
          <div class="panel-cabecera">
            <h2 id="titulo-transcripcion">Transcripción</h2>
          </div>
          <div class="panel-cuerpo">
            <ol class="transcripcion" id="transcripcion" role="log" aria-live="polite"></ol>
          </div>
        </section>
      </div>
    </div>
  </div>

  <div class="bloque-pestanas">
    <div class="pestanas" role="tablist" aria-label="Llamadas">
      <button type="button" class="pestana" role="tab" id="pestana-entrantes" aria-selected="true" aria-controls="panel-entrantes">Entrantes<span class="contador-pestana" id="contador-entrantes" hidden></span></button>
      <button type="button" class="pestana" role="tab" id="pestana-historial" aria-selected="false" aria-controls="panel-historial" tabindex="-1">Historial</button>
      <button type="button" class="pestana" role="tab" id="pestana-fichas" aria-selected="false" aria-controls="panel-fichas" tabindex="-1">Fichas</button>
    </div>
    <section class="panel" role="tabpanel" id="panel-entrantes" aria-labelledby="pestana-entrantes">
      <div id="llamadas-entrantes"></div>
    </section>
    <section class="panel" role="tabpanel" id="panel-historial" aria-labelledby="pestana-historial" hidden>
      <div id="llamadas-historial"></div>
    </section>
    <section class="panel" role="tabpanel" id="panel-fichas" aria-labelledby="pestana-fichas" hidden>
      <div id="llamadas-fichas"></div>
    </section>
  </div>
</main>

<footer class="acciones" id="acciones" hidden>
  <div class="acciones-contenido">
    <p class="estado-guardado" id="estado-guardado" role="status">Sin cambios por guardar.</p>
    <a class="boton" id="devolver" href="#">Devolver llamada</a>
    <button type="button" class="boton" id="finalizar">Finalizar llamada</button>
    <button type="submit" class="boton boton-primario" form="ficha">Guardar ficha</button>
  </div>
</footer>

<dialog id="dialogo-finalizar" aria-labelledby="dialogo-finalizar-titulo">
  <form method="dialog">
    <div class="dialogo-cuerpo">
      <h2 id="dialogo-finalizar-titulo">Finalizar llamada</h2>
      <p id="dialogo-finalizar-aviso"></p>
    </div>
    <div class="dialogo-pie">
      <button type="submit" class="boton" value="cancelar">Seguir en la llamada</button>
      <button type="submit" class="boton boton-primario" value="finalizar">Finalizar llamada</button>
    </div>
  </form>
</dialog>`;
  return layout({ titulo: 'Llamadas', token, cuerpo, scripts: ['/js/livekit-client.umd.js', '/js/voz.js', '/js/llamadas.js'] });
}
