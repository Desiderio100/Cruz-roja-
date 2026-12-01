// Responsable del módulo de emergencia: Ayhan Ben Halima Martinez · A01647593
//
//  RespaldoSinInternetView.swift
//  Respaldo de EMERGENCIA cuando no hay internet o el servidor no responde (maqueta
//  "Respaldo sin internet"): la delegación de tu zona sale del directorio guardado en el
//  teléfono (HU11) y las coordenadas del GPS, que funciona sin internet. La persona llama por
//  línea telefónica y le dicta sus coordenadas al operador.
//
//  El número es la línea de urgencias 24 h de la delegación (Delegacion.telefono), no el de
//  la unidad: varias unidades cierran en la noche. Los números son REALES: en compilaciones
//  Debug se pide confirmación antes de marcar (Configuracion.confirmarAntesDeMarcar).
//

import CoreLocation
import SwiftUI

struct RespaldoSinInternetView: View {
    let centro: Centro?
    let punto: CLLocationCoordinate2D?
    let cerrar: () -> Void

    @Environment(Internet.self) private var internet
    @Environment(\.openURL) private var abrirURL
    /// Número que espera confirmación para marcarse (solo en Debug).
    @State private var porMarcar: String?

    private var numero: String { centro?.telefono ?? Telefono.emergencias }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    aviso

                    VStack(alignment: .leading, spacing: 6) {
                        Text(centro == nil ? "Número de emergencias" : "Delegación más cercana · urgencias 24 h")
                            .font(.caption.bold())
                            .foregroundStyle(Color.rojoCruzRoja)
                        Text(centro?.nombre ?? "Emergencias")
                            .font(.title2.bold())
                        Text(centro?.telefonoParaMostrar ?? Telefono.emergencias)
                            .font(.title.bold())
                            .monospacedDigit()
                            .foregroundStyle(Color.rojoCruzRoja)
                    }
                    .tarjetaConBorde()

                    coordenadas
                        .tarjetaConBorde()

                    Button {
                        llamar(numero)
                    } label: {
                        Label("Llamar", systemImage: "phone.fill")
                    }
                    .buttonStyle(BotonRojo())

                    if centro != nil {
                        Button {
                            llamar(Telefono.emergencias)
                        } label: {
                            Label("Llamar al 911", systemImage: "phone")
                        }
                        .buttonStyle(BotonBorde())
                    }

                    Button("Cerrar", action: cerrar)
                        .buttonStyle(BotonBorde())
                }
                .padding(.horizontal, Medida.margen)
                .padding(.bottom, 24)
            }
            .pantalla("Llamada por teléfono")
            .alert("¿Llamar de verdad?",
                   isPresented: Binding(get: { porMarcar != nil }, set: { if !$0 { porMarcar = nil } })) {
                Button("Llamar", role: .destructive) {
                    if let porMarcar { abrirURL(Telefono.url(porMarcar)) }
                }
                Button("Cancelar", role: .cancel) { }
            } message: {
                Text("Esta es una versión de desarrollo. El \(Telefono.paraMostrar(porMarcar ?? "")) es una línea REAL de emergencias: no la marques para probar. (En la versión publicada no se pregunta.)")
            }
        }
    }

    private var aviso: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
            VStack(alignment: .leading, spacing: 4) {
                Text(internet.hayConexion ? "No pudimos conectar con el servidor." : "Sin internet.")
                    .font(.headline)
                Text("Llama por línea telefónica a Cruz Roja. Si no contestan, marca al 911.")
                    .font(.subheadline)
            }
        }
        .foregroundStyle(.white)
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.rojoCruzRoja, in: RoundedRectangle(cornerRadius: Medida.radio, style: .continuous))
    }

    @ViewBuilder
    private var coordenadas: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Coordenadas GPS")
                .font(.caption.bold())
                .foregroundStyle(Color.rojoCruzRoja)
            if let punto {
                Text(Self.texto(punto.latitude, positivo: "N", negativo: "S"))
                    .font(.title2.bold())
                    .monospacedDigit()
                Text(Self.texto(punto.longitude, positivo: "E", negativo: "O"))
                    .font(.title2.bold())
                    .monospacedDigit()
                Text("Díctaselas al operador.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Text("No tenemos tu ubicación. Dile al operador una dirección o una referencia cercana.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// 25.67141 → "25.6714° N"
    private static func texto(_ grados: Double, positivo: String, negativo: String) -> String {
        String(format: "%.4f° %@", abs(grados), grados >= 0 ? positivo : negativo)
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
    RespaldoSinInternetView(
        centro: Centro.todos.first,
        punto: CLLocationCoordinate2D(latitude: 25.6714, longitude: -100.309)
    ) { }
    .environment(Internet())
}
