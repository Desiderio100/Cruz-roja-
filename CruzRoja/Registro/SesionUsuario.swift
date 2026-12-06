// HU01 · Configuración inicial: en qué paso va la persona
// (registro → ficha médica → permisos → app).
// Registro, ficha médica y permisos se muestran solo la primera vez y los tres se pueden
// omitir: la emergencia funciona igual sin cuenta y sin ficha.
//
// El nombre y el teléfono se guardan en Perfil (Comun/Dispositivo.swift, en el Llavero),
// así Emergencia, Citas y Capacitación usan los mismos datos.
//Tonchez

import Foundation
import Observation

@MainActor
@Observable
final class SesionUsuario {
    private(set) var registroListo: Bool
    private(set) var permisosListos: Bool
    /// true si el número se verificó por SMS; false si la persona omitió el registro.
    private(set) var telefonoVerificado: Bool
    /// true cuando ya se le ofreció la ficha médica (la llenó o la omitió). Se llena después
    /// desde Mi perfil › Mi ficha médica.
    private(set) var fichaOfrecida: Bool

    private static let claveRegistro = "registro.listo"
    private static let clavePermisos = "registro.permisosListos"
    private static let claveVerificado = "registro.telefonoVerificado"
    private static let claveFicha = "registro.fichaOfrecida"

    private let almacen: UserDefaults

    /// - Parameter almacen: dónde se guarda el avance (las pruebas usan uno propio).
    init(almacen: UserDefaults = .standard) {
        self.almacen = almacen
        let d = almacen
        let registrado = d.bool(forKey: Self.claveRegistro)
        registroListo = registrado
        permisosListos = d.bool(forKey: Self.clavePermisos)
        telefonoVerificado = d.bool(forKey: Self.claveVerificado)
        // Quien ya usaba la app antes de la ficha médica no la ve al abrirla: entra como siempre
        // y la puede llenar desde Mi perfil. Solo los registros nuevos pasan por el asistente.
        fichaOfrecida = d.object(forKey: Self.claveFicha) == nil ? registrado : d.bool(forKey: Self.claveFicha)
        // El Llavero sobrevive a borrar la app y UserDefaults no: si el registro no está
        // marcado, lo que haya en el Llavero es de una instalación anterior.
        if !registroListo { Perfil.borrar() }
    }

    /// Se llama cuando el código SMS fue correcto.
    func registrar(nombre: String, telefono: String) {
        Perfil.nombre = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        Perfil.telefono = Perfil.limpiarTelefono(telefono)
        telefonoVerificado = true
        almacen.set(true, forKey: Self.claveVerificado)
        // Acaba de crear su cuenta: le ofrecemos la ficha médica (opcional).
        fichaOfrecida = false
        almacen.set(false, forKey: Self.claveFicha)
        marcarRegistro()
    }

    /// "Omitir por ahora": sigue sin cuenta. El dispositivo se registra igual (sin teléfono)
    /// para guardar sus permisos; si el servidor no responde, la app sigue.
    func omitirRegistro() {
        // Sin cuenta tampoco se pide la ficha: se puede llenar después desde Mi perfil.
        terminarFicha()
        marcarRegistro()
        Task { _ = try? await Dispositivo.compartido.id() }
    }

    /// La persona guardó su ficha médica o tocó "Omitir por ahora".
    func terminarFicha() {
        fichaOfrecida = true
        almacen.set(true, forKey: Self.claveFicha)
    }

    func terminarPermisos() {
        permisosListos = true
        almacen.set(true, forKey: Self.clavePermisos)
    }

    /// Desde Mi perfil: volver a la pantalla de registro (por ejemplo, para verificar el número).
    func volverARegistrarme() {
        registroListo = false
        almacen.set(false, forKey: Self.claveRegistro)
    }

    /// Mi perfil › "Borrar mis datos de este iPhone": borra los datos y vuelve a mostrar la configuración inicial.
    func reiniciar() {
        Perfil.borrar()
        Dispositivo.compartido.olvidar()
        registroListo = false
        permisosListos = false
        telefonoVerificado = false
        fichaOfrecida = false
        for clave in [Self.claveRegistro, Self.clavePermisos, Self.claveVerificado, Self.claveFicha] {
            almacen.removeObject(forKey: clave)
        }
    }

    private func marcarRegistro() {
        registroListo = true
        almacen.set(true, forKey: Self.claveRegistro)
    }
}

/// Validación del registro: una sola regla para la pantalla y el guardado.
enum ReglasRegistro {
    static let caracteresTelefono = CharacterSet(charactersIn: "+0123456789()- ")

    /// Nombre de 2 a 80 letras y teléfono de 10 a 15 dígitos.
    static func datosValidos(nombre: String, telefono: String) -> Bool {
        let n = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        let t = telefono.trimmingCharacters(in: .whitespacesAndNewlines)
        let digitos = t.unicodeScalars.filter { $0.isASCII && CharacterSet.decimalDigits.contains($0) }.count
        return (2...80).contains(n.count) && (10...15).contains(digitos)
            && t.unicodeScalars.allSatisfy { caracteresTelefono.contains($0) }
    }
}
