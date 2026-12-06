const intervaloLlamada = 1000;
const intervaloHistorial = 10000;

const camposDeLaFicha = [
  { clave: "nombre", etiqueta: "Nombre", tipo: "text", autocompletar: "off", sinCorrector: true },
  {
    clave: "celular",
    etiqueta: "Celular",
    tipo: "tel",
    autocompletar: "off",
    ancho: "medio",
    sinCorrector: true,
    validar: (valor) => {
      const digitos = valor.replace(/[\s-]/g, "").replace(/^\+/, "");
      if (valor !== "" && !/^\d{10,15}$/.test(digitos)) return "Celular no válido";
      return "";
    }
  },
  { clave: "motivo", etiqueta: "Motivo de la emergencia", tipo: "textarea" },
  {
    clave: "lesionados",
    etiqueta: "Número de lesionados",
    tipo: "text",
    modoNumerico: true,
    ancho: "corto",
    sinCorrector: true,
    validar: (valor) => (valor !== "" && !/^\d{1,5}$/.test(valor) ? "Solo dígitos" : "")
  },
  { clave: "lesionPrincipal", etiqueta: "Lesión principal", tipo: "text" },
  { clave: "lugar", etiqueta: "Lugar", tipo: "text" },
  { clave: "ubicacion", etiqueta: "Ubicación", tipo: "text", sinCorrector: true },
  { clave: "comentarios", etiqueta: "Comentarios", tipo: "textarea" }
];

const el = (id) => document.getElementById(id);
const tituloOriginal = document.title;

let contextoAudio = null;
let intervaloTimbre = null;
let hayEntrantes = false;
let entrantesActuales = [];
let historialActual = [];
let fichasActuales = [];
let huellaFichas = "";

let actual = null;
let ultimaLinea = 0;
let sinGuardar = false;
let celularCrudo = "";
const tocados = new Set();

function token() {
  return document.querySelector('meta[name="token"]').content;
}

function crear(etiqueta, atributos, ...hijos) {
  const nodo = document.createElement(etiqueta);
  for (const [nombre, valor] of Object.entries(atributos || {})) {
    if (valor === true) nodo.setAttribute(nombre, "");
    else if (valor !== false && valor != null) nodo.setAttribute(nombre, valor);
  }
  for (const hijo of hijos) nodo.append(hijo);
  return nodo;
}

async function pedir(url, cuerpo) {
  const opciones = { headers: { "X-Requested-With": "fetch", RequestVerificationToken: token() } };
  if (cuerpo !== undefined) {
    opciones.method = "POST";
    opciones.headers["Content-Type"] = "application/json";
    opciones.body = JSON.stringify(cuerpo);
  }
  const respuesta = await fetch(url, opciones);
  if (respuesta.status === 401 || respuesta.status === 403) {
    location.href = "/Acceso";
    throw new Error("sesion");
  }
  const datos = await respuesta.json().catch(() => ({}));
  return { ok: respuesta.ok, datos };
}

function formatearTelefono(telefono) {
  const digitos = (telefono || "").replace(/\D/g, "");
  if (digitos.length < 10) return telefono || "";
  const diez = digitos.slice(-10);
  return `${diez.slice(0, 2)} ${diez.slice(2, 6)} ${diez.slice(6)}`;
}

function formatearDuracion(milisegundos) {
  const total = Math.max(0, Math.floor(milisegundos / 1000));
  const minutos = String(Math.floor(total / 60)).padStart(2, "0");
  const segundos = String(total % 60).padStart(2, "0");
  return `${minutos}:${segundos}`;
}

function prepararAudio() {
  try {
    contextoAudio = contextoAudio || new AudioContext();
    if (contextoAudio.state === "suspended") contextoAudio.resume();
  } catch (error) {
    contextoAudio = null;
  }
}

function sonarTimbre() {
  if (!contextoAudio || contextoAudio.state !== "running") return;
  for (const retraso of [0, 0.25]) {
    const oscilador = contextoAudio.createOscillator();
    const volumen = contextoAudio.createGain();
    oscilador.frequency.value = 880;
    volumen.gain.value = 0.12;
    oscilador.connect(volumen);
    volumen.connect(contextoAudio.destination);
    const inicio = contextoAudio.currentTime + retraso;
    oscilador.start(inicio);
    oscilador.stop(inicio + 0.15);
  }
}

