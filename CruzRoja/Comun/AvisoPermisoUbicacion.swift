// Ponlo en cualquier pantalla que necesite la ubicación:
//
//     AvisoPermisoUbicacion(motivo: "para mostrarte el centro más cercano")
//
// Sin permiso pide activarla; con "ubicación aproximada" avisa que el resultado puede fallar
// y lleva a Ajustes para activar la ubicación exacta.

import SwiftUI

struct AvisoPermisoUbicacion: View {
    @Environment(Ubicacion.self) private var ubicacion
    @Environment(\.openURL) private var abrirURL
    let motivo: String

    var body: some View {
        if !ubicacion.tienePermiso {
            VStack(alignment: .leading, spacing: 10) {
                Label("Activa tu ubicación", systemImage: "location.fill")
                    .font(.headline)
                Text("La necesitamos \(motivo).")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if ubicacion.permisoNegado {
                    Button("Abrir Ajustes", action: abrirAjustes)
                        .buttonStyle(BotonRojo())
                } else {
                    Button("Permitir ubicación") { ubicacion.pedirPermiso() }
                        .buttonStyle(BotonRojo())
                }
            }
            .tarjeta()
        } else if ubicacion.aproximada {
            VStack(alignment: .leading, spacing: 10) {
                Label("Tu ubicación es aproximada", systemImage: "location.slash")
                    .font(.headline)
                Text("Activa \u{201C}Ubicación exacta\u{201D} en Ajustes para que el centro más cercano sea el correcto.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Abrir Ajustes", action: abrirAjustes)
                    .buttonStyle(BotonBorde())
            }
            .tarjeta()
        }
    }

    private func abrirAjustes() {
        abrirURL(URL(string: UIApplication.openSettingsURLString)!)
    }
}
