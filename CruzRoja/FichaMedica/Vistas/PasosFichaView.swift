// Ficha médica digital · El contenido de cada paso del asistente.
// Todo es opcional. Los campos vacíos se guardan como "no proporcionado".

import SwiftUI

/// Elige qué paso mostrar.
struct PasoFichaView: View {
    @Bindable var vm: AsistenteFichaViewModel

    var body: some View {
        switch vm.paso {
        case .personal: PasoPersonalView(vm: vm)
        case .datosMedicos: PasoDatosMedicosView(vm: vm)
        case .condiciones: PasoCondicionesView(vm: vm)
        case .medicamentos: PasoMedicamentosView(vm: vm)
        case .alergias: PasoAlergiasView(vm: vm)
        case .contactos: PasoContactosView(vm: vm)
        case .privacidad: PasoPrivacidadView(vm: vm)
        }
    }
}

// MARK: - 1. Información personal

private struct PasoPersonalView: View {
    @Bindable var vm: AsistenteFichaViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Campo("Nombre completo") {
                TextField("Tu nombre", text: $vm.borrador.nombre)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
            }
            MensajeError(texto: vm.error(.nombre))

            VStack(alignment: .leading, spacing: 6) {
                Text("Número celular").font(.subheadline.weight(.semibold))
                Label(vm.borrador.telefono.isEmpty ? "Sin número registrado" : vm.borrador.telefono,
                      systemImage: "phone.fill")
                    .foregroundStyle(.secondary)
                Text("Es el de tu cuenta. Para cambiarlo, vuelve a registrarte desde Mi perfil.")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Sexo").font(.subheadline.weight(.semibold))
                SelectorOpciones(opciones: Sexo.allCases, seleccion: $vm.borrador.sexo, nombre: \.nombre, minimo: 96)
            }
        }
    }
}

// MARK: - 2. Datos médicos

private struct PasoDatosMedicosView: View {
    @Bindable var vm: AsistenteFichaViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Label("Tipo de sangre", systemImage: "drop.fill").font(.headline)
                SelectorOpciones(opciones: TipoSangre.allCases, seleccion: $vm.borrador.tipoSangre,
                                 nombre: \.nombre, minimo: 64)
            }

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading) {
                    Campo("Peso (kg)") {
                        TextField("70", text: $vm.borrador.pesoTexto).keyboardType(.decimalPad)
                    }
                    MensajeError(texto: vm.error(.peso))
                }
                VStack(alignment: .leading) {
                    Campo("Estatura (cm)") {
                        TextField("165", text: $vm.borrador.estaturaTexto).keyboardType(.decimalPad)
                    }
                    MensajeError(texto: vm.error(.estatura))
                }
            }
        }
    }
}

// MARK: - 3. Condiciones de salud

private struct PasoCondicionesView: View {
    @Bindable var vm: AsistenteFichaViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SeccionListaTexto(titulo: "Enfermedades crónicas", icono: "heart.text.square",
                              textoNinguna: "No tengo", ejemplo: "Por ejemplo, diabetes tipo 2",
                              lista: $vm.borrador.enfermedades)
            SeccionListaTexto(titulo: "Condiciones preexistentes", icono: "stethoscope",
                              ayuda: "Asma, epilepsia, problemas del corazón…",
                              textoNinguna: "No tengo", ejemplo: "Por ejemplo, asma",
                              lista: $vm.borrador.condiciones)
            SeccionListaTexto(titulo: "Discapacidades", icono: "figure.roll",
                              textoNinguna: "No tengo", ejemplo: "Por ejemplo, discapacidad auditiva",
                              lista: $vm.borrador.discapacidades)
        }
    }
}

// MARK: - 4. Medicamentos

private struct PasoMedicamentosView: View {
    @Bindable var vm: AsistenteFichaViewModel
    @State private var editando: MedicamentoBorrador?
    @State private var agregando = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Los que tomas actualmente, con su dosis. Si quieres, te avisamos a qué hora tomarlos. Se quedan solo en tu iPhone.")
                .foregroundStyle(.secondary)
            RespuestaRapida(estado: vm.borrador.medicamentos.estadoEfectivo, textoNinguna: "No tomo ninguno",
                            permiteDesconozco: false) {
                vm.borrador.medicamentos.marcar($0)
            }

            ForEach(Array(vm.borrador.medicamentos.elementos.enumerated()), id: \.element.id) { indice, m in
                FilaEditable(titulo: m.nombre,
                             detalle: [m.dosis, m.recordatorio ? m.horasTexto : ""].filter { !$0.isEmpty }.joined(separator: " · "),
                             icono: m.recordatorio ? "bell.fill" : "pills.fill", editar: { editando = m },
                             quitar: { vm.borrador.medicamentos.quitar(en: indice) })
            }

            Button { agregando = true } label: { Label("Agregar medicamento", systemImage: "plus") }
                .buttonStyle(BotonBorde())
        }
        .sheet(isPresented: $agregando) {
            EditorMedicamentoView(medicamento: nil) { vm.borrador.medicamentos.agregar($0) }
        }
        .sheet(item: $editando) { m in
            EditorMedicamentoView(medicamento: m) { nuevo in
                if let i = vm.borrador.medicamentos.elementos.firstIndex(where: { $0.id == nuevo.id }) {
                    vm.borrador.medicamentos.elementos[i] = nuevo
                }
            }
        }
    }
}

// MARK: - 5. Alergias

private struct PasoAlergiasView: View {
    @Bindable var vm: AsistenteFichaViewModel
    @State private var categoria: CategoriaAlergia = .medicamento
    @State private var editando: AlergiaBorrador?
    @State private var agregando = false

