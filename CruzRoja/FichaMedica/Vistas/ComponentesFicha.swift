// Ficha médica digital · Piezas que se repiten en el asistente y en "Mi ficha médica".
// Usan el estilo único de la app (Comun/Estilo.swift): el rojo, .tarjeta(), .ficha(), Campo.

import PhotosUI
import SwiftUI

// MARK: - Encabezado del asistente

/// "Paso 2 de 8 · Datos médicos", la barra de avance y cuánto está completa la ficha.
struct EncabezadoAsistente: View {
    let paso: PasoFicha
    let numero: Int
    let total: Int
    let progreso: Double
    let porcentaje: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Paso \(numero) de \(total)", systemImage: paso.icono)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.rojoCruzRoja)
                Spacer()
                Text("Ficha completa al \(porcentaje) %")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            ProgressView(value: progreso)
                .tint(Color.rojoCruzRoja)
                .accessibilityLabel("Avance")
                .accessibilityValue("Paso \(numero) de \(total)")
            Text(paso.titulo)
                .font(.title2.bold())
                .padding(.top, 4)
        }
    }
}

// MARK: - Elegir opciones

/// Opciones con el estilo `.ficha()`. Tocar la elegida otra vez la quita (vuelve a "no proporcionado").
struct SelectorOpciones<Opcion: Hashable>: View {
    let opciones: [Opcion]
    @Binding var seleccion: Opcion?
    let nombre: (Opcion) -> String
    var minimo: CGFloat = 100

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minimo), spacing: 8)], spacing: 8) {
            ForEach(opciones, id: \.self) { opcion in
                let elegida = seleccion == opcion
                Button {
                    seleccion = elegida ? nil : opcion
                } label: {
                    Text(nombre(opcion))
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.horizontal, 6)
                }
                .buttonStyle(.plain)
                .ficha(seleccionada: elegida)
            }
        }
    }
}

/// Selección múltiple (sugerencias de alergias): cada opción se prende o se apaga.
struct SelectorMultiple: View {
    let opciones: [String]
    let elegidas: Set<String>
    let alternar: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
            ForEach(opciones, id: \.self) { opcion in
                let elegida = elegidas.contains(opcion)
                Button { alternar(opcion) } label: {
                    Label(opcion, systemImage: elegida ? "checkmark.circle.fill" : "plus.circle")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.horizontal, 6)
                }
                .buttonStyle(.plain)
                .ficha(seleccionada: elegida)
            }
        }
    }
}

// MARK: - "No tengo" / "No lo sé"

/// Los dos botones que distinguen "no tengo" y "no lo sé" de "no contesté".
struct RespuestaRapida: View {
    let estado: EstadoRespuesta
    let textoNinguna: String
    let marcar: (EstadoRespuesta) -> Void

    var body: some View {
        HStack(spacing: 8) {
            boton(textoNinguna, icono: "checkmark.circle", valor: .ninguna)
            boton("No lo sé", icono: "questionmark.circle", valor: .desconozco)
        }
    }

    private func boton(_ texto: String, icono: String, valor: EstadoRespuesta) -> some View {
        let elegido = estado == valor
        return Button {
            marcar(elegido ? .sinResponder : valor)
        } label: {
            Label(texto, systemImage: elegido ? "\(icono).fill" : icono)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.plain)
        .ficha(seleccionada: elegido)
    }
}

/// Una lista de textos (enfermedades, cirugías…) con "No tengo", "No lo sé" y agregar/quitar.
struct SeccionListaTexto: View {
    let titulo: String
    let icono: String
    var ayuda: String?
    let textoNinguna: String
    let ejemplo: String
    @Binding var lista: ListaRespondida<String>
    @State private var nuevo = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(titulo, systemImage: icono)
                .font(.headline)
            if let ayuda {
                Text(ayuda).font(.footnote).foregroundStyle(.secondary)
            }
            RespuestaRapida(estado: lista.estadoEfectivo, textoNinguna: textoNinguna) { lista.marcar($0) }

