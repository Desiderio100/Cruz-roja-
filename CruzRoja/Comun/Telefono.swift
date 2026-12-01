// Para marcar a un número desde cualquier pantalla:
//
//     Link("Llamar", destination: Telefono.url(centro.telefono))

import Foundation

enum Telefono {
    static let emergencias = "911"

    /// Línea de urgencias 24 h de Cruz Roja Nuevo León (ambulancia y rescate).
    static let urgenciasCruzRoja = "8114771477"

    static func url(_ numero: String) -> URL {
        let digitos = numero.filter { $0.isASCII && $0.isNumber }
        return URL(string: "tel://\(digitos.isEmpty ? emergencias : digitos)")!
    }

    /// "8114771477" → "81 1477 1477"; "8212121515" → "821 212 1515".
    /// Monterrey, CDMX y Guadalajara tienen lada de 2 dígitos; el resto de México, de 3.
    /// Si no tiene 10 dígitos, se deja como viene.
    static func paraMostrar(_ numero: String) -> String {
        let d = Array(numero.filter { $0.isASCII && $0.isNumber })
        guard d.count == 10 else { return numero }
        let texto = String(d)
        if ["81", "55", "33"].contains(String(d[0..<2])) {
            return "\(texto.prefix(2)) \(String(d[2..<6])) \(texto.suffix(4))"
        }
        return "\(texto.prefix(3)) \(String(d[3..<6])) \(texto.suffix(4))"
    }
}