function actualizarTimbre(hay) {
  if (hay === hayEntrantes) return;
  hayEntrantes = hay;
  if (hay) {
    document.title = "Llamada entrante | " + tituloOriginal;
    sonarTimbre();
    intervaloTimbre = setInterval(sonarTimbre, 2000);
  } else {
    document.title = tituloOriginal;
    clearInterval(intervaloTimbre);
    intervaloTimbre = null;
  }
}

function mostrar(vista) {
  el("sin-llamada").hidden = vista !== "sin";
  el("con-llamada").hidden = vista !== "con";
  el("acciones").hidden = vista !== "con";
}

function escribirEstado(texto) {
  el("estado-guardado").textContent = texto;
}

function dato(nombre) {
  return document.querySelector(`#franja [data-clave="${nombre}"]`);
}

function pintarFranja(datos) {
  const franja = el("franja");
  if (!franja.children.length) {
    for (const nombre of ["Estado", "Duración", "Delegación", "Canal", "Número"]) {
      franja.append(crear("div", {}, crear("dt", {}, nombre), crear("dd", { "data-clave": nombre })));
    }
  }
  dato("Delegación").textContent = datos.delegacion;
  dato("Canal").textContent = datos.canal === "internet" ? "Internet" : "Telefónico";
  dato("Número").textContent = datos.telefono
    ? `${formatearTelefono(datos.telefono)}${datos.telefonoVerificado ? ", verificado" : ", sin verificar"}`
    : "Sin número";
  dato("Estado").textContent = actual && actual.terminada ? "Terminada" : "En curso";
  actualizarDuracion();
}

function actualizarDuracion() {
  if (!actual) return;
  const fin = actual.terminada ? actual.fin : Date.now();
  dato("Duración").textContent = formatearDuracion(fin - actual.inicio.getTime());
}

function valorMostrado(clave, valor) {
  if (valor == null) return "";
  return clave === "celular" ? formatearTelefono(valor) : valor;
}

function crearCampo(definicion) {
  const id = `campo-${definicion.clave}`;
  const idError = `error-${definicion.clave}`;

  const entrada =
    definicion.tipo === "textarea"
      ? crear("textarea", { id, name: definicion.clave, rows: 2 })
      : crear("input", {
          id,
          name: definicion.clave,
          type: definicion.tipo,
          inputmode: definicion.modoNumerico ? "numeric" : null,
          autocomplete: definicion.autocompletar || "off"
        });
  if (definicion.sinCorrector) entrada.setAttribute("spellcheck", "false");
  entrada.setAttribute("aria-describedby", idError);

  const etiqueta = crear("span", { class: "origen origen-ia", id: `ia-${definicion.clave}`, hidden: true }, "IA");
  const error = crear("p", { class: "campo-error", id: idError });

  entrada.addEventListener("input", () => {
    tocados.add(definicion.clave);
    etiqueta.hidden = true;
    error.textContent = "";
    entrada.removeAttribute("aria-invalid");
    sinGuardar = true;
    escribirEstado(actual && actual.terminada ? "La llamada terminó." : "Hay cambios sin guardar.");
  });

  const clase = definicion.ancho ? `campo campo-${definicion.ancho}` : "campo";
  return crear(
    "div",
    { class: clase },
    crear("div", { class: "campo-cabecera" }, crear("label", { for: id }, definicion.etiqueta), etiqueta),
    entrada,
    error
  );
}

function pintarFicha(datos) {
  const formulario = el("ficha");
  if (!formulario.children.length) formulario.replaceChildren(...camposDeLaFicha.map(crearCampo));
  celularCrudo = datos.ficha.celular || "";
  for (const definicion of camposDeLaFicha) {
    const entrada = formulario.elements[definicion.clave];
    if (!tocados.has(definicion.clave)) {
      const nuevo = valorMostrado(definicion.clave, datos.ficha[definicion.clave]);
      if (entrada.value !== nuevo) entrada.value = nuevo;
    }
    el(`ia-${definicion.clave}`).hidden = tocados.has(definicion.clave) || !(datos.ia || []).includes(definicion.clave);
  }
}

