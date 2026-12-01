// HU11 · Delegación según mi ubicación: tarjeta "Tu delegación" de la pantalla Centro más cercano.

import SwiftUI

/// La delegación que te corresponde por tu ubicación, su línea de urgencias 24 h y, si los hay,
/// su horario y el teléfono de la unidad.
/// Cambia sola cuando te mueves a otra zona y sin internet usa el directorio guardado en el teléfono.
struct TarjetaDelegacion: View {
    @Environment(DirectorioDelegaciones.self) private var directorio
    @Environment(Ubicacion.self) private var ubicacion
    @Environment(Internet.self) private var internet
    @Environment(\.openURL) private var abrirURL
    /// Número que espera confirmación para marcarse (solo en Debug).
    @State private var porMarcar: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(ubicacion.coordenada == nil && directorio.actual != nil ? "ÚLTIMA DELEGACIÓN CONOCIDA" : "TU DELEGACIÓN")
                .font(.caption.bold())
                .foregroundStyle(Color.rojoCruzRoja)

            if let delegacion = directorio.actual {
                if let anterior = directorio.anterior {
                    Label("Cambiaste de zona. Antes te correspondía \(anterior.nombre).",
                          systemImage: "arrow.triangle.swap")
                        .font(.footnote.bold())
                        .foregroundStyle(Color.rojoCruzRoja)
                }

                Text(delegacion.nombre).font(.title3.bold())
                Label(delegacion.direccion ?? delegacion.estado, systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let referencia = delegacion.referencia {
                    Label(referencia, systemImage: "signpost.right.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if let horario = delegacion.horario {
                    Label(horario, systemImage: "clock")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Label("Urgencias 24 h", systemImage: "phone.fill")
                        .font(.subheadline)
                    Spacer()
                    Text(delegacion.telefonoParaMostrar)
                        .font(.title3.bold())
                        .monospacedDigit()
                        .foregroundStyle(Color.rojoCruzRoja)
                }
                .accessibilityElement(children: .combine)

                Button {
                    llamar(delegacion.telefonoLocal)
                } label: {
                    Label("Llamar a mi delegación", systemImage: "phone.fill")
                }
                .buttonStyle(BotonRojo())

                if let unidad = delegacion.telefonoUnidadLocal {
                    Button {
                        llamar(unidad)
                    } label: {
                        Label("Unidad · \(Telefono.paraMostrar(unidad))", systemImage: "phone")
                            .monospacedDigit()
                    }
                    .font(.subheadline)
                    .foregroundStyle(Color.rojoCruzRoja)
                    .accessibilityHint("Llama a la unidad en su horario de atención")
                }
            } else {
                Text("Aún no sabemos tu zona").font(.headline)
                Text("Activa tu ubicación para saber a qué delegación llamar.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Label(textoDirectorio, systemImage: internet.hayConexion ? "checkmark.icloud" : "iphone")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .tarjeta()
        .alert("¿Llamar de verdad?",
               isPresented: Binding(get: { porMarcar != nil }, set: { if !$0 { porMarcar = nil } })) {
            Button("Llamar", role: .destructive) {
                if let porMarcar { abrirURL(Telefono.url(porMarcar)) }
            }
            Button("Cancelar", role: .cancel) { }
        } message: {
            Text("Esta es una versión de desarrollo. El \(Telefono.paraMostrar(porMarcar ?? "")) es una línea REAL de Cruz Roja: no la marques para probar. (En la versión publicada no se pregunta.)")
        }
    }

    /// De dónde salen los datos: del servidor o del directorio guardado en el teléfono.
    private var textoDirectorio: String {
        guard let fecha = directorio.confirmadoEn else {
            return internet.hayConexion ? "Descargando el directorio de delegaciones…"
                                        : "Sin internet: usando el directorio que trae la app."
        }
        let cuando = fecha.formatted(.relative(presentation: .named).locale(Locale(identifier: "es_MX")))
        return internet.hayConexion
            ? "Directorio de \(directorio.delegaciones.count) delegaciones, actualizado \(cuando)."
            : "Sin internet: usando el directorio guardado en el teléfono (actualizado \(cuando))."
    }

    private func llamar(_ numero: String) {
        if Configuracion.confirmarAntesDeMarcar {
            porMarcar = numero
        } else {
            abrirURL(Telefono.url(numero))
        }
    }
}

#Preview {
    TarjetaDelegacion()
        .padding()
        .environment(DirectorioDelegaciones())
        .environment(Ubicacion())
        .environment(Internet())
}
