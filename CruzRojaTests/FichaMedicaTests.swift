//
//  FichaMedicaTests.swift
//  Pruebas de la ficha médica digital: reglas, guardado (SwiftData en memoria), edición,
//  borrado, omitir todo y compatibilidad con quien ya usaba la app.
//  Todos los datos son INVENTADOS. No usan internet, el Llavero ni la base real del teléfono.
//

import Foundation
import SwiftData
import Testing
@testable import CruzRoja

@Suite("Ficha médica digital")
@MainActor
struct FichaMedicaTests {

    // MARK: Ayudas

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Monterrey")!
        return c
    }()

    private static func fecha(_ a: Int, _ m: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: a, month: m, day: d, hour: 12))!
    }

    private static let hoy = fecha(2026, 11, 26)

    /// Una ficha con todo lleno, con datos de ejemplo (no son de una persona real).
    private static func borradorCompleto() -> BorradorFicha {
        var b = BorradorFicha(nombre: "Persona de Prueba", telefono: "+528100000000")
        b.fechaNacimiento = fecha(1990, 5, 10)
        b.sexo = .prefieroNoDecir
        b.correo = "prueba@ejemplo.invalid"
        b.tipoSangre = .oPositivo
        b.pesoTexto = "72,5"
        b.estaturaTexto = "170"
        b.embarazo = .noAplica
        b.donador = .si
        b.enfermedades.agregar("Enfermedad de ejemplo")
        b.condiciones.marcar(.ninguna)
        b.discapacidades.marcar(.desconozco)
        b.cirugias.agregar("Cirugía de ejemplo (2010)")
        b.dispositivos.marcar(.ninguna)
        b.medicamentos.agregar(MedicamentoBorrador(nombre: "Medicamento A", dosis: "10 mg", frecuencia: "Cada 12 horas"))
        b.alergias.agregar(AlergiaBorrador(categoria: .medicamento, nombre: "Alergia A", gravedad: .leve, reaccion: "Ronchas"))
        b.alergias.agregar(AlergiaBorrador(categoria: .alimento, nombre: "Alergia B", gravedad: .anafilaxia))
        b.contactos = [ContactoBorrador(nombre: "Contacto de Prueba", parentesco: .amistad,
                                        telefonoPrincipal: "81 0000 0001", telefonoSecundario: "",
                                        recibeNotificaciones: true)]
        b.seguroMedico = "Seguro de ejemplo"
        b.numeroPoliza = "0000"
        b.hospitalPreferencia = "Hospital de ejemplo"
        b.medicoCabecera = "Médico de Prueba"
        b.telefonoMedico = "8100000002"
        b.idiomaPreferido = "Español"
        b.observaciones = "Observación de ejemplo"
        b.compartirConPersonal = true
        return b
    }

    private func contexto() -> ModelContext {
        ModelContext(AlmacenFichaMedica.contenedorEnMemoria())
    }

    private func cuenta<T: PersistentModel>(_ tipo: T.Type, en contexto: ModelContext) -> Int {
        (try? contexto.fetchCount(FetchDescriptor<T>())) ?? -1
    }

    // MARK: Edad

    @Test("La edad se calcula sola y cambia el día del cumpleaños")
    func edad() {
        let nacimiento = Self.fecha(2000, 6, 15)
        #expect(ReglasFicha.edad(nacimiento: nacimiento, hoy: Self.fecha(2026, 6, 14), calendario: Self.calendario) == 25)
        #expect(ReglasFicha.edad(nacimiento: nacimiento, hoy: Self.fecha(2026, 6, 15), calendario: Self.calendario) == 26)
        #expect(ReglasFicha.edad(nacimiento: Self.fecha(2030, 1, 1), hoy: Self.hoy, calendario: Self.calendario) == nil)
        #expect(ReglasFicha.edad(nacimiento: nil) == nil)
    }

    // MARK: Validación

    @Test("Una ficha vacía no tiene errores: todo es opcional")
    func fichaVaciaEsValida() {
        #expect(ReglasFicha.errores(de: BorradorFicha(), hoy: Self.hoy).isEmpty)
        #expect(ReglasFicha.errores(de: BorradorFicha(nombre: "Persona de Prueba", telefono: "8100000000"), hoy: Self.hoy).isEmpty)
    }

    @Test("Marca solo lo que está escrito mal")
    func errores() {
        var b = BorradorFicha()
        b.correo = "sin-arroba"
        b.pesoTexto = "900"
        b.estaturaTexto = "abc"
        b.telefonoMedico = "123"
        b.fechaNacimiento = Self.fecha(2030, 1, 1)
        let e = ReglasFicha.errores(de: b, hoy: Self.hoy)
        #expect(e[.correo] != nil)
        #expect(e[.peso] != nil)
        #expect(e[.estatura] != nil)
        #expect(e[.telefonoMedico] != nil)
        #expect(e[.fechaNacimiento] != nil)
        #expect(ReglasFicha.errores(de: b, en: .datosMedicos, hoy: Self.hoy).count == 2)
    }

    @Test("Acepta peso con coma o punto y la ficha completa de ejemplo")
    func numerosYFichaCompleta() {
        #expect(ReglasFicha.numero("72,5") == 72.5)
        #expect(ReglasFicha.numero("72.5") == 72.5)
        #expect(ReglasFicha.numero(" ") == nil)
        #expect(ReglasFicha.errores(de: Self.borradorCompleto(), hoy: Self.hoy).isEmpty)
    }

    @Test("Un contacto necesita nombre y un teléfono principal válido")
    func contactos() {
        #expect(ReglasFicha.errorContacto(ContactoBorrador(nombre: "Contacto", telefonoPrincipal: "8100000001")) == nil)
        #expect(ReglasFicha.errorContacto(ContactoBorrador(nombre: "", telefonoPrincipal: "8100000001")) != nil)
        #expect(ReglasFicha.errorContacto(ContactoBorrador(nombre: "Contacto", telefonoPrincipal: "12")) != nil)
        #expect(ReglasFicha.errorContacto(ContactoBorrador(nombre: "Contacto", telefonoPrincipal: "8100000001",
                                                           telefonoSecundario: "99")) != nil)
    }

    // MARK: Listas: no contestó, no tiene, no sabe

    @Test("Ninguna y No lo sé se distinguen de no contestar")
    func estadosDeLista() {
        var lista = ListaRespondida<String>()
        #expect(lista.estadoEfectivo == .sinResponder)
        lista.agregar("Algo")
        #expect(lista.estadoEfectivo == .conDatos)
        lista.marcar(.ninguna)                       // contradice la lista: la borra
        #expect(lista.elementos.isEmpty && lista.estadoEfectivo == .ninguna)
        lista.marcar(.desconozco)
        #expect(lista.estadoEfectivo == .desconozco && lista.respondida)
        lista.agregar("Algo")
        lista.quitar(en: 0)                          // se quitó lo último: vuelve a sin contestar
        #expect(lista.estadoEfectivo == .sinResponder && !lista.respondida)
    }

    // MARK: Cuánto está completa

    @Test("El porcentaje cuenta nombre y teléfono, y cuenta No tengo / No lo sé como contestado")
    func completitud() {
        let soloCuenta = BorradorFicha(nombre: "Persona de Prueba", telefono: "8100000000")
        #expect(ReglasFicha.porcentaje(de: soloCuenta) == 8)      // 2 de 25
        var conRespuestas = soloCuenta
        conRespuestas.alergias.marcar(.ninguna)
        conRespuestas.enfermedades.marcar(.desconozco)
        #expect(ReglasFicha.porcentaje(de: conRespuestas) == 16)  // 4 de 25
        #expect(ReglasFicha.porcentaje(de: Self.borradorCompleto()) == 100)
    }

    // MARK: Guardar, leer, editar y borrar

    @Test("Lo guardado se vuelve a leer igual (la ficha sobrevive a cerrar la app)")
    func guardarYLeer() throws {
        let contexto = contexto()
        #expect(AlmacenFichaMedica.ficha(en: contexto) == nil)       // usuario sin ficha: no pasa nada
        let original = Self.borradorCompleto()
        try AlmacenFichaMedica.guardar(original, en: contexto, ahora: Self.hoy)

        let ficha = try #require(AlmacenFichaMedica.ficha(en: contexto))
        #expect(ficha.pesoKg == 72.5)
        #expect(ficha.telefonoMedico == "8100000002")
        #expect(ficha.actualizadaEn == Self.hoy)
        #expect(ficha.consentimientoFecha == Self.hoy)

        let leido = BorradorFicha(desde: ficha, nombre: original.nombre, telefono: original.telefono)
        #expect(leido.tipoSangre == .oPositivo)
        #expect(leido.pesoTexto == "72.5")
        #expect(leido.estaturaTexto == "170")
        #expect(leido.condiciones.estadoEfectivo == .ninguna)
        #expect(leido.discapacidades.estadoEfectivo == .desconozco)
        #expect(leido.enfermedades.elementos == ["Enfermedad de ejemplo"])
        #expect(leido.alergias.elementos.map(\.nombre) == ["Alergia A", "Alergia B"])
        #expect(leido.alergias.elementos.map(\.gravedad) == [.leve, .anafilaxia])
        #expect(leido.medicamentos.elementos.first?.frecuencia == "Cada 12 horas")
        #expect(leido.contactos.first?.telefonoPrincipal == "8100000001")
        #expect(leido.observaciones == "Observación de ejemplo")
        #expect(ReglasFicha.porcentaje(de: leido) == 100)
    }

    @Test("Editar reemplaza las listas sin dejar registros sueltos y no duplica la ficha")
    func editar() throws {
        let contexto = contexto()
        try AlmacenFichaMedica.guardar(Self.borradorCompleto(), en: contexto)
        let ficha = try #require(AlmacenFichaMedica.ficha(en: contexto))

        var b = BorradorFicha(desde: ficha, nombre: "Persona de Prueba", telefono: "")
        b.alergias.quitar(en: 0)
        b.contactos.append(ContactoBorrador(nombre: "Otro Contacto", telefonoPrincipal: "8100000003"))
        b.medicamentos.marcar(.ninguna)
        b.compartirConPersonal = false
        try AlmacenFichaMedica.guardar(b, en: contexto)

        #expect(cuenta(FichaMedica.self, en: contexto) == 1)
        #expect(cuenta(AlergiaFicha.self, en: contexto) == 1)
        #expect(cuenta(MedicamentoFicha.self, en: contexto) == 0)
        #expect(cuenta(ContactoEmergenciaFicha.self, en: contexto) == 2)
        let editada = try #require(AlmacenFichaMedica.ficha(en: contexto))
        #expect(editada.medicamentosEstadoRaw == EstadoRespuesta.ninguna.rawValue)
        #expect(editada.consentimientoFecha == nil)                 // retiró el consentimiento
    }

    @Test("Borrar la ficha borra también alergias, medicamentos y contactos")
    func borrar() throws {
        let contexto = contexto()
        try AlmacenFichaMedica.guardar(Self.borradorCompleto(), en: contexto)
        try AlmacenFichaMedica.eliminar(en: contexto)
        #expect(AlmacenFichaMedica.ficha(en: contexto) == nil)
        #expect(cuenta(AlergiaFicha.self, en: contexto) == 0)
        #expect(cuenta(MedicamentoFicha.self, en: contexto) == 0)
        #expect(cuenta(ContactoEmergenciaFicha.self, en: contexto) == 0)
    }

    // MARK: Asistente

    @Test("Omitir todas las secciones no guarda nada")
    func omitirTodo() {
        let contexto = contexto()
        let vm = AsistenteFichaViewModel(modo: .registro, ficha: nil, nombre: "Persona de Prueba", telefono: "8100000000")
        for _ in PasoFicha.allCases { vm.omitirPaso() }
        #expect(vm.esUltimoPaso)
        #expect(AlmacenFichaMedica.ficha(en: contexto) == nil)
    }

    @Test("Guardar sin llenar nada funciona: todo queda como no proporcionado")
    func guardarVacio() throws {
        let contexto = contexto()
        let vm = AsistenteFichaViewModel(modo: .registro, ficha: nil, nombre: "Persona de Prueba", telefono: "8100000000")
        #expect(vm.guardar(en: contexto, actualizarNombre: { _ in Issue.record("no debió cambiar el nombre") }))
        let ficha = try #require(AlmacenFichaMedica.ficha(en: contexto))
        #expect(ficha.tipoSangreRaw == nil)
        #expect(ficha.alergiasEstadoRaw == EstadoRespuesta.sinResponder.rawValue)
        #expect(ficha.contactos.isEmpty)
        #expect(!ficha.compartirConPersonal)                      // el consentimiento empieza apagado
    }

    @Test("Continuar se detiene con un dato inválido; Omitir esta sección lo deshace y sigue")
    func continuarYOmitir() {
        let vm = AsistenteFichaViewModel(modo: .edicion, ficha: nil, nombre: "Persona de Prueba", telefono: "")
        vm.borrador.correo = "sin-arroba"
        #expect(!vm.continuar())
        #expect(vm.paso == .personal)
        #expect(vm.error(.correo) != nil)
        vm.omitirPaso()
        #expect(vm.paso == .datosMedicos)
        #expect(vm.borrador.correo.isEmpty)
        #expect(!vm.hayCambios)
    }

    @Test("Al guardar con un error lleva al paso que lo tiene y no guarda")
    func guardarConError() {
        let contexto = contexto()
        let vm = AsistenteFichaViewModel(modo: .edicion, ficha: nil, nombre: "Persona de Prueba", telefono: "",
                                         paso: .privacidad)
        vm.borrador.estaturaTexto = "5"
        #expect(!vm.guardar(en: contexto, actualizarNombre: { _ in }))
        #expect(vm.paso == .datosMedicos)
        #expect(AlmacenFichaMedica.ficha(en: contexto) == nil)
    }

    @Test("Si la persona corrige su nombre, se actualiza el de la cuenta")
    func corregirNombre() {
        let vm = AsistenteFichaViewModel(modo: .edicion, ficha: nil, nombre: "Persona", telefono: "")
        vm.borrador.nombre = "Persona de Prueba"
        var nuevoNombre: String?
        #expect(vm.guardar(en: contexto(), actualizarNombre: { nuevoNombre = $0 }))
        #expect(nuevoNombre == "Persona de Prueba")
    }

    // MARK: Cómo se muestra

    @Test("La ficha distingue no proporcionado, no lo sabe y ninguna")
    func presentacion() {
        var b = BorradorFicha(nombre: "Persona de Prueba", telefono: "")
        #expect(PresentacionFicha(borrador: b).tipoSangre == .noProporcionado)
        #expect(PresentacionFicha(borrador: b).estado(b.alergias, ninguna: "Ninguna") == .noProporcionado)
        b.tipoSangre = .desconozco
        b.alergias.marcar(.ninguna)
        #expect(PresentacionFicha(borrador: b).tipoSangre == .desconozco)
        #expect(PresentacionFicha(borrador: b).estado(b.alergias, ninguna: "Ninguna") == .ninguna("Ninguna"))
        b.tipoSangre = .abNegativo
        #expect(PresentacionFicha(borrador: b).tipoSangre == .valor("AB−"))

        let completa = PresentacionFicha(borrador: Self.borradorCompleto(), hoy: Self.hoy)
        #expect(completa.nombreYEdad == "Persona de Prueba, 36 años")
        #expect(completa.hayAlergiaImportante)
        #expect(completa.alergiasOrdenadas.first?.nombre == "Alergia B")   // la anafilaxia va primero
        #expect(completa.peso == .valor("72.5 kg"))
    }

    // MARK: Face ID

    private struct AutenticadorFalso: Autenticador {
        let acepta: Bool
        func biometria() -> TipoBiometria { .faceID }
        func autenticar(motivo: String) async -> Bool { acepta }
    }

    @Test("Con Face ID activado, la ficha solo se abre si la persona se autentica")
    func candado() async throws {
        let contexto = contexto()
        var b = Self.borradorCompleto()
        b.protegerConFaceID = true
        let ficha = try AlmacenFichaMedica.guardar(b, en: contexto)

        let rechazada = MiFichaViewModel(autenticador: AutenticadorFalso(acepta: false))
        #expect(rechazada.necesitaDesbloqueo(ficha))
        await rechazada.desbloquear()
        #expect(rechazada.necesitaDesbloqueo(ficha))

        let aceptada = MiFichaViewModel(autenticador: AutenticadorFalso(acepta: true))
        await aceptada.desbloquear()
        #expect(!aceptada.necesitaDesbloqueo(ficha))
        aceptada.bloquear()
        #expect(aceptada.necesitaDesbloqueo(ficha))

        #expect(!MiFichaViewModel(autenticador: AutenticadorFalso(acepta: false)).necesitaDesbloqueo(nil))
    }

    // MARK: Usuarios existentes

    @Test("Quien ya estaba registrado no ve el asistente: entra a la app como siempre")
    func usuarioExistente() throws {
        let nombre = "pruebas.ficha.\(UUID().uuidString)"
        let almacen = try #require(UserDefaults(suiteName: nombre))
        defer { almacen.removePersistentDomain(forName: nombre) }
        almacen.set(true, forKey: "registro.listo")
        almacen.set(true, forKey: "registro.permisosListos")

        let sesion = SesionUsuario(almacen: almacen)
        #expect(sesion.registroListo && sesion.fichaOfrecida && sesion.permisosListos)
    }

    @Test("Un registro nuevo pasa por la ficha; al omitirla o guardarla ya no vuelve a salir")
    func registroNuevo() throws {
        let nombre = "pruebas.ficha.\(UUID().uuidString)"
        let almacen = try #require(UserDefaults(suiteName: nombre))
        defer { almacen.removePersistentDomain(forName: nombre) }
        almacen.set(true, forKey: "registro.listo")
        almacen.set(false, forKey: "registro.fichaOfrecida")      // así lo deja registrar()

        let sesion = SesionUsuario(almacen: almacen)
        #expect(!sesion.fichaOfrecida)
        sesion.terminarFicha()
        #expect(sesion.fichaOfrecida)
        #expect(SesionUsuario(almacen: almacen).fichaOfrecida)    // sigue así al volver a abrir la app
    }
}
