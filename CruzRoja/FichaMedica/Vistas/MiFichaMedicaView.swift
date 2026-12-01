// Ficha médica digital · "Mi ficha médica" (desde Mi perfil).
// Muestra la ficha organizada: primero lo que un paramédico necesita ver rápido.
// Funciona sin internet (todo está en el teléfono).

import SwiftData
import SwiftUI

struct MiFichaMedicaView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.scenePhase) private var fase
    @Query(sort: \FichaMedica.creadaEn) private var fichas: [FichaMedica]
    @State private var vm = MiFichaViewModel()
    @State private var editando: PasoFicha?
    @State private var confirmarBorrado = false

    private var ficha: FichaMedica? { fichas.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if vm.necesitaDesbloqueo(ficha) {
                    bloqueada
                } else if let ficha {
                    ContenidoFicha(ficha: ficha, presentacion: PresentacionFicha(
                        borrador: BorradorFicha(desde: ficha, nombre: Perfil.nombre, telefono: Perfil.telefono)),
                                   editar: { editando = $0 })
                    acciones
                } else {
                    sinFicha
                }
            }
            .padding(.horizontal, Medida.margen)
            .padding(.bottom, 24)
        }
        .pantalla("Mi ficha médica", grande: false)
        .task(id: ficha?.protegerConFaceID) {
            if vm.necesitaDesbloqueo(ficha) { await vm.desbloquear() }
        }
        .onChange(of: fase) { _, nueva in
            // Si la app se va al fondo, la ficha protegida se vuelve a cerrar.
            if nueva == .background { vm.bloquear() }
        }
        .fullScreenCover(item: $editando) { paso in
            AsistenteFichaView(modo: .edicion, pasoInicial: paso) { editando = nil }
        }
        .confirmationDialog("¿Borrar tu ficha médica?", isPresented: $confirmarBorrado, titleVisibility: .visible) {
            Button("Borrar ficha médica", role: .destructive) { vm.eliminar(en: contexto) }
        } message: {
            Text("Se borra toda la información médica de este iPhone. Tu cuenta, tu nombre y tu teléfono se quedan.")
        }
        .alert("No se pudo borrar", isPresented: Binding(get: { vm.errorAlBorrar != nil },
                                                          set: { if !$0 { vm.errorAlBorrar = nil } })) {
            Button("Aceptar", role: .cancel) { }
        } message: {
            Text(vm.errorAlBorrar ?? "")
        }
    }

    private var bloqueada: some View {
        VStack(spacing: 16) {
            Image(systemName: vm.biometria.icono)
                .font(.system(size: 48))
                .foregroundStyle(Color.rojoCruzRoja)
            Text("Tu ficha está protegida").font(.title3.bold())
            Text("Desbloquéala con \(vm.biometria.nombre) para verla.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                Task { await vm.desbloquear() }
            } label: {
                if vm.autenticando { ProgressView().tint(.white) } else { Text("Desbloquear") }
            }
            .buttonStyle(BotonRojo())
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var sinFicha: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Aún no tienes ficha médica", systemImage: "heart.text.square")
                .font(.headline)
            Text("Es opcional. Si la llenas, los paramédicos pueden saber tu tipo de sangre, tus alergias, tus medicamentos y a quién llamar. Pedir ayuda funciona igual sin ella.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button { editando = .personal } label: { Label("Crear mi ficha", systemImage: "plus") }
                .buttonStyle(BotonRojo())
        }
        .tarjeta()
    }

    private var acciones: some View {
        VStack(spacing: 10) {
            Button { editando = .personal } label: { Label("Editar mi ficha", systemImage: "pencil") }
                .buttonStyle(BotonRojo())
            Button("Borrar mi ficha médica", role: .destructive) { confirmarBorrado = true }
                .buttonStyle(BotonTexto())
        }
        .padding(.top, 4)
    }
}

// MARK: - Contenido

/// La ficha organizada (sin el desplazamiento ni las acciones). Internal para poder mostrarla
/// en otras pantallas y en pruebas.
struct ContenidoFicha: View {
    let ficha: FichaMedica
    let presentacion: PresentacionFicha
    let editar: (PasoFicha) -> Void

    private var b: BorradorFicha { presentacion.borrador }

    var body: some View {
        encabezado
        destacados
        alergias
        condiciones
        medicamentos
        contactos
        otrosDatos
        adicional
        privacidad
        AvisoNoVerificada()
    }