            ForEach(Array(lista.elementos.enumerated()), id: \.offset) { indice, elemento in
                HStack {
                    Text(elemento)
                    Spacer()
                    Button("Quitar \(elemento)", systemImage: "minus.circle.fill") { lista.quitar(en: indice) }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(Color.rojoCruzRoja)
                }
                .padding(.vertical, 4)
            }

            HStack {
                TextField(ejemplo, text: $nuevo)
                    .textInputAutocapitalization(.sentences)
                    .submitLabel(.done)
                    .onSubmit(agregar)
                Button("Agregar", systemImage: "plus.circle.fill", action: agregar)
                    .labelStyle(.iconOnly)
                    .font(.title3)
                    .foregroundStyle(Color.rojoCruzRoja)
                    .disabled(nuevo.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 50)
            .background(Color.fondoTarjeta, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        // Blanca con borde: las opciones (.ficha) son grises y sobre una tarjeta gris no se verían.
        .tarjetaConBorde()
    }

    private func agregar() {
        let texto = nuevo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !texto.isEmpty else { return }
        lista.agregar(texto)
        nuevo = ""
    }
}

// MARK: - Errores y avisos

/// Texto rojo debajo de un campo con error.
struct MensajeError: View {
    let texto: String?

    var body: some View {
        if let texto {
            Label(texto, systemImage: "exclamationmark.circle.fill")
                .font(.footnote)
                .foregroundStyle(Color.rojoCruzRoja)
                .accessibilityLabel("Error: \(texto)")
        }
    }
}

/// "Información proporcionada por ti. No está verificada clínicamente."
struct AvisoNoVerificada: View {
    var body: some View {
        Label("Información proporcionada por ti. No está verificada por personal médico.",
              systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}

// MARK: - Mostrar un dato

/// Un dato de la ficha: el valor, o "No proporcionado" / "No lo sabe" / "Ninguna", cada uno con
/// su icono y color para que no se confundan.
struct FilaDato: View {
    let titulo: String
    let dato: EstadoDato

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(titulo)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            EtiquetaEstado(dato: dato)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

struct EtiquetaEstado: View {
    let dato: EstadoDato

    var body: some View {
        switch dato {
        case .valor(let texto):
            Text(texto).fontWeight(.semibold)
        case .noProporcionado:
            Label("No proporcionado", systemImage: "minus.circle")
                .foregroundStyle(.secondary).italic()
        case .desconozco:
            Label("No lo sabe", systemImage: "questionmark.circle.fill")
                .foregroundStyle(.orange)
        case .ninguna(let texto):
            Label(texto, systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        }
    }
}

// MARK: - Foto de perfil

/// Foto redonda, o un icono si no hay.
struct FotoCircular: View {
    let datos: Data?
    var tamano: CGFloat = 72

    var body: some View {
        Group {
            if let datos, let imagen = UIImage(data: datos) {
                Image(uiImage: imagen).resizable().scaledToFill()
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .foregroundStyle(Color.rojoCruzRoja.opacity(0.8))
            }
        }
        .frame(width: tamano, height: tamano)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

enum FotoPerfil {
    /// Reduce la foto a 512 px por lado y la pasa a JPEG: ocupa poco y se ve bien en la ficha.
    static func reducir(_ datos: Data, lado: CGFloat = 512) -> Data? {
        guard let imagen = UIImage(data: datos) else { return nil }
        let escala = min(1, lado / max(imagen.size.width, imagen.size.height))
        let tamano = CGSize(width: imagen.size.width * escala, height: imagen.size.height * escala)
        let formato = UIGraphicsImageRendererFormat.default()
        formato.scale = 1
        let reducida = UIGraphicsImageRenderer(size: tamano, format: formato).image { _ in
            imagen.draw(in: CGRect(origin: .zero, size: tamano))
        }
        return reducida.jpegData(compressionQuality: 0.8)
    }
}
