// Ficha médica digital · Lógica de "Mi ficha médica": qué mostrar, el candado de Face ID y borrar.

import Foundation
import Observation
import SwiftData

/// Cómo se ve un dato en la ficha. Separa los tres casos que no son un valor, porque para un
/// paramédico "no tiene alergias" y "no nos dijo" son cosas muy distintas.
enum EstadoDato: Equatable {
    case valor(String)
    /// La persona no llenó este dato.
    case noProporcionado
    /// La persona dijo que no sabe.
    case desconozco
    /// La persona dijo que no tiene ninguna (alergias, enfermedades…).
    case ninguna(String)

    var texto: String {
        switch self {
        case .valor(let t): t
        case .noProporcionado: "No proporcionado"
        case .desconozco: "No lo sabe"
        case .ninguna(let t): t
        }
    }
}

/// Datos de la ficha listos para mostrarse.
struct PresentacionFicha {
    let borrador: BorradorFicha

    var nombre: String { borrador.nombre.isEmpty ? "Sin nombre" : borrador.nombre }

    var tipoSangre: EstadoDato {
        switch borrador.tipoSangre {
        case nil: .noProporcionado
        case .desconozco?: .desconozco
        case let tipo?: .valor(tipo.nombre)
        }
    }

    func estado<T>(_ lista: ListaRespondida<T>, ninguna: String) -> EstadoDato? {
        switch lista.estadoEfectivo {
        case .sinResponder: .noProporcionado
        case .ninguna: .ninguna(ninguna)
        case .desconozco: .desconozco
        case .conDatos: nil          // nil = mostrar la lista
        }
    }

    func texto(_ valor: String) -> EstadoDato {
        let t = valor.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? .noProporcionado : .valor(t)
    }

    func opcion(_ nombre: String?) -> EstadoDato {
        nombre.map(EstadoDato.valor) ?? .noProporcionado
    }

    var peso: EstadoDato {
        ReglasFicha.numero(borrador.pesoTexto).map { .valor("\(Self.numero($0)) kg") } ?? .noProporcionado
    }

    var estatura: EstadoDato {
        ReglasFicha.numero(borrador.estaturaTexto).map { .valor("\(Self.numero($0)) cm") } ?? .noProporcionado
    }

    private static func numero(_ valor: Double) -> String {
        valor.formatted(.number.precision(.fractionLength(0...1)).locale(Locale(identifier: "es_MX")))
    }
}

@MainActor
@Observable
final class MiFichaViewModel {
    private(set) var desbloqueada = false
    private(set) var autenticando = false
    var errorAlBorrar: String?
    private let autenticador: any Autenticador

    /// - Parameter autenticador: por omisión, Face ID / código del iPhone; las pruebas usan uno falso.
    init(autenticador: (any Autenticador)? = nil) {
        self.autenticador = autenticador ?? AutenticadorDispositivo()
    }

    var biometria: TipoBiometria { autenticador.biometria() }

    /// ¿Hay que pedir Face ID antes de mostrar esta ficha?
    func necesitaDesbloqueo(_ ficha: FichaMedica?) -> Bool {
        (ficha?.protegerConFaceID ?? false) && !desbloqueada
    }

    func desbloquear() async {
        guard !autenticando else { return }
        autenticando = true
        defer { autenticando = false }
        desbloqueada = await autenticador.autenticar(motivo: "Para ver tu ficha médica.")
    }

    /// Al salir de la pantalla o mandar la app al fondo, se vuelve a cerrar.
    func bloquear() { desbloqueada = false }

    func eliminar(en contexto: ModelContext) {
        do {
            try AlmacenFichaMedica.eliminar(en: contexto)
        } catch {
            errorAlBorrar = "No se pudo borrar la ficha. Intenta de nuevo."
        }
    }
}