    private var alergias: [AlergiaBorrador] { vm.borrador.alergias.elementos }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            RespuestaRapida(estado: vm.borrador.alergias.estadoEfectivo, textoNinguna: "Ninguna conocida",
                            permiteDesconozco: false) {
                vm.borrador.alergias.marcar($0)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Elige las que tengas").font(.headline)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(CategoriaAlergia.allCases) { c in
                            Button { categoria = c } label: {
                                Label(c.nombre, systemImage: c.icono)
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 40)
                            }
                            .buttonStyle(.plain)
                            .ficha(seleccionada: categoria == c)
                        }
                    }
                }
                SelectorMultiple(opciones: categoria.sugerencias,
                                 elegidas: Set(alergias.filter { $0.categoria == categoria }.map(\.nombre)),
                                 alternar: alternar)
            }
            .tarjetaConBorde()

            if !alergias.isEmpty {
                Text("Tus alergias").font(.headline)
                Text("Toca una para indicar tu reacción.")
                    .font(.footnote).foregroundStyle(.secondary)
                ForEach(Array(alergias.enumerated()), id: \.element.id) { indice, a in
                    FilaEditable(titulo: a.nombre,
                                 detalle: [a.categoria.nombre, a.reaccion].filter { !$0.isEmpty }.joined(separator: " · "),
                                 icono: a.categoria.icono,
                                 editar: { editando = a },
                                 quitar: { vm.borrador.alergias.quitar(en: indice) })
                }
            }

            Button { agregando = true } label: { Label("Agregar otra alergia", systemImage: "plus") }
                .buttonStyle(BotonBorde())
        }
        .sheet(isPresented: $agregando) {
            EditorAlergiaView(nuevaEn: categoria) { vm.borrador.alergias.agregar($0) }
        }
        .sheet(item: $editando) { a in
            EditorAlergiaView(alergia: a) { nueva in
                if let i = vm.borrador.alergias.elementos.firstIndex(where: { $0.id == nueva.id }) {
                    vm.borrador.alergias.elementos[i] = nueva
                }
            }
        }
    }

    /// Selección múltiple: prende o apaga una alergia sugerida de la categoría elegida.
    private func alternar(_ nombre: String) {
        if let i = alergias.firstIndex(where: { $0.categoria == categoria && $0.nombre == nombre }) {
            vm.borrador.alergias.quitar(en: i)
        } else {
            vm.borrador.alergias.agregar(AlergiaBorrador(categoria: categoria, nombre: nombre))
        }
    }
}

// MARK: - 6. Contactos de emergencia

private struct PasoContactosView: View {
    @Bindable var vm: AsistenteFichaViewModel
    @State private var editando: ContactoBorrador?
    @State private var agregando = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(vm.borrador.contactos) { c in
                FilaEditable(titulo: c.nombre,
                             detalle: [c.parentesco?.nombre, c.telefonoPrincipal].compactMap { $0 }.joined(separator: " · "),
                             icono: "person.fill", editar: { editando = c },
                             quitar: { vm.borrador.contactos.removeAll { $0.id == c.id } })
            }

            Button { agregando = true } label: { Label("Agregar contacto", systemImage: "person.badge.plus") }
                .buttonStyle(BotonBorde())
        }
        .sheet(isPresented: $agregando) {
            EditorContactoView(contacto: nil) { vm.borrador.contactos.append($0) }
        }
        .sheet(item: $editando) { c in
            EditorContactoView(contacto: c) { nuevo in
                if let i = vm.borrador.contactos.firstIndex(where: { $0.id == nuevo.id }) {
                    vm.borrador.contactos[i] = nuevo
                }
            }
        }
    }
}

// MARK: - 7. Privacidad

private struct PasoPrivacidadView: View {
    @Bindable var vm: AsistenteFichaViewModel
    private let biometria = AutenticadorDispositivo().biometria()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Label("Tu ficha se guarda solo en este iPhone", systemImage: "iphone")
                    .font(.headline)
                Text("Cifrada por iOS, sin respaldo en iCloud y disponible sin internet. Puedes editarla o borrarla cuando quieras desde Mi perfil.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            .tarjeta()

            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: $vm.borrador.compartirConPersonal) {
                    // El texto del consentimiento se muestra completo, nunca cortado.
                    Text("Compartir con el operador en llamadas")
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .tint(Color.rojoCruzRoja)
                Text("Es tu consentimiento y puedes quitarlo cuando quieras.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .tarjeta()

            if biometria != .ninguna {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: $vm.borrador.protegerConFaceID) {
                        Label("Proteger con \(biometria.nombre)", systemImage: biometria.icono)
                            .font(.subheadline.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .tint(Color.rojoCruzRoja)
                    Text("Pide desbloquear antes de mostrar tu ficha en esta app.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .tarjeta()
            }

            AvisoNoVerificada()
        }
    }
}

// MARK: - Fila con editar y quitar

struct FilaEditable: View {
    let titulo: String
    var detalle: String = ""
    let icono: String
    var resaltar = false
    let editar: () -> Void
    let quitar: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icono)
                .foregroundStyle(resaltar ? Color.white : Color.rojoCruzRoja)
                .frame(width: 32, height: 32)
                .background(resaltar ? Color.rojoCruzRoja : Color.rojoCruzRoja.opacity(0.12), in: Circle())
            Button(action: editar) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo).font(.headline).foregroundStyle(.primary)
                    if !detalle.isEmpty {
                        Text(detalle).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Toca para editar")
            Button("Quitar \(titulo)", systemImage: "trash", role: .destructive, action: quitar)
                .labelStyle(.iconOnly)
                .foregroundStyle(Color.rojoCruzRoja)
        }
        .tarjetaConBorde(resaltar ? .rojoCruzRoja : .borde, grosor: resaltar ? 1.5 : 1)
    }
}