function bloqueDatos(titulo, filas) {
  const lista = crear("dl", { class: "lista-datos" });
  for (const [nombre, valor] of filas) lista.append(crear("dt", {}, nombre), crear("dd", {}, valor));
  return crear(
    "section",
    { class: "panel" },
    crear("div", { class: "panel-cabecera" }, crear("h2", {}, titulo)),
    crear("div", { class: "panel-cuerpo" }, lista)
  );
}

function pintarMedicos(medicos) {
  const m = medicos || {};
  const bloques = [];
  if (m.contactoNombre || m.contactoTelefono) {
    const filas = [];
    if (m.contactoNombre) filas.push(["Nombre", m.contactoNombre]);
    if (m.contactoParentesco) filas.push(["Parentesco", m.contactoParentesco]);
    if (m.contactoTelefono) filas.push(["Teléfono", formatearTelefono(m.contactoTelefono)]);
    bloques.push(bloqueDatos("Contacto de emergencia", filas));
  }
  const datosMedicos = [];
  if (m.tipoSangre) datosMedicos.push(["Tipo de sangre", m.tipoSangre]);
  if (m.alergias) datosMedicos.push(["Alergias", m.alergias]);
  if (datosMedicos.length) bloques.push(bloqueDatos("Datos médicos", datosMedicos));
  const contenedor = el("datos-medicos");
  contenedor.replaceChildren(...bloques);
  contenedor.hidden = bloques.length === 0;
}

function construirLlamada(datos) {
  limpiarEntrantes();
  actual = { id: datos.id, inicio: new Date(datos.inicio), terminada: false, fin: 0 };
  ultimaLinea = 0;
  sinGuardar = false;
  tocados.clear();
  el("ficha").replaceChildren();
  el("datos-medicos").replaceChildren();
  el("transcripcion").replaceChildren();
  el("titulo-llamada").textContent = "Llamada en curso";
  escribirEstado("Sin cambios por guardar.");
  mostrar("con");
  actualizarLlamada(datos);
  window.voz.conectar(datos.id);
}

function actualizarLlamada(datos) {
  pintarFranja(datos);
  pintarFicha(datos);
  pintarMedicos(datos.medicos);
}

function marcarTerminada() {
  actual.terminada = true;
  actual.fin = Date.now();
  window.voz.desconectar("La persona terminó la llamada.");
  dato("Estado").textContent = "Terminada";
  actualizarDuracion();
  el("titulo-llamada").textContent = "Llamada terminada";
  escribirEstado(
    sinGuardar
      ? "La persona terminó la llamada."
      : "La persona terminó la llamada."
  );
}

function procesarActual(datos) {
  if (actual && !actual.terminada) {
    if (datos.hay && datos.id === actual.id) {
      actualizarLlamada(datos);
      return;
    }
    marcarTerminada();
  }
  if (actual) return;
  if (datos.hay) construirLlamada(datos);
  else mostrar("sin");
}

function quitarParcial() {
  const nodo = el("transcripcion").querySelector("li.parcial");
  if (nodo) nodo.remove();
}

function pintarParcial(texto) {
  const lista = el("transcripcion");
  quitarParcial();
  const limpio = texto.trim();
  if (!limpio) return;
  const alFinal = lista.scrollHeight - lista.scrollTop - lista.clientHeight < 40;
  lista.append(
    crear("li", { class: "parcial" }, crear("time", {}, ""), crear("div", {}, crear("strong", {}, "Solicitante"), limpio))
  );
  if (alFinal) lista.scrollTop = lista.scrollHeight;
}

document.addEventListener("voz-parcial", (evento) => {
  if (!actual || actual.terminada || evento.detail.llamada !== actual.id) return;
  pintarParcial(evento.detail.texto);
});

async function traerTranscripcion() {
  if (!actual) return;
  const id = actual.id;
  const { ok, datos } = await pedir(`/Llamadas/Transcripcion?llamada=${encodeURIComponent(id)}&desde=${ultimaLinea}`);
  if (!ok || !actual || actual.id !== id || !datos.length) return;
  const lista = el("transcripcion");
  const alFinal = lista.scrollHeight - lista.scrollTop - lista.clientHeight < 40;
  quitarParcial();
  for (const linea of datos) {
    ultimaLinea = Math.max(ultimaLinea, linea.id);
    const minutos = String(Math.floor(linea.momento / 60)).padStart(2, "0");
    const segundos = String(linea.momento % 60).padStart(2, "0");
    lista.append(
      crear(
        "li",
        {},
        crear("time", {}, `${minutos}:${segundos}`),
        crear("div", {}, crear("strong", {}, linea.hablante === "operador" ? "Operador" : "Solicitante"), linea.texto)
      )
    );
  }
  if (alFinal) lista.scrollTop = lista.scrollHeight;
}

