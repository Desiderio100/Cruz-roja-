// Arranque de la app: crea lo compartido (una sola vez) y decide qué pantalla mostrar.
// Si tu función necesita algo compartido, créalo aquí con @State y agrégalo con otro .environment(...).

import SwiftData
import SwiftUI

@main
struct CruzRojaApp: App {
    @State private var sesion = SesionUsuario()
    @State private var permisos = GestorPermisos()
    @State private var ubicacion = Ubicacion()
    @State private var capacitacion = CapacitacionModelo()
    @State private var internet = Internet()
    @State private var directorio = DirectorioDelegaciones()
    /// Ficha médica (SwiftData, solo en este iPhone). Si la base no abre, usa una en memoria:
    /// la app nunca se cae por la ficha (FichaMedica/Datos/AlmacenFichaMedica.swift).
    private let fichaMedica = AlmacenFichaMedica.contenedorCompartido()

    var body: some Scene {
        WindowGroup {
            RaizView()
                .seguirDelegacion()
                .environment(sesion)
                .environment(permisos)
                .environment(ubicacion)
                .environment(capacitacion)
                .environment(internet)
                .environment(directorio)
                .modelContainer(fichaMedica)
                .tint(Color.rojoCruzRoja)
                // Si el banco pide confirmar el pago fuera de la app, Stripe regresa por aquí
                // (esquema "cruzroja://", ver CruzRoja-Info.plist y Ventas/PagoStripe.swift).
                .onOpenURL { url in
                    PagoStripe.manejar(url: url)
                }
        }
    }
}

/// Primera vez: Crea tu cuenta → Tu ficha médica (opcional) → Permisos → app.
/// Después, directo a la pantalla principal.
struct RaizView: View {
    @Environment(SesionUsuario.self) private var sesion

    var body: some View {
        Group {
            if !sesion.registroListo {
                RegistroView()
            } else if !sesion.fichaOfrecida {
                AsistenteFichaView(modo: .registro) { sesion.terminarFicha() }
            } else if !sesion.permisosListos {
                PermisosView()
            } else {
                PantallaPrincipal()
            }
        }
        .animation(.default, value: sesion.registroListo)
        .animation(.default, value: sesion.fichaOfrecida)
        .animation(.default, value: sesion.permisosListos)
    }
}
