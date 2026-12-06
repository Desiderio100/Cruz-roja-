// Ficha médica digital · Opciones de cada campo.
// Se guardan en la base del teléfono con su `rawValue` (texto fijo): no cambies esos textos
// o las fichas que ya están guardadas dejarían de leerse bien. Lo que se muestra es `nombre`.

import Foundation

/// Cómo contestó la persona una pregunta con lista (alergias, enfermedades, medicamentos…).
/// Distingue tres casos que en una emergencia significan cosas distintas:
/// no contestó, no tiene ninguna y no sabe.
enum EstadoRespuesta: String, Codable, CaseIterable, Sendable {
    /// No llenó esta parte (la omitió o aún no llega a ella).
    case sinResponder
    /// Dijo que no tiene ninguna ("Ninguna alergia conocida").
    case ninguna
    /// Dijo que no sabe ("Desconozco").
    case desconozco
    /// Registró al menos un elemento.
    case conDatos
}

/// Una lista con su respuesta. Si tiene elementos, siempre cuenta como `conDatos`.
struct ListaRespondida<Elemento: Equatable>: Equatable {
    var estado: EstadoRespuesta = .sinResponder
    var elementos: [Elemento] = []

    /// Estado real: con elementos es `conDatos`; si se borraron todos y decía `conDatos`, vuelve a sin responder.
    var estadoEfectivo: EstadoRespuesta {
        if !elementos.isEmpty { return .conDatos }
        return estado == .conDatos ? .sinResponder : estado
    }

    var respondida: Bool { estadoEfectivo != .sinResponder }

    mutating func agregar(_ elemento: Elemento) {
        elementos.append(elemento)
        estado = .conDatos
    }

    mutating func quitar(en indice: Int) {
        guard elementos.indices.contains(indice) else { return }
        elementos.remove(at: indice)
        if elementos.isEmpty { estado = .sinResponder }
    }

    /// "Ninguna" o "Desconozco": borra los elementos, porque contradicen la respuesta.
    mutating func marcar(_ nuevo: EstadoRespuesta) {
        estado = nuevo
        if nuevo == .ninguna || nuevo == .desconozco { elementos.removeAll() }
    }
}

enum Sexo: String, Codable, CaseIterable, Identifiable, Sendable {
    case femenino, masculino, otro
    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .femenino: "Femenino"
        case .masculino: "Masculino"
        case .otro: "Otro"
        }
    }

    /// Lee lo guardado en el teléfono. Las opciones que ya no existen ("intersexual" y
    /// "prefieroNoDecir", de la primera versión) se leen como Otro para no perder la respuesta.
    init?(guardado: String) {
        switch guardado {
        case "intersexual", "prefieroNoDecir": self = .otro
        default: self.init(rawValue: guardado)
        }
    }
}

enum TipoSangre: String, Codable, CaseIterable, Identifiable, Sendable {
    case aPositivo = "A+", aNegativo = "A-", bPositivo = "B+", bNegativo = "B-"
    case abPositivo = "AB+", abNegativo = "AB-", oPositivo = "O+", oNegativo = "O-"
    case desconozco
    var id: String { rawValue }
    /// Con el signo menos tipográfico (−), como se escribe en medicina.
    var nombre: String {
        self == .desconozco ? "No lo sé" : rawValue.replacingOccurrences(of: "-", with: "−")
    }
}

enum CategoriaAlergia: String, Codable, CaseIterable, Identifiable, Sendable {
    case medicamento, alimento
    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .medicamento: "Medicamentos"
        case .alimento: "Alimentos"
        }
    }
    var icono: String {
        switch self {
        case .medicamento: "pills.fill"
        case .alimento: "fork.knife"
        }
    }
    /// Sugerencias para elegir rápido (selección múltiple en la pantalla de alergias).
    var sugerencias: [String] {
        switch self {
        case .medicamento: ["Penicilina", "Amoxicilina", "Sulfas", "Ibuprofeno", "Ácido acetilsalicílico", "Metamizol"]
        case .alimento: ["Cacahuate", "Mariscos", "Huevo", "Leche", "Nueces", "Gluten"]
        }
    }
}

enum GravedadAlergia: String, Codable, CaseIterable, Identifiable, Sendable {
    case leve, moderada, grave, anafilaxia, desconocida
    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .leve: "Leve"
        case .moderada: "Moderada"
        case .grave: "Grave"
        case .anafilaxia: "Anafilaxia (riesgo de vida)"
        case .desconocida: "No sé"
        }
    }
    /// Las que la ficha resalta en rojo.
    var esImportante: Bool { self == .grave || self == .anafilaxia }
}

enum Parentesco: String, Codable, CaseIterable, Identifiable, Sendable {
    case madre, padre, pareja, hijo, hermano, abuelo, tutor, amistad, otro
    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .madre: "Madre"
        case .padre: "Padre"
        case .pareja: "Pareja"
        case .hijo: "Hija o hijo"
        case .hermano: "Hermana o hermano"
        case .abuelo: "Abuela o abuelo"
        case .tutor: "Tutor"
        case .amistad: "Amistad"
        case .otro: "Otro"
        }
    }
}