function pintarEntrantes(entrantes) {
  const seFueAlguna = entrantesActuales.some((anterior) => !entrantes.some((nueva) => nueva.id === anterior.id));
  const llegoNueva = entrantes.some((nueva) => !entrantesActuales.some((anterior) => anterior.id === nueva.id));
  entrantesActuales = entrantes;
  actualizarTimbre(entrantes.length > 0);
  if (llegoNueva) seleccionarPestana("entrantes");
  pintarLlamadas();
  if (seFueAlguna) cargarHistorial();
}

function limpiarEntrantes() {
  entrantesActuales = [];
  actualizarTimbre(false);
  pintarLlamadas();
}

function filaDeEntrante(entrante, indice) {
  const boton = crear("button", { type: "button", class: indice === 0 ? "boton boton-primario" : "boton" }, "Contestar");
  boton.addEventListener("click", () => contestar(entrante.id, boton));
  return crear(
    "tr",
    { class: "fila-suena" },
    crear(
      "td",
      {},
      crear("span", { class: "punto-suena", "aria-hidden": "true" }),
      crear("strong", {}, entrante.nombre || "Sin nombre")
    ),
    crear("td", { class: "numero" }, entrante.telefono ? formatearTelefono(entrante.telefono) : "Sin número"),
    crear("td", { class: "numero estado-suena" }, `Suena ${formatearDuracion(entrante.segundos * 1000)}`),
    crear("td", { class: "accion" }, boton)
  );
}

function filaDeHistorial(llamada) {
  return crear(
    "tr",
    {},
    crear("td", {}, llamada.nombre || "Sin nombre"),
    crear("td", { class: "numero" }, llamada.telefono ? formatearTelefono(llamada.telefono) : "Sin número"),
    crear(
      "td",
      {},
      crear("span", { class: llamada.resultado === "perdida" ? "resultado-perdida" : "resultado-contestada" }, llamada.resultado === "perdida" ? "Perdida" : "Contestada"),
      crear("span", { class: "hora-llamada" }, llamada.cuando)
    )
  );
}

function filaDeFicha(ficha) {
  const enlace = crear("a", { class: "enlace-ficha", href: `/Fichas/${encodeURIComponent(ficha.id)}` }, ficha.nombre || "Sin nombre");
  if (!ficha.nombre) enlace.classList.add("sin-dato");
  const abrir = (evento) => {
    evento.preventDefault();
    if (actual) window.open(enlace.href, "_blank", "noopener");
    else location.href = enlace.href;
  };
  enlace.addEventListener("click", abrir);
  const fila = crear(
    "tr",
    { class: "fila-ficha" },
    crear("td", { class: "numero" }, ficha.cuando),
    crear("td", { class: "celda-corta" }, enlace),
    crear("td", { class: "numero" }, ficha.celular ? formatearTelefono(ficha.celular) : crear("span", { class: "sin-dato" }, "Sin dato")),
    crear("td", { class: "celda-corta" }, ficha.motivo || crear("span", { class: "sin-dato" }, "Sin motivo"))
  );
  fila.addEventListener("click", (evento) => {
    if (evento.target !== enlace) abrir(evento);
  });
  return fila;
}

function tablaDeFichas(filas) {
  return crear(
    "div",
    { class: "contenedor-tabla" },
    crear(
      "table",
      {},
      crear("caption", {}, "Fichas de la delegación"),
      crear("colgroup", {}, crear("col", { class: "col-fecha" }), crear("col"), crear("col", { class: "col-telefono" }), crear("col")),
      crear(
        "thead",
        {},
        crear(
          "tr",
          {},
          crear("th", { scope: "col" }, "Fecha"),
          crear("th", { scope: "col" }, "Nombre"),
          crear("th", { scope: "col" }, "Celular"),
          crear("th", { scope: "col" }, "Motivo")
        )
      ),
      crear("tbody", {}, ...filas)
    )
  );
}

