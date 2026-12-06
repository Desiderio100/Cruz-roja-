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
    var reaccion = ""
}

struct MedicamentoBorrador: Identifiable, Equatable {
    var id = UUID()
    var nombre = ""
    var dosis = ""
    var frecuencia = ""
    var recordatorio = false
    var horas: [Int] = []

    var horasTexto: String {
        horas.sorted().map(Self.textoHora).joined(separator: ", ")
    }

    var horasRaw: String {
        horas.sorted().map { String($0) }.joined(separator: ",")
    }

    static func leerHoras(_ raw: String) -> [Int] {
        raw.split(separator: ",").compactMap { Int($0) }.filter { (0..<1440).contains($0) }.sorted()
    }

    static func textoHora(_ minutos: Int) -> String {
        String(format: "%d:%02d", minutos / 60, minutos % 60)
    }
}

struct ContactoBorrador: Identifiable, Equatable {
    var id = UUID()
    var nombre = ""
    var parentesco: Parentesco?
    var telefonoPrincipal = ""
    var telefonoSecundario = ""
}

struct BorradorFicha: Equatable {
    // Personal. Nombre y teléfono vienen de `Perfil`: el teléfono solo se muestra (se verificó por SMS).
    var nombre = ""
    var telefono = ""
    var sexo: Sexo?

    // Médica
    var tipoSangre: TipoSangre?
    var pesoTexto = ""
    var estaturaTexto = ""
    var enfermedades = ListaRespondida<String>()
    var condiciones = ListaRespondida<String>()
    var discapacidades = ListaRespondida<String>()
    var medicamentos = ListaRespondida<MedicamentoBorrador>()

    // Alergias y contactos
    var alergias = ListaRespondida<AlergiaBorrador>()
    var contactos: [ContactoBorrador] = []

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
        sexo = ficha.sexoRaw.flatMap(Sexo.init(guardado:))
        tipoSangre = ficha.tipoSangreRaw.flatMap(TipoSangre.init(rawValue:))
        pesoTexto = ficha.pesoKg.map(Self.textoNumero) ?? ""
        estaturaTexto = ficha.estaturaCm.map(Self.textoNumero) ?? ""
        enfermedades = Self.lista(ficha.enfermedadesEstadoRaw, ficha.enfermedades)
        condiciones = Self.lista(ficha.condicionesEstadoRaw, ficha.condiciones)
        discapacidades = Self.lista(ficha.discapacidadesEstadoRaw, ficha.discapacidades)
        let estadoMedicamentos = Self.estado(ficha.medicamentosEstadoRaw)
        medicamentos = ListaRespondida(
            estado: estadoMedicamentos == .desconozco ? .sinResponder : estadoMedicamentos,
            elementos: ficha.medicamentos.sorted { $0.orden < $1.orden }.map {
                let horas = MedicamentoBorrador.leerHoras($0.horasRaw)
                return MedicamentoBorrador(nombre: $0.nombre, dosis: $0.dosis ?? "", frecuencia: $0.frecuencia ?? "",
                                           recordatorio: $0.recordatorioActivo && !horas.isEmpty, horas: horas)
            })
        let estadoAlergias = Self.estado(ficha.alergiasEstadoRaw)
        alergias = ListaRespondida(
            estado: estadoAlergias == .desconozco ? .sinResponder : estadoAlergias,
            elementos: ficha.alergias.sorted { $0.orden < $1.orden }.compactMap { a in
                CategoriaAlergia(rawValue: a.categoriaRaw).map {
                    AlergiaBorrador(categoria: $0, nombre: a.nombre, reaccion: a.reaccion ?? "")
                }
            })
        contactos = ficha.contactos.sorted { $0.orden < $1.orden }.map {
            ContactoBorrador(nombre: $0.nombre, parentesco: $0.parentescoRaw.flatMap(Parentesco.init(rawValue:)),
                             telefonoPrincipal: $0.telefonoPrincipal, telefonoSecundario: $0.telefonoSecundario ?? "")
        }
        compartirConPersonal = ficha.compartirConPersonal
        protegerConFaceID = ficha.protegerConFaceID
    }

    // MARK: Guardar en la base

    /// Copia el borrador a la ficha. Los elementos de las listas se reemplazan completos.
    /// Llama esto solo si `ReglasFicha.errores(de:)` está vacío.
    func aplicar(a ficha: FichaMedica, en contexto: ModelContext, ahora: Date = .now) {
        ficha.sexoRaw = sexo?.rawValue
        ficha.tipoSangreRaw = tipoSangre?.rawValue
        ficha.pesoKg = ReglasFicha.numero(pesoTexto)
        ficha.estaturaCm = ReglasFicha.numero(estaturaTexto)

        (ficha.enfermedadesEstadoRaw, ficha.enfermedades) = Self.guardable(enfermedades)
        (ficha.condicionesEstadoRaw, ficha.condiciones) = Self.guardable(condiciones)
        (ficha.discapacidadesEstadoRaw, ficha.discapacidades) = Self.guardable(discapacidades)

        ficha.medicamentos.forEach(contexto.delete)
        ficha.medicamentosEstadoRaw = medicamentos.estadoEfectivo.rawValue
        ficha.medicamentos = medicamentos.elementos.enumerated().map { i, m in
            MedicamentoFicha(nombre: m.nombre.trimmingCharacters(in: .whitespacesAndNewlines),
                             dosis: Self.limpio(m.dosis), frecuencia: Self.limpio(m.frecuencia), orden: i,
                             recordatorioActivo: m.recordatorio && !m.horas.isEmpty,
                             horasRaw: m.recordatorio ? m.horasRaw : "")
        }

        ficha.alergias.forEach(contexto.delete)
        ficha.alergiasEstadoRaw = alergias.estadoEfectivo.rawValue
        ficha.alergias = alergias.elementos.enumerated().map { i, a in
            AlergiaFicha(categoria: a.categoria, nombre: a.nombre.trimmingCharacters(in: .whitespacesAndNewlines),
                         gravedad: .desconocida, reaccion: Self.limpio(a.reaccion), orden: i)
        }

        ficha.contactos.forEach(contexto.delete)
        ficha.contactos = contactos.enumerated().map { i, c in
            ContactoEmergenciaFicha(nombre: c.nombre.trimmingCharacters(in: .whitespacesAndNewlines),
                                    parentesco: c.parentesco,
                                    telefonoPrincipal: ReglasFicha.limpiarTelefono(c.telefonoPrincipal),
                                    telefonoSecundario: Self.limpio(ReglasFicha.limpiarTelefono(c.telefonoSecundario)),
                                    orden: i)
        }

        // "Información adicional" ya no se pregunta: si quedó algo de antes, se borra al guardar.
        ficha.fechaNacimiento = nil
        ficha.correo = nil
        ficha.foto = nil
        ficha.embarazoRaw = nil
        ficha.donadorRaw = nil
        ficha.cirugiasEstadoRaw = EstadoRespuesta.sinResponder.rawValue
        ficha.cirugias = []
        ficha.dispositivosEstadoRaw = EstadoRespuesta.sinResponder.rawValue
        ficha.dispositivos = []
        ficha.seguroMedico = nil
        ficha.numeroPoliza = nil
        ficha.hospitalPreferencia = nil
        ficha.medicoCabecera = nil
        ficha.telefonoMedico = nil
        ficha.idiomaPreferido = nil
        ficha.observaciones = nil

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
