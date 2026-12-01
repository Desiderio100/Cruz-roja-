// Ficha médica digital · Copia editable de la ficha.
//
// Las pantallas editan un `BorradorFicha` (un struct, no la base): así "Cancelar" no cambia
// nada, las reglas se prueban sin base de datos, y la base solo se toca al guardar
// (`aplicar(a:en:)`). Los números (peso, estatura) se editan como texto y se convierten al guardar.

import Foundation
import SwiftData

struct AlergiaBorrador: Identifiable, Equatable {
    var id = UUID()
    var categoria: CategoriaAlergia = .medicamento
    var nombre = ""
    var gravedad: GravedadAlergia = .desconocida
    var reaccion = ""
}

struct MedicamentoBorrador: Identifiable, Equatable {
    var id = UUID()
    var nombre = ""
    var dosis = ""
    var frecuencia = ""
}

struct ContactoBorrador: Identifiable, Equatable {
    var id = UUID()
    var nombre = ""
    var parentesco: Parentesco?
    var telefonoPrincipal = ""
    var telefonoSecundario = ""
    var recibeNotificaciones = true
}

struct BorradorFicha: Equatable {
    // Personal. Nombre y teléfono vienen de `Perfil`: el teléfono solo se muestra (se verificó por SMS).
    var nombre = ""
    var telefono = ""
    var fechaNacimiento: Date?
    var sexo: Sexo?
    var correo = ""
    var foto: Data?

    // Médica
    var tipoSangre: TipoSangre?
    var pesoTexto = ""
    var estaturaTexto = ""
    var embarazo: Embarazo?
    var donador: DonadorOrganos?
    var enfermedades = ListaRespondida<String>()
    var condiciones = ListaRespondida<String>()
    var discapacidades = ListaRespondida<String>()
    var cirugias = ListaRespondida<String>()
    var dispositivos = ListaRespondida<String>()
    var medicamentos = ListaRespondida<MedicamentoBorrador>()

    // Alergias y contactos
    var alergias = ListaRespondida<AlergiaBorrador>()
    var contactos: [ContactoBorrador] = []

    // Adicional
    var seguroMedico = ""
    var numeroPoliza = ""
    var hospitalPreferencia = ""
    var medicoCabecera = ""
    var telefonoMedico = ""
    var idiomaPreferido = ""
    var observaciones = ""

    // Privacidad
    var compartirConPersonal = false
    var protegerConFaceID = false

    init(nombre: String = "", telefono: String = "") {
        self.nombre = nombre
        self.telefono = telefono
    }

    // MARK: Leer de la base

    /// Copia de una ficha guardada (o una vacía si `ficha` es nil).
    init(desde ficha: FichaMedica?, nombre: String, telefono: String) {
        self.init(nombre: nombre, telefono: telefono)
        guard let ficha else { return }
        fechaNacimiento = ficha.fechaNacimiento
        sexo = ficha.sexoRaw.flatMap(Sexo.init(rawValue:))
        correo = ficha.correo ?? ""
        foto = ficha.foto
        tipoSangre = ficha.tipoSangreRaw.flatMap(TipoSangre.init(rawValue:))
        pesoTexto = ficha.pesoKg.map(Self.textoNumero) ?? ""
        estaturaTexto = ficha.estaturaCm.map(Self.textoNumero) ?? ""
        embarazo = ficha.embarazoRaw.flatMap(Embarazo.init(rawValue:))
        donador = ficha.donadorRaw.flatMap(DonadorOrganos.init(rawValue:))
        enfermedades = Self.lista(ficha.enfermedadesEstadoRaw, ficha.enfermedades)
        condiciones = Self.lista(ficha.condicionesEstadoRaw, ficha.condiciones)
        discapacidades = Self.lista(ficha.discapacidadesEstadoRaw, ficha.discapacidades)
        cirugias = Self.lista(ficha.cirugiasEstadoRaw, ficha.cirugias)
        dispositivos = Self.lista(ficha.dispositivosEstadoRaw, ficha.dispositivos)
        medicamentos = ListaRespondida(
            estado: Self.estado(ficha.medicamentosEstadoRaw),
            elementos: ficha.medicamentos.sorted { $0.orden < $1.orden }.map {
                MedicamentoBorrador(nombre: $0.nombre, dosis: $0.dosis ?? "", frecuencia: $0.frecuencia ?? "")
            })
        alergias = ListaRespondida(
            estado: Self.estado(ficha.alergiasEstadoRaw),
            elementos: ficha.alergias.sorted { $0.orden < $1.orden }.map {
                AlergiaBorrador(categoria: CategoriaAlergia(rawValue: $0.categoriaRaw) ?? .otra, nombre: $0.nombre,
                                gravedad: GravedadAlergia(rawValue: $0.gravedadRaw) ?? .desconocida,
                                reaccion: $0.reaccion ?? "")
            })
        contactos = ficha.contactos.sorted { $0.orden < $1.orden }.map {
            ContactoBorrador(nombre: $0.nombre, parentesco: $0.parentescoRaw.flatMap(Parentesco.init(rawValue:)),
                             telefonoPrincipal: $0.telefonoPrincipal, telefonoSecundario: $0.telefonoSecundario ?? "",
                             recibeNotificaciones: $0.recibeNotificaciones)
        }
        seguroMedico = ficha.seguroMedico ?? ""
        numeroPoliza = ficha.numeroPoliza ?? ""
        hospitalPreferencia = ficha.hospitalPreferencia ?? ""
        medicoCabecera = ficha.medicoCabecera ?? ""
        telefonoMedico = ficha.telefonoMedico ?? ""
        idiomaPreferido = ficha.idiomaPreferido ?? ""
        observaciones = ficha.observaciones ?? ""
        compartirConPersonal = ficha.compartirConPersonal
        protegerConFaceID = ficha.protegerConFaceID
    }

