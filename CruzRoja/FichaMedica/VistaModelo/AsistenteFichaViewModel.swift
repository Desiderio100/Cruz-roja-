// Ficha médica digital · Lógica del asistente por pasos (registro y edición).
//
// Nada es obligatorio: "Continuar" solo se detiene si algo escrito no es válido, "Omitir esta
// sección" deja la sección como estaba y "Omitir por ahora" sale sin guardar.

import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class AsistenteFichaViewModel {
    enum Modo {
        /// Después de crear la cuenta: "Omitir por ahora" lleva a la app.
        case registro
        /// Desde Mi ficha médica: "Cancelar" cierra sin guardar.
        case edicion
    }

    let modo: Modo
    var borrador: BorradorFicha
    private(set) var paso: PasoFicha
    /// Se prende al intentar continuar con algo inválido: desde ahí se muestran los errores.
    private(set) var mostrarErrores = false
    var errorAlGuardar: String?
    private let original: BorradorFicha

    init(modo: Modo, ficha: FichaMedica?, nombre: String, telefono: String, paso: PasoFicha = .personal) {
        self.modo = modo
        let borrador = BorradorFicha(desde: ficha, nombre: nombre, telefono: telefono)
        self.borrador = borrador
        self.original = borrador
        self.paso = paso
    }

    // MARK: Progreso

    var numeroPaso: Int { paso.rawValue + 1 }
    var totalPasos: Int { PasoFicha.allCases.count }
    /// Avance en el asistente (indicador de progreso), de 0 a 1.
    var progresoPasos: Double { Double(numeroPaso) / Double(totalPasos) }
    /// Qué tanto de la ficha está contestado ("Tu ficha está completa al 40 %").
    var porcentaje: Int { ReglasFicha.porcentaje(de: borrador) }
    var esPrimerPaso: Bool { paso.anterior == nil }
    var esUltimoPaso: Bool { paso.siguiente == nil }
    var hayCambios: Bool { borrador != original }

    // MARK: Errores

    var erroresDelPaso: [CampoFicha: String] { ReglasFicha.errores(de: borrador, en: paso) }

    /// El error de un campo, si ya hay que mostrarlo.
    func error(_ campo: CampoFicha) -> String? {
        mostrarErrores ? erroresDelPaso[campo] : nil
    }

    // MARK: Navegación

    /// Pasa al siguiente paso. Devuelve false si hay datos inválidos en este (y los muestra).
    @discardableResult
    func continuar() -> Bool {
        guard erroresDelPaso.isEmpty else {
            mostrarErrores = true
            return false
        }
        mostrarErrores = false
        if let siguiente = paso.siguiente { paso = siguiente }
        return true
    }

    func regresar() {
        mostrarErrores = false
        if let anterior = paso.anterior { paso = anterior }
    }

    /// "Omitir esta sección": la deja como estaba antes de abrir el asistente y sigue.
    func omitirPaso() {
        restaurar(paso)
        mostrarErrores = false
        if let siguiente = paso.siguiente { paso = siguiente }
    }

    func ir(a destino: PasoFicha) {
        mostrarErrores = false
        paso = destino
    }

    // MARK: Guardar

    /// Guarda la ficha. Si algún paso tiene datos inválidos, lleva a ese paso y devuelve false.
    /// `actualizarNombre` cambia el nombre de la cuenta si la persona lo corrigió (por omisión,
    /// en Perfil; las pruebas pasan uno propio para no tocar el Llavero).
    @discardableResult
    func guardar(en contexto: ModelContext, actualizarNombre: ((String) -> Void)? = nil) -> Bool {
        let errores = ReglasFicha.errores(de: borrador)
        if let primero = PasoFicha.allCases.first(where: { p in errores.keys.contains { $0.paso == p } }) {
            paso = primero
            mostrarErrores = true
            return false
        }
        do {
            try AlmacenFichaMedica.guardar(borrador, en: contexto)
        } catch {
            errorAlGuardar = "No se pudo guardar tu ficha en este iPhone. Intenta de nuevo."
            return false
        }
        let nombre = borrador.nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        if !nombre.isEmpty && nombre != original.nombre.trimmingCharacters(in: .whitespacesAndNewlines) {
            if let actualizarNombre { actualizarNombre(nombre) } else { Perfil.nombre = nombre }
        }
        return true
    }

    /// Regresa una sección a como estaba al abrir el asistente.
    private func restaurar(_ paso: PasoFicha) {
        let o = original
        switch paso {
        case .personal:
            borrador.nombre = o.nombre
            borrador.fechaNacimiento = o.fechaNacimiento
            borrador.sexo = o.sexo
            borrador.correo = o.correo
            borrador.foto = o.foto
        case .datosMedicos:
            borrador.tipoSangre = o.tipoSangre
            borrador.pesoTexto = o.pesoTexto
            borrador.estaturaTexto = o.estaturaTexto
            borrador.embarazo = o.embarazo
            borrador.donador = o.donador
        case .condiciones:
            borrador.enfermedades = o.enfermedades
            borrador.condiciones = o.condiciones
            borrador.discapacidades = o.discapacidades
            borrador.cirugias = o.cirugias
            borrador.dispositivos = o.dispositivos
        case .medicamentos:
            borrador.medicamentos = o.medicamentos
        case .alergias:
            borrador.alergias = o.alergias
        case .contactos:
            borrador.contactos = o.contactos
        case .adicional:
            borrador.seguroMedico = o.seguroMedico
            borrador.numeroPoliza = o.numeroPoliza
            borrador.hospitalPreferencia = o.hospitalPreferencia
            borrador.medicoCabecera = o.medicoCabecera
            borrador.telefonoMedico = o.telefonoMedico
            borrador.idiomaPreferido = o.idiomaPreferido
            borrador.observaciones = o.observaciones
        case .privacidad:
            borrador.compartirConPersonal = o.compartirConPersonal
            borrador.protegerConFaceID = o.protegerConFaceID
        }
    }
}