function tablaDeLlamadas(descripcion, conAccion, filas) {
  const columnas = [crear("col"), crear("col", { class: "col-telefono" }), crear("col", { class: "col-estado-llamada" })];
  const encabezados = [
    crear("th", { scope: "col" }, "Persona"),
    crear("th", { scope: "col" }, "Teléfono"),
    crear("th", { scope: "col" }, "Estado")
  ];
  if (conAccion) {
    columnas.push(crear("col", { class: "col-accion" }));
    encabezados.push(crear("th", { scope: "col", class: "accion" }, crear("span", { class: "solo-lectores" }, "Acción")));
  }
  return crear(
    "div",
    { class: "contenedor-tabla" },
    crear(
      "table",
      {},
      crear("caption", {}, descripcion),
      crear("colgroup", {}, ...columnas),
      crear("thead", {}, crear("tr", {}, ...encabezados)),
      crear("tbody", {}, ...filas)
    )
  );
}

function pintarLlamadas() {
  const contador = el("contador-entrantes");
  contador.textContent = String(entrantesActuales.length);
  contador.hidden = entrantesActuales.length === 0;

  el("llamadas-entrantes").replaceChildren(
    entrantesActuales.length
      ? tablaDeLlamadas("Llamadas entrantes", true, entrantesActuales.map(filaDeEntrante))
      : crear("p", { class: "vacio" }, "Sin llamadas en espera.")
  );
  el("llamadas-historial").replaceChildren(
    historialActual.length
      ? tablaDeLlamadas("Historial de llamadas", false, historialActual.map(filaDeHistorial))
      : crear("p", { class: "vacio" }, "Sin llamadas.")
  );
  el("llamadas-fichas").replaceChildren(
    fichasActuales.length
      ? tablaDeFichas(fichasActuales.map(filaDeFicha))
      : crear("p", { class: "vacio" }, "Sin fichas.")
  );
}

const pestanas = ["entrantes", "historial", "fichas"];

function seleccionarPestana(nombre) {
  for (const pestana of pestanas) {
    const activa = pestana === nombre;
    const boton = el(`pestana-${pestana}`);
    boton.setAttribute("aria-selected", String(activa));
    boton.tabIndex = activa ? 0 : -1;
    el(`panel-${pestana}`).hidden = !activa;
  }
}

for (const pestana of pestanas) {
  const boton = el(`pestana-${pestana}`);
  boton.addEventListener("click", () => seleccionarPestana(pestana));
  boton.addEventListener("keydown", (evento) => {
    if (evento.key !== "ArrowRight" && evento.key !== "ArrowLeft") return;
    evento.preventDefault();
    const paso = evento.key === "ArrowRight" ? 1 : pestanas.length - 1;
    const otra = pestanas[(pestanas.indexOf(pestana) + paso) % pestanas.length];
    seleccionarPestana(otra);
    el(`pestana-${otra}`).focus();
  });
}

async function traerEntrantes() {
  if (actual) return;
  const { ok, datos } = await pedir("/Llamadas/Entrantes");
  if (!ok || actual) return;
  mostrar("sin");
  pintarEntrantes(datos);
}

async function contestar(id, boton) {
  boton.disabled = true;
  el("entrantes-aviso").textContent = "";
  try {
    const { ok, datos } = await pedir("/Llamadas/Contestar", { llamada: id });
    if (!ok) {
      el("entrantes-aviso").textContent = datos.error || "No se pudo contestar la llamada.";
      await traerEntrantes();
      return;
    }
    construirLlamada(datos);
  } catch (error) {
    if (error.message !== "sesion") {
      el("entrantes-aviso").textContent = "No se pudo contestar. Revise la conexión.";
      boton.disabled = false;
    }
  }
}

async function ciclo() {
  try {
    const { ok, datos } = await pedir("/Llamadas/Actual");
    if (ok) procesarActual(datos);
    await traerTranscripcion();
    await traerEntrantes();
  } catch (error) {
    if (error.message === "sesion") return;
  }
  setTimeout(ciclo, intervaloLlamada);
}

