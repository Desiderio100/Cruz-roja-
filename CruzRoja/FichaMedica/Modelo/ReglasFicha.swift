// Ficha médica digital · Reglas: validación.
// No dependen de pantallas ni de la base: se prueban en CruzRojaTests/FichaMedicaTests.swift.
//
// Todo es opcional: un campo vacío NUNCA es un error. Solo se marca error cuando la persona
// escribió algo que no tiene sentido (900 kg, una estatura de 5 cm…).

import Foundation

/// Los pasos del asistente, en orden.
enum PasoFicha: Int, CaseIterable, Identifiable {
    case personal, datosMedicos, condiciones, medicamentos, alergias, contactos, privacidad

    var id: Int { rawValue }

    var titulo: String {
        switch self {
        case .personal: "Información personal"
        case .datosMedicos: "Datos médicos"
        case .condiciones: "Condiciones de salud"
        case .medicamentos: "Medicamentos"
        case .alergias: "Alergias"
        case .contactos: "Contactos de emergencia"
        case .privacidad: "Privacidad"
        }
    }

    var icono: String {
        switch self {
        case .personal: "person.text.rectangle"
        case .datosMedicos: "drop.fill"
        case .condiciones: "heart.text.square"
        case .medicamentos: "pills"
        case .alergias: "allergens"
        case .contactos: "person.2.fill"
        case .privacidad: "lock.shield"
        }
    }

    var anterior: PasoFicha? { PasoFicha(rawValue: rawValue - 1) }
    var siguiente: PasoFicha? { PasoFicha(rawValue: rawValue + 1) }
}

/// Campos que pueden tener un error de validación (para mostrarlo junto al campo).
enum CampoFicha: Hashable {
    case nombre, peso, estatura
    case alergia(UUID), medicamento(UUID), contacto(UUID)

    /// En qué paso del asistente está el campo.
    var paso: PasoFicha {
        switch self {
        case .nombre: .personal
        case .peso, .estatura: .datosMedicos
        case .medicamento: .medicamentos
        case .alergia: .alergias
        case .contacto: .contactos
        }
    }
}

enum ReglasFicha {
    static let pesoValido: ClosedRange<Double> = 0.5...400
    static let estaturaValida: ClosedRange<Double> = 30...250

    // MARK: Textos

    /// "72,5" o "72.5" → 72.5. nil si está vacío o no es un número.
    static func numero(_ texto: String) -> Double? {
        let t = texto.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty else { return nil }
        return Double(t)
    }

    /// Solo dígitos y el signo + ("(81) 1234-5678" → "8112345678"). Igual que Perfil.limpiarTelefono,
    /// pero se puede usar fuera del hilo principal.
    static func limpiarTelefono(_ texto: String) -> String {
        texto.filter { ($0.isASCII && $0.isNumber) || $0 == "+" }
    }

    /// De 10 a 15 dígitos, con + opcional al inicio (la misma regla que el registro y el servidor).
    static func telefonoValido(_ texto: String) -> Bool {
        limpiarTelefono(texto).range(of: "^[+]?[0-9]{10,15}$", options: .regularExpression) != nil
    }

    // MARK: Validación

    /// Errores del borrador, por campo. Vacío = se puede guardar.
    static func errores(de b: BorradorFicha, hoy: Date = .now) -> [CampoFicha: String] {
        var e: [CampoFicha: String] = [:]
        let nombre = b.nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        if !nombre.isEmpty && !(2...80).contains(nombre.count) {
            e[.nombre] = "Escribe un nombre de 2 a 80 letras."
        }
        if !b.pesoTexto.trimmingCharacters(in: .whitespaces).isEmpty {
            if let peso = numero(b.pesoTexto), pesoValido.contains(peso) {} else {
                e[.peso] = "Escribe tu peso en kilogramos (de 0.5 a 400)."
            }
        }
        if !b.estaturaTexto.trimmingCharacters(in: .whitespaces).isEmpty {
            if let estatura = numero(b.estaturaTexto), estaturaValida.contains(estatura) {} else {
                e[.estatura] = "Escribe tu estatura en centímetros (de 30 a 250)."
            }
        }
        for a in b.alergias.elementos where a.nombre.trimmingCharacters(in: .whitespaces).isEmpty {
            e[.alergia(a.id)] = "Escribe el nombre de la alergia."
        }
        for m in b.medicamentos.elementos where m.nombre.trimmingCharacters(in: .whitespaces).isEmpty {
            e[.medicamento(m.id)] = "Escribe el nombre del medicamento."
        }
        for c in b.contactos {
            if let error = errorContacto(c) { e[.contacto(c.id)] = error }
        }
        return e
    }

    /// Un contacto necesita nombre y un teléfono principal válido; el secundario es opcional.
    static func errorContacto(_ c: ContactoBorrador) -> String? {
        if c.nombre.trimmingCharacters(in: .whitespaces).count < 2 { return "Escribe el nombre del contacto." }
        if !telefonoValido(c.telefonoPrincipal) { return "El teléfono principal debe tener de 10 a 15 dígitos." }
        if !c.telefonoSecundario.trimmingCharacters(in: .whitespaces).isEmpty && !telefonoValido(c.telefonoSecundario) {
            return "El teléfono secundario debe tener de 10 a 15 dígitos."
        }
        return nil
    }

    static func errores(de b: BorradorFicha, en paso: PasoFicha, hoy: Date = .now) -> [CampoFicha: String] {
        errores(de: b, hoy: hoy).filter { $0.key.paso == paso }
    }
}