    // Nombre, edad, foto, cuánto está completa y cuándo se actualizó.
    private var encabezado: some View {
        HStack(spacing: 14) {
            FotoCircular(datos: b.foto, tamano: 72)
            VStack(alignment: .leading, spacing: 4) {
                Text(presentacion.nombreYEdad).font(.title3.bold())
                Text("Completa al \(ReglasFicha.porcentaje(de: b)) %")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.rojoCruzRoja)
                Text("Actualizada \(ficha.actualizadaEn.formatted(.dateTime.day().month(.wide).year().hour().minute().locale(Locale(identifier: "es_MX"))))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // Tipo de sangre y aviso de alergia grave, grandes y arriba.
    private var destacados: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Label("Tipo de sangre", systemImage: "drop.fill").font(.caption.bold())
                switch presentacion.tipoSangre {
                case .valor(let tipo):
                    Text(tipo).font(.largeTitle.bold()).foregroundStyle(Color.rojoCruzRoja)
                default:
                    EtiquetaEstado(dato: presentacion.tipoSangre).font(.subheadline)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
            .tarjeta()

            if presentacion.hayAlergiaImportante {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Alergia grave", systemImage: "exclamationmark.triangle.fill").font(.caption.bold())
                    Text(presentacion.alergiasOrdenadas.first?.nombre ?? "")
                        .font(.headline)
                        .lineLimit(2)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
                .padding()
                .background(Color.rojoCruzRoja, in: RoundedRectangle(cornerRadius: Medida.radio, style: .continuous))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var alergias: some View {
        SeccionFicha(titulo: "Alergias", icono: "allergens", paso: .alergias, editar: editar) {
            if let estado = presentacion.estado(b.alergias, ninguna: "Ninguna alergia conocida") {
                EtiquetaEstado(dato: estado).font(.subheadline)
            } else {
                ForEach(presentacion.alergiasOrdenadas) { a in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Image(systemName: a.categoria.icono)
                            Text(a.nombre).font(.headline)
                            Spacer()
                            Text(a.gravedad.nombre)
                                .font(.caption.bold())
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(a.gravedad.esImportante ? Color.rojoCruzRoja : Color.gray.opacity(0.25),
                                            in: Capsule())
                                .foregroundStyle(a.gravedad.esImportante ? Color.white : Color.primary)
                        }
                        Text(a.reaccion.isEmpty ? a.categoria.nombre : "\(a.categoria.nombre) · \(a.reaccion)")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var condiciones: some View {
        SeccionFicha(titulo: "Condiciones médicas", icono: "heart.text.square", paso: .condiciones, editar: editar) {
            ListaConEstado(titulo: "Enfermedades crónicas", lista: b.enfermedades, ninguna: "No tiene", presentacion: presentacion)
            ListaConEstado(titulo: "Condiciones preexistentes", lista: b.condiciones, ninguna: "No tiene", presentacion: presentacion)
            ListaConEstado(titulo: "Discapacidades", lista: b.discapacidades, ninguna: "No tiene", presentacion: presentacion)
            ListaConEstado(titulo: "Dispositivos médicos", lista: b.dispositivos, ninguna: "No usa", presentacion: presentacion)
            ListaConEstado(titulo: "Cirugías previas", lista: b.cirugias, ninguna: "Ninguna", presentacion: presentacion)
        }
    }

    private var medicamentos: some View {
        SeccionFicha(titulo: "Medicamentos actuales", icono: "pills", paso: .medicamentos, editar: editar) {
            if let estado = presentacion.estado(b.medicamentos, ninguna: "No toma ninguno") {
                EtiquetaEstado(dato: estado).font(.subheadline)
            } else {
                ForEach(b.medicamentos.elementos) { m in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(m.nombre).font(.headline)
                        let detalle = [m.dosis, m.frecuencia].filter { !$0.isEmpty }.joined(separator: " · ")
                        if !detalle.isEmpty { Text(detalle).font(.subheadline).foregroundStyle(.secondary) }
                    }
                }
            }
        }
    }

    private var contactos: some View {
        SeccionFicha(titulo: "Contactos de emergencia", icono: "person.2.fill", paso: .contactos, editar: editar) {
            if b.contactos.isEmpty {
                EtiquetaEstado(dato: .noProporcionado).font(.subheadline)
            } else {
                ForEach(b.contactos) { c in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.nombre).font(.headline)
                            Text([c.parentesco?.nombre, Telefono.paraMostrar(c.telefonoPrincipal)]
                                    .compactMap { $0 }.joined(separator: " · "))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Link(destination: Telefono.url(c.telefonoPrincipal)) {
                            Image(systemName: "phone.fill")
                                .frame(width: 44, height: 44)
                                .foregroundStyle(Color.rojoCruzRoja)
                        }
                        .accessibilityLabel("Llamar a \(c.nombre)")
                    }
                }
            }
        }
    }

    private var otrosDatos: some View {
        SeccionFicha(titulo: "Datos personales y médicos", icono: "person.text.rectangle", paso: .personal, editar: editar) {
            FilaDato(titulo: "Teléfono", dato: presentacion.texto(b.telefono))
            FilaDato(titulo: "Nacimiento", dato: presentacion.nacimiento)
            FilaDato(titulo: "Sexo", dato: presentacion.opcion(b.sexo?.nombre))
            FilaDato(titulo: "Correo", dato: presentacion.texto(b.correo))
            FilaDato(titulo: "Peso", dato: presentacion.peso)
            FilaDato(titulo: "Estatura", dato: presentacion.estatura)
            FilaDato(titulo: "Embarazo", dato: b.embarazo == .desconozco ? .desconozco : presentacion.opcion(b.embarazo?.nombre))
            FilaDato(titulo: "Donador de órganos", dato: presentacion.opcion(b.donador?.nombre))
        }
    }

    private var adicional: some View {
        SeccionFicha(titulo: "Información adicional", icono: "cross.case", paso: .adicional, editar: editar) {
            FilaDato(titulo: "Seguro médico", dato: presentacion.texto(b.seguroMedico))
            FilaDato(titulo: "Póliza", dato: presentacion.texto(b.numeroPoliza))
            FilaDato(titulo: "Hospital", dato: presentacion.texto(b.hospitalPreferencia))
            FilaDato(titulo: "Médico de cabecera", dato: presentacion.texto(b.medicoCabecera))
            FilaDato(titulo: "Teléfono del médico", dato: presentacion.texto(b.telefonoMedico.isEmpty ? "" : Telefono.paraMostrar(b.telefonoMedico)))
            FilaDato(titulo: "Idioma", dato: presentacion.texto(b.idiomaPreferido))
            if !b.observaciones.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Observaciones para los paramédicos").font(.subheadline).foregroundStyle(.secondary)
                    Text(b.observaciones).font(.subheadline.weight(.semibold))
                }
            } else {
                FilaDato(titulo: "Observaciones", dato: .noProporcionado)
            }
        }
    }

    private var privacidad: some View {
        SeccionFicha(titulo: "Privacidad", icono: "lock.shield", paso: .privacidad, editar: editar) {
            if b.compartirConPersonal, let fecha = ficha.consentimientoFecha {
                Label("Autorizaste que el personal de Cruz Roja la vea en una emergencia (\(fecha.formatted(.dateTime.day().month().year().locale(Locale(identifier: "es_MX")))))",
                      systemImage: "checkmark.shield.fill")
                    .font(.subheadline).foregroundStyle(.green)
            } else {
                Label("No has autorizado compartirla: no se comparte con nadie.", systemImage: "hand.raised.fill")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            if b.protegerConFaceID {
                Label("Protegida con desbloqueo del iPhone", systemImage: "lock.fill")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Piezas de la ficha

/// Tarjeta con título, botón de editar esa sección y su contenido.
private struct SeccionFicha<Contenido: View>: View {
    let titulo: String
    let icono: String
    let paso: PasoFicha
    let editar: (PasoFicha) -> Void
    @ViewBuilder let contenido: Contenido

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(titulo, systemImage: icono)
                    .font(.headline)
                    .foregroundStyle(Color.rojoCruzRoja)
                Spacer()
                Button("Editar \(titulo)", systemImage: "pencil") { editar(paso) }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(Color.rojoCruzRoja)
                    .frame(minWidth: 44, minHeight: 44)
            }
            contenido
        }
        .tarjeta()
    }
}

/// Una lista de la ficha con su estado: elementos, "No tiene", "No lo sabe" o "No proporcionado".
private struct ListaConEstado: View {
    let titulo: String
    let lista: ListaRespondida<String>
    let ninguna: String
    let presentacion: PresentacionFicha

    var body: some View {
        if let estado = presentacion.estado(lista, ninguna: ninguna) {
            FilaDato(titulo: titulo, dato: estado)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo).font(.subheadline).foregroundStyle(.secondary)
                Text(lista.elementos.joined(separator: ", ")).font(.subheadline.weight(.semibold))
            }
        }
    }
}

#Preview {
    NavigationStack { MiFichaMedicaView() }
        .modelContainer(AlmacenFichaMedica.contenedorEnMemoria())
}