    // MARK: Guardar en la base

    /// Copia el borrador a la ficha. Los elementos de las listas se reemplazan completos.
    /// Llama esto solo si `ReglasFicha.errores(de:)` está vacío.
    func aplicar(a ficha: FichaMedica, en contexto: ModelContext, ahora: Date = .now) {
        ficha.fechaNacimiento = fechaNacimiento
        ficha.sexoRaw = sexo?.rawValue
        ficha.correo = Self.limpio(correo)
        ficha.foto = foto
        ficha.tipoSangreRaw = tipoSangre?.rawValue
        ficha.pesoKg = ReglasFicha.numero(pesoTexto)
        ficha.estaturaCm = ReglasFicha.numero(estaturaTexto)
        ficha.embarazoRaw = embarazo?.rawValue
        ficha.donadorRaw = donador?.rawValue

        (ficha.enfermedadesEstadoRaw, ficha.enfermedades) = Self.guardable(enfermedades)
        (ficha.condicionesEstadoRaw, ficha.condiciones) = Self.guardable(condiciones)
        (ficha.discapacidadesEstadoRaw, ficha.discapacidades) = Self.guardable(discapacidades)
        (ficha.cirugiasEstadoRaw, ficha.cirugias) = Self.guardable(cirugias)
        (ficha.dispositivosEstadoRaw, ficha.dispositivos) = Self.guardable(dispositivos)

        ficha.medicamentos.forEach(contexto.delete)
        ficha.medicamentosEstadoRaw = medicamentos.estadoEfectivo.rawValue
        ficha.medicamentos = medicamentos.elementos.enumerated().map { i, m in
            MedicamentoFicha(nombre: m.nombre.trimmingCharacters(in: .whitespacesAndNewlines),
                             dosis: Self.limpio(m.dosis), frecuencia: Self.limpio(m.frecuencia), orden: i)
        }

        ficha.alergias.forEach(contexto.delete)
        ficha.alergiasEstadoRaw = alergias.estadoEfectivo.rawValue
        ficha.alergias = alergias.elementos.enumerated().map { i, a in
            AlergiaFicha(categoria: a.categoria, nombre: a.nombre.trimmingCharacters(in: .whitespacesAndNewlines),
                         gravedad: a.gravedad, reaccion: Self.limpio(a.reaccion), orden: i)
        }

        ficha.contactos.forEach(contexto.delete)
        ficha.contactos = contactos.enumerated().map { i, c in
            ContactoEmergenciaFicha(nombre: c.nombre.trimmingCharacters(in: .whitespacesAndNewlines),
                                    parentesco: c.parentesco,
                                    telefonoPrincipal: ReglasFicha.limpiarTelefono(c.telefonoPrincipal),
                                    telefonoSecundario: Self.limpio(ReglasFicha.limpiarTelefono(c.telefonoSecundario)),
                                    recibeNotificaciones: c.recibeNotificaciones, orden: i)
        }

        ficha.seguroMedico = Self.limpio(seguroMedico)
        ficha.numeroPoliza = Self.limpio(numeroPoliza)
        ficha.hospitalPreferencia = Self.limpio(hospitalPreferencia)
        ficha.medicoCabecera = Self.limpio(medicoCabecera)
        ficha.telefonoMedico = Self.limpio(ReglasFicha.limpiarTelefono(telefonoMedico))
        ficha.idiomaPreferido = Self.limpio(idiomaPreferido)
        ficha.observaciones = Self.limpio(observaciones)

        // La fecha del consentimiento cambia solo cuando la persona lo da o lo retira.
        if ficha.compartirConPersonal != compartirConPersonal || ficha.consentimientoFecha == nil {
            ficha.consentimientoFecha = compartirConPersonal ? ahora : nil
        }
        ficha.compartirConPersonal = compartirConPersonal
        ficha.protegerConFaceID = protegerConFaceID
        ficha.actualizadaEn = ahora
    }

    // MARK: Ayudas

    /// Texto sin espacios de más, o nil si quedó vacío (nil = "no proporcionado").
    static func limpio(_ texto: String) -> String? {
        let t = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    private static func estado(_ raw: String) -> EstadoRespuesta {
        EstadoRespuesta(rawValue: raw) ?? .sinResponder
    }

    private static func lista(_ raw: String, _ elementos: [String]) -> ListaRespondida<String> {
        ListaRespondida(estado: estado(raw), elementos: elementos)
    }

    private static func guardable(_ lista: ListaRespondida<String>) -> (String, [String]) {
        let elementos = lista.elementos.compactMap(limpio)
        let ajustada = ListaRespondida(estado: lista.estado, elementos: elementos)
        return (ajustada.estadoEfectivo.rawValue, elementos)
    }

    /// 72.0 → "72"; 72.5 → "72.5" (para volver a mostrar el número en el campo).
    private static func textoNumero(_ valor: Double) -> String {
        valor.rounded() == valor ? String(Int(valor)) : String(valor)
    }
}
