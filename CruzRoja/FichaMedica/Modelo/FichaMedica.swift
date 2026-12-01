// Ficha médica digital · Lo que se guarda en el teléfono (SwiftData).
//
// Hay una sola ficha por instalación. Todo es opcional: un campo en nil (o una lista
// "sinResponder") significa que la persona no lo proporcionó. El nombre y el teléfono NO
// están aquí: siguen en `Perfil` (Comun/Dispositivo.swift, en el Llavero) porque los usan
// Emergencia, Citas, Siri, el chat y Compras.
//
// La información es la que la persona escribió: NO está verificada clínicamente.
// Nunca se manda al servidor (ver `compartirConPersonal`).
//
// Los campos que guardan una opción usan el texto (`rawValue`) de los tipos de TiposFicha.swift;
// para leerlos o cambiarlos usa siempre `BorradorFicha` (BorradorFicha.swift).

import Foundation
import SwiftData

@Model
final class FichaMedica {
    // MARK: Información personal
    var fechaNacimiento: Date?
    var sexoRaw: String?
    var correo: String?
    /// Foto de perfil en JPEG, ya reducida. Se guarda fuera de la base (archivo aparte).
    @Attribute(.externalStorage) var foto: Data?

    // MARK: Información médica
    /// `TipoSangre.rawValue`; "desconozco" = la persona no sabe; nil = no lo proporcionó.
    var tipoSangreRaw: String?
    var pesoKg: Double?
    var estaturaCm: Double?
    var embarazoRaw: String?
    var donadorRaw: String?

    // Listas de texto. Cada una con su EstadoRespuesta (sinResponder, ninguna, desconozco, conDatos).
    var enfermedadesEstadoRaw: String = EstadoRespuesta.sinResponder.rawValue
    var enfermedades: [String] = []
    var condicionesEstadoRaw: String = EstadoRespuesta.sinResponder.rawValue
    var condiciones: [String] = []
    var discapacidadesEstadoRaw: String = EstadoRespuesta.sinResponder.rawValue
    var discapacidades: [String] = []
    var cirugiasEstadoRaw: String = EstadoRespuesta.sinResponder.rawValue
    var cirugias: [String] = []
    var dispositivosEstadoRaw: String = EstadoRespuesta.sinResponder.rawValue
    var dispositivos: [String] = []

    var medicamentosEstadoRaw: String = EstadoRespuesta.sinResponder.rawValue
    @Relationship(deleteRule: .cascade, inverse: \MedicamentoFicha.ficha)
    var medicamentos: [MedicamentoFicha] = []

    // MARK: Alergias
    var alergiasEstadoRaw: String = EstadoRespuesta.sinResponder.rawValue
    @Relationship(deleteRule: .cascade, inverse: \AlergiaFicha.ficha)
    var alergias: [AlergiaFicha] = []

    // MARK: Contactos de emergencia
    @Relationship(deleteRule: .cascade, inverse: \ContactoEmergenciaFicha.ficha)
    var contactos: [ContactoEmergenciaFicha] = []

    // MARK: Información adicional
    var seguroMedico: String?
    var numeroPoliza: String?
    var hospitalPreferencia: String?
    var medicoCabecera: String?
    var telefonoMedico: String?
    var idiomaPreferido: String?
    var observaciones: String?

    // MARK: Privacidad
    /// Consentimiento EXPLÍCITO para que el personal autorizado de Cruz Roja vea la ficha en una
    /// emergencia. Empieza apagado. Hoy la ficha no sale del teléfono; cualquier envío futuro
    /// al servidor debe revisar esto primero (y el aviso de privacidad, RNF08).
    var compartirConPersonal: Bool = false
    var consentimientoFecha: Date?
    /// Pedir Face ID (o el código del iPhone) para abrir "Mi ficha médica".
    var protegerConFaceID: Bool = false

    var creadaEn: Date = Date.now
    var actualizadaEn: Date = Date.now

    init() {}
}

@Model
final class AlergiaFicha {
    var categoriaRaw: String = CategoriaAlergia.otra.rawValue
    var nombre: String = ""
    var gravedadRaw: String = GravedadAlergia.desconocida.rawValue
    var reaccion: String?
    /// Para conservar el orden en que se agregaron (SwiftData no lo garantiza).
    var orden: Int = 0
    var ficha: FichaMedica?

    init(categoria: CategoriaAlergia, nombre: String, gravedad: GravedadAlergia, reaccion: String?, orden: Int) {
        self.categoriaRaw = categoria.rawValue
        self.nombre = nombre
        self.gravedadRaw = gravedad.rawValue
        self.reaccion = reaccion
        self.orden = orden
    }
}

@Model
final class MedicamentoFicha {
    var nombre: String = ""
    var dosis: String?
    var frecuencia: String?
    var orden: Int = 0
    var ficha: FichaMedica?

    init(nombre: String, dosis: String?, frecuencia: String?, orden: Int) {
        self.nombre = nombre
        self.dosis = dosis
        self.frecuencia = frecuencia
        self.orden = orden
    }
}

@Model
final class ContactoEmergenciaFicha {
    var nombre: String = ""
    var parentescoRaw: String?
    var telefonoPrincipal: String = ""
    var telefonoSecundario: String?
    /// La persona quiere que este contacto reciba avisos si pide ayuda.
    var recibeNotificaciones: Bool = true
    var orden: Int = 0
    var ficha: FichaMedica?

    init(nombre: String, parentesco: Parentesco?, telefonoPrincipal: String, telefonoSecundario: String?,
         recibeNotificaciones: Bool, orden: Int) {
        self.nombre = nombre
        self.parentescoRaw = parentesco?.rawValue
        self.telefonoPrincipal = telefonoPrincipal
        self.telefonoSecundario = telefonoSecundario
        self.recibeNotificaciones = recibeNotificaciones
        self.orden = orden
    }
}