async function cargarHistorial() {
  try {
    const { ok, datos } = await pedir("/Llamadas/Historial");
    if (!ok) return;
    historialActual = datos;
    pintarLlamadas();
  } catch (error) {
    if (error.message === "sesion") return;
  }
}

async function cargarFichas() {
  try {
    const { ok, datos } = await pedir("/Fichas/Lista");
    if (!ok) return;
    const huella = JSON.stringify(datos);
    if (huella === huellaFichas) return;
    huellaFichas = huella;
    fichasActuales = datos;
    pintarLlamadas();
  } catch (error) {
    if (error.message === "sesion") return;
  }
}

function validarFicha(formulario) {
  let primero = null;
  for (const definicion of camposDeLaFicha) {
    if (!definicion.validar) continue;
    const entrada = formulario.elements[definicion.clave];
    const mensaje = definicion.validar(entrada.value.trim());
    mostrarErrorDeCampo(definicion.clave, mensaje);
    if (mensaje) primero = primero || entrada;
  }
  return primero;
}

function mostrarErrorDeCampo(clave, mensaje) {
  const entrada = el("ficha").elements[clave];
  el(`error-${clave}`).textContent = mensaje;
  if (mensaje) entrada.setAttribute("aria-invalid", "true");
  else entrada.removeAttribute("aria-invalid");
}

el("ficha").addEventListener("submit", async (evento) => {
  evento.preventDefault();
  if (!actual) return;
  const formulario = el("ficha");
  const invalido = validarFicha(formulario);
  if (invalido) {
    escribirEstado("Corrija los campos marcados para guardar.");
    invalido.focus();
    return;
  }
  const cuerpo = { llamada: actual.id };
  for (const definicion of camposDeLaFicha) {
    cuerpo[definicion.clave] = formulario.elements[definicion.clave].value.trim();
  }
  if (!tocados.has("celular")) cuerpo.celular = celularCrudo;

  try {
    const { ok, datos } = await pedir("/Llamadas/Guardar", cuerpo);
    if (!ok) {
      if (datos.campo) {
        mostrarErrorDeCampo(datos.campo, datos.error);
        formulario.elements[datos.campo].focus();
      }
      escribirEstado(datos.campo ? "Corrija los campos marcados para guardar." : datos.error || "No se pudo guardar la ficha.");
      return;
    }
    const hora = new Date().toLocaleTimeString("es-MX", { hour: "2-digit", minute: "2-digit", hour12: false });
    tocados.clear();
    sinGuardar = false;
    escribirEstado(`Ficha guardada a las ${hora}.`);
  } catch (error) {
    if (error.message !== "sesion") escribirEstado("No se pudo guardar la ficha. Revise la conexión.");
  }
});

el("finalizar").addEventListener("click", () => {
  el("dialogo-finalizar-aviso").textContent = sinGuardar ? "Hay cambios sin guardar. Si finaliza ahora, se perderán." : "";
  el("dialogo-finalizar").showModal();
});

el("dialogo-finalizar").addEventListener("close", async () => {
  const decision = el("dialogo-finalizar").returnValue;
  el("dialogo-finalizar").returnValue = "";
  if (decision !== "finalizar" || !actual) return;
  try {
    await window.voz.finalizar();
    const { ok, datos } = await pedir("/Llamadas/Finalizar", { llamada: actual.id });
    if (!ok) {
      escribirEstado(datos.error || "No se pudo finalizar la llamada.");
      return;
    }
    actual = null;
    sinGuardar = false;
    tocados.clear();
    el("franja").replaceChildren();
    mostrar("sin");
    cargarHistorial();
    traerEntrantes().catch(() => {});
  } catch (error) {
    if (error.message !== "sesion") escribirEstado("No se pudo finalizar la llamada. Revise la conexión.");
  }
});

window.addEventListener("beforeunload", (evento) => {
  if (sinGuardar) evento.preventDefault();
});

document.addEventListener("pointerdown", prepararAudio);
document.addEventListener("keydown", prepararAudio);

setInterval(actualizarDuracion, 1000);
setInterval(cargarHistorial, intervaloHistorial);
setInterval(cargarFichas, intervaloHistorial);
if (location.hash === "#fichas") seleccionarPestana("fichas");
cargarHistorial();
cargarFichas();
ciclo();
