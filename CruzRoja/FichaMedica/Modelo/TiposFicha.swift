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
    case femenino, masculino, intersexual, prefieroNoDecir
    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .femenino: "Femenino"
        case .masculino: "Masculino"
        case .intersexual: "Intersexual"
        case .prefieroNoDecir: "Prefiero no decir"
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

enum Embarazo: String, Codable, CaseIterable, Identifiable, Sendable {
    case si, no, noAplica, desconozco
    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .si: "Sí, estoy embarazada"
        case .no: "No"
        case .noAplica: "No aplica"
        case .desconozco: "No lo sé"
        }
    }
}

enum DonadorOrganos: String, Codable, CaseIterable, Identifiable, Sendable {
    case si, no, sinDecidir
    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .si: "Sí, soy donador"
        case .no: "No"
        case .sinDecidir: "No lo he decidido"
        }
    }
}

enum CategoriaAlergia: String, Codable, CaseIterable, Identifiable, Sendable {
    case medicamento, alimento, material, ambiental, picadura, otra
    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .medicamento: "Medicamentos"
        case .alimento: "Alimentos"
        case .material: "Materiales"
        case .ambiental: "Ambientales"
        case .picadura: "Picaduras de insectos"
        case .otra: "Otras"
        }
    }
    var icono: String {
        switch self {
        case .medicamento: "pills.fill"
        case .alimento: "fork.knife"
        case .material: "bandage.fill"
        case .ambiental: "leaf.fill"
        case .picadura: "ant.fill"
        case .otra: "allergens"
        }
    }
    /// Sugerencias para elegir rápido (selección múltiple en la pantalla de alergias).
    var sugerencias: [String] {
        switch self {
        case .medicamento: ["Penicilina", "Amoxicilina", "Sulfas", "Ibuprofeno", "Ácido acetilsalicílico", "Metamizol"]
        case .alimento: ["Cacahuate", "Mariscos", "Huevo", "Leche", "Nueces", "Gluten"]
        case .material: ["Látex", "Níquel", "Yodo", "Adhesivos"]
        case .ambiental: ["Polen", "Ácaros", "Polvo", "Moho", "Pelo de animales"]
        case .picadura: ["Abeja", "Avispa", "Hormiga de fuego"]
        case .otra: []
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

/// Idiomas frecuentes en Nuevo León; "Otro" deja escribirlo.
enum IdiomasFicha {
    static let comunes = ["Español", "Inglés", "Lengua de Señas Mexicana", "Náhuatl", "Tének", "Otro"]
}

/// Frecuencias frecuentes para los medicamentos (también se puede escribir otra).
enum FrecuenciasMedicamento {
    static let comunes = ["Una vez al día", "Cada 12 horas", "Cada 8 horas", "Cada 6 horas",
                          "Una vez a la semana", "Solo cuando lo necesito"]
}
