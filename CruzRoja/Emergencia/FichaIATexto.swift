// Llamada en vivo · Convierte la respuesta en texto del modelo de Apple en los campos de la ficha.
//
// El modelo contesta cinco líneas con formato fijo ("MOTIVO: …", "LESIONADOS: …", …).
// Se le pide TEXTO y no generación guiada (@Generable) porque el modo permisivo del filtro de
// seguridad (`.permissiveContentTransformations`) solo aplica a respuestas de texto; con
// generación guiada el filtro normal bloquea casi cualquier emergencia (choques, heridas, sangre)
// y la ficha nunca se llenaba.
//
// No depende de iOS 26 ni del modelo: se prueba en CruzRojaTests/EmergenciaTests.swift.

import Foundation

enum FichaIATexto {
    /// Las líneas que el modelo debe contestar, en este orden.
    static let formato = """
    MOTIVO: qué pasó, en una frase corta
    LESIONADOS: cuántas personas están lesionadas, solo el número
    LESION: la lesión más grave que mencionó
    LUGAR: calle, colonia o referencias de dónde está
    COMENTARIOS: otro dato importante que dijo
    """

    /// Largo máximo que acepta el backend (PUT /api/llamadas/:id/ficha). Si se pasa, el servidor
    /// rechaza TODA la ficha, así que se recorta antes de mandarla.
    static let maximoMotivo = 500
    static let maximoLesion = 200
    static let maximoLugar = 300
    static let maximoComentarios = 2000
    static let maximoLesionados = 32_767

    /// Lee la respuesta del modelo. Lo que no venga, o venga como "-", queda vacío.
    static func leer(_ respuesta: String) -> FichaIAEnvio {
        var ficha = FichaIAEnvio()
        for linea in respuesta.split(whereSeparator: \.isNewline) {
            guard let dosPuntos = linea.firstIndex(of: ":") else { continue }
            let clave = normalizarClave(String(linea[..<dosPuntos]))
            let crudo = String(linea[linea.index(after: dosPuntos)...])
            switch clave {
            case "MOTIVO":
                ficha.motivo = texto(crudo, maximo: maximoMotivo)
            case "LESIONADOS", "PERSONAS LESIONADAS", "HERIDOS":
                ficha.numLesionados = numero(crudo)
            case "LESION", "LESION PRINCIPAL":
                ficha.lesionPrincipal = texto(crudo, maximo: maximoLesion)
            case "LUGAR", "UBICACION", "DIRECCION":
                ficha.lugar = texto(crudo, maximo: maximoLugar)
            case "COMENTARIOS", "COMENTARIO", "OTROS":
                ficha.comentarios = texto(crudo, maximo: maximoComentarios)
            default:
                continue
            }
        }
        return ficha
    }

    // MARK: Ayudas

    /// Respuestas que significan "no se dijo".
    private static let sinDato: Set<String> = [
        "", "-", "--", "—", "–", "n/a", "na", "no", "nada", "ninguno", "ninguna", "vacio", "desconocido",
        "sin dato", "sin datos", "no aplica", "no se dijo", "no lo dijo", "no dijo", "no se sabe",
        "no se menciono", "no mencionado", "no menciono", "no especificado", "no especifico",
    ]

    private static let numerosEnPalabras: [String: Int] = [
        "cero": 0, "ninguno": 0, "ninguna": 0, "nadie": 0,
        "un": 1, "uno": 1, "una": 1, "dos": 2, "tres": 3, "cuatro": 4, "cinco": 5,
        "seis": 6, "siete": 7, "ocho": 8, "nueve": 9, "diez": 10,
    ]

    /// "**1. Lesión principal**" → "LESION PRINCIPAL".
    private static func normalizarClave(_ clave: String) -> String {
        let sinMarcas = clave.filter { !"*#•_".contains($0) }
            .trimmingCharacters(in: .whitespaces)
            .drop { $0.isNumber || $0 == "." || $0 == "-" || $0 == ")" || $0 == " " }
        return String(sinMarcas)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_MX"))
            .uppercased()
            .trimmingCharacters(in: .whitespaces)
    }

    /// Quita espacios, comillas y marcas de formato. nil si quedó vacío o dice "no se dijo".
    private static func limpiar(_ valor: String) -> String? {
        let limpio = valor
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "*\"“”'`_ "))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let comparable = limpio
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_MX"))
            .trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        return sinDato.contains(comparable) ? nil : limpio
    }

    private static func texto(_ valor: String, maximo: Int) -> String? {
        guard let limpio = limpiar(valor) else { return nil }
        return limpio.count > maximo ? String(limpio.prefix(maximo)) : limpio
    }

    /// "2", "2 personas", "una persona", "ninguno", "no hay lesionados" → número. "-" o "no se dijo" → nil.
    private static func numero(_ valor: String) -> Int? {
        let comparable = valor
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_MX"))
            .trimmingCharacters(in: CharacterSet(charactersIn: "*\"“”'`_ .").union(.whitespacesAndNewlines))
        if let digitos = comparable.split(whereSeparator: { !$0.isNumber }).first, let n = Int(digitos) {
            return n <= maximoLesionados ? n : nil
        }
        if comparable.hasPrefix("no hay") || comparable.hasPrefix("nadie") { return 0 }
        if let palabra = comparable.split(separator: " ").first, let n = numerosEnPalabras[String(palabra)] {
            return n
        }
        return nil
    }
}
