const campos = [
  { clave: "celular", validar: (valor) => (valor !== "" && !/^\d{10,15}$/.test(valor.replace(/[\s-]/g, "").replace(/^\+/, "")) ? "Celular no válido" : "") },
  { clave: "lesionados", validar: (valor) => (valor !== "" && !/^\d{1,5}$/.test(valor) ? "Solo dígitos" : "") }
];
const claves = ["nombre", "celular", "motivo", "lesionados", "lesionPrincipal", "lugar", "ubicacion", "comentarios"];

const el = (id) => document.getElementById(id);
const formulario = el("ficha");
const idFicha = formulario.dataset.ficha;
let sinGuardar = false;

function token() {
  return document.querySelector('meta[name="token"]').content;
}

async function pedir(url, cuerpo) {
  const respuesta = await fetch(url, {
    method: "POST",
    headers: { "X-Requested-With": "fetch", RequestVerificationToken: token(), "Content-Type": "application/json" },
    body: JSON.stringify(cuerpo)
  });
  if (respuesta.status === 401 || respuesta.status === 403) {
    location.href = "/Acceso";
    throw new Error("sesion");
  }
  const datos = await respuesta.json().catch(() => ({}));
  return { ok: respuesta.ok, datos };
}

function escribirEstado(texto) {
  el("estado-guardado").textContent = texto;
}

function mostrarError(clave, mensaje) {
  const entrada = formulario.elements[clave];
  el(`error-${clave}`).textContent = mensaje;
  if (mensaje) entrada.setAttribute("aria-invalid", "true");
  else entrada.removeAttribute("aria-invalid");
}

formulario.addEventListener("input", (evento) => {
  mostrarError(evento.target.name, "");
  sinGuardar = true;
  escribirEstado("Hay cambios sin guardar.");
});

formulario.addEventListener("submit", async (evento) => {
  evento.preventDefault();
  let primero = null;
  for (const campo of campos) {
    const entrada = formulario.elements[campo.clave];
    const mensaje = campo.validar(entrada.value.trim());
    mostrarError(campo.clave, mensaje);
    if (mensaje) primero = primero || entrada;
  }
  if (primero) {
    escribirEstado("Corrija los campos marcados para guardar.");
    primero.focus();
    return;
  }

  const cuerpo = {};
  for (const clave of claves) cuerpo[clave] = formulario.elements[clave].value.trim();
  const nueva = idFicha === "";
  if (!nueva) cuerpo.ficha = idFicha;

  try {
    const { ok, datos } = await pedir(nueva ? "/Fichas/Crear" : "/Fichas/Guardar", cuerpo);
    if (!ok) {
      if (datos.campo && formulario.elements[datos.campo]) {
        mostrarError(datos.campo, datos.error);
        formulario.elements[datos.campo].focus();
        escribirEstado("Corrija los campos marcados para guardar.");
      } else {
        escribirEstado(datos.error === "la ficha esta vacia" ? "Escriba al menos un dato para guardar la ficha." : datos.error || "No se pudo guardar la ficha.");
      }
      return;
    }
    sinGuardar = false;
    if (nueva) {
      location.href = "/Llamadas#fichas";
      return;
    }
    const hora = new Date().toLocaleTimeString("es-MX", { hour: "2-digit", minute: "2-digit", hour12: false });
    escribirEstado(`Ficha guardada a las ${hora}.`);
  } catch (error) {
    if (error.message !== "sesion") escribirEstado("No se pudo guardar la ficha. Revise la conexión.");
  }
});

window.addEventListener("beforeunload", (evento) => {
  if (sinGuardar) evento.preventDefault();
});
