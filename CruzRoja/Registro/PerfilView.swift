// Mi perfil (botón de la persona en la pantalla principal): tus datos, tu ficha médica,
// tus permisos y, para probar, reiniciar la configuración inicial (HU01).
//Tonchez

import SwiftData
import SwiftUI

struct PerfilView: View {
    @Environment(SesionUsuario.self) private var sesion
    @Environment(\.dismiss) private var cerrar
    @Environment(\.modelContext) private var contexto
    @Query(sort: \FichaMedica.creadaEn) private var fichas: [FichaMedica]
    @State private var confirmarReinicio = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    datos
                    fichaMedica
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Permisos").font(.headline)
                        ListaPermisos()
                    }
                    Button("Borrar mis datos de este iPhone") { confirmarReinicio = true }
                        .buttonStyle(BotonTexto())
                }
                .padding(.horizontal, Medida.margen)
                .padding(.bottom, 24)
            }
            .pantalla("Mi perfil")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { cerrar() }
                }
            }
            .confirmationDialog("¿Borrar tus datos de este iPhone?", isPresented: $confirmarReinicio,
                                titleVisibility: .visible) {
                Button("Borrar y empezar de nuevo", role: .destructive) {
                    try? AlmacenFichaMedica.eliminar(en: contexto)
                    sesion.reiniciar()
                    cerrar()
                }
            } message: {
                Text("Se borran tu nombre, tu teléfono, tu ficha médica y el registro de este dispositivo. Después puedes volver a crear tu cuenta.")
            }
        }
    }

    @ViewBuilder
    private var datos: some View {
        let nombre = Perfil.nombre
        let telefono = Perfil.telefono
        VStack(alignment: .leading, spacing: 10) {
            if nombre.isEmpty && telefono.isEmpty {
                Text("No te has registrado")
                    .font(.headline)
                Text("Puedes pedir ayuda igual. Si te registras, tu nombre y tu número llegan solos al operador cuando llamas.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Label(nombre.isEmpty ? "Sin nombre" : nombre, systemImage: "person.fill")
                    .font(.headline)
                Label(telefono.isEmpty ? "Sin teléfono" : telefono, systemImage: "phone.fill")
                if sesion.telefonoVerificado {
                    Label("Número verificado por SMS", systemImage: "checkmark.seal.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(.green)
                }
            }
            if !sesion.telefonoVerificado {
                Button("Registrarme y verificar mi número") {
                    cerrar()
                    sesion.volverARegistrarme()
                }
                .buttonStyle(BotonRojo())
                .padding(.top, 4)
            }
        }
        .tarjeta()
    }

    /// Acceso a "Mi ficha médica", con la fecha de su última actualización. Es opcional: sin ficha solo invita a llenarla.
    private var fichaMedica: some View {
        NavigationLink {
            MiFichaMedicaView()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "heart.text.square.fill")
                    .font(.title2)
                    .foregroundStyle(Color.rojoCruzRoja)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mi ficha médica").font(.headline).foregroundStyle(.primary)
                    Text(resumenFicha).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .tarjeta()
    }

    private var resumenFicha: String {
        guard let ficha = fichas.first else { return "Opcional · ayuda a los paramédicos en una emergencia" }
        let fecha = ficha.actualizadaEn.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "es_MX")))
        return "Actualizada el \(fecha)"
    }
}

#Preview {
    PerfilView()
        .environment(SesionUsuario())
        .environment(GestorPermisos())
        .modelContainer(AlmacenFichaMedica.contenedorEnMemoria())
}
