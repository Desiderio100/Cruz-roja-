import Foundation
import SwiftData

struct DatosMedicosLlamada: Equatable, Sendable {
    var contactoNombre: String?
    var contactoParentesco: String?
    var contactoTelefono: String?
    var tipoSangre: String?
    var alergias: String?
}

@MainActor
enum DatosMedicosEnvio {
    static func paraLlamada() -> DatosMedicosLlamada {
        llamada(desde: borradorActual())
    }

    static func alergiasParaCita() -> String? {
        alergiasDeCita(desde: borradorActual())
    }

    static func llamada(desde b: BorradorFicha) -> DatosMedicosLlamada {
        guard b.compartirConPersonal else { return DatosMedicosLlamada() }
        let contacto = b.contactos.first
        let tipo = b.tipoSangre.flatMap { $0 == .desconozco ? nil : $0.nombre }
        return DatosMedicosLlamada(
            contactoNombre: contacto.flatMap { BorradorFicha.limpio($0.nombre) },
            contactoParentesco: contacto?.parentesco?.nombre,
            contactoTelefono: contacto.flatMap { BorradorFicha.limpio(ReglasFicha.limpiarTelefono($0.telefonoPrincipal)) },
            tipoSangre: tipo,
            alergias: alergias(de: b, tipo: .medicamento)
        )
    }

    static func alergiasDeCita(desde b: BorradorFicha) -> String? {
        guard b.compartirConPersonal else { return nil }
        return alergias(de: b, tipo: .alimento)
    }

    private static func alergias(de b: BorradorFicha, tipo: CategoriaAlergia) -> String? {
        let nombres = b.alergias.elementos
            .filter { $0.categoria == tipo }
            .compactMap { BorradorFicha.limpio($0.nombre) }
        guard !nombres.isEmpty else { return nil }
        return String(nombres.joined(separator: ", ").prefix(500))
    }

    private static func borradorActual() -> BorradorFicha {
        let contexto = AlmacenFichaMedica.contenedorCompartido().mainContext
        return BorradorFicha(desde: AlmacenFichaMedica.ficha(en: contexto), nombre: "", telefono: "")
    }
}
