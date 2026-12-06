// Ficha médica digital · Hojas para agregar o editar una alergia, un medicamento o un contacto.
// Cada una edita su propia copia: "Cancelar" no cambia nada; "Guardar" la regresa al asistente.

import SwiftUI

// MARK: - Alergia

struct EditorAlergiaView: View {
    @Environment(\.dismiss) private var cerrar
    @State private var alergia: AlergiaBorrador
    private let esNueva: Bool
    private let guardar: (AlergiaBorrador) -> Void

    /// Editar una alergia que ya está en la lista.
    init(alergia: AlergiaBorrador, guardar: @escaping (AlergiaBorrador) -> Void) {
        _alergia = State(initialValue: alergia)
        esNueva = false
        self.guardar = guardar
    }

    /// Agregar una alergia nueva, empezando en la categoría que la persona tenía elegida.
    init(nuevaEn categoria: CategoriaAlergia, guardar: @escaping (AlergiaBorrador) -> Void) {
        _alergia = State(initialValue: AlergiaBorrador(categoria: categoria))
        esNueva = true
        self.guardar = guardar
    }

    private var valida: Bool { !alergia.nombre.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section("Tipo") {
                    Picker("Tipo de alergia", selection: $alergia.categoria) {
                        ForEach(CategoriaAlergia.allCases) { Label($0.nombre, systemImage: $0.icono).tag($0) }
                    }
                }
                Section {
                    TextField("Nombre (por ejemplo, Penicilina)", text: $alergia.nombre)
                        .textInputAutocapitalization(.sentences)
                    if !alergia.categoria.sugerencias.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(alergia.categoria.sugerencias, id: \.self) { sugerencia in
                                    Button(sugerencia) { alergia.nombre = sugerencia }
                                        .buttonStyle(.bordered)
                                        .tint(Color.rojoCruzRoja)
                                }
                            }
                        }
                    }
                } header: {
                    Text("¿A qué?")
                }
                Section {
                    TextField("Por ejemplo: ronchas, falta de aire", text: $alergia.reaccion, axis: .vertical)
                        .lineLimit(1...4)
                } header: {
                    Text("¿Qué reacción tienes? (opcional)")
                }
            }
            .navigationTitle(esNueva ? "Nueva alergia" : "Editar alergia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar(alergia); cerrar() }.disabled(!valida)
                }
            }
        }
        .ocultarEnSelector()
    }
}

// MARK: - Medicamento

struct EditorMedicamentoView: View {
    @Environment(\.dismiss) private var cerrar
    @State private var medicamento: MedicamentoBorrador
    @State private var permisoNegado = false
    private let esNuevo: Bool
    private let guardar: (MedicamentoBorrador) -> Void

    init(medicamento: MedicamentoBorrador?, guardar: @escaping (MedicamentoBorrador) -> Void) {
        _medicamento = State(initialValue: medicamento ?? MedicamentoBorrador())
        esNuevo = medicamento == nil
        self.guardar = guardar
    }

    private var valido: Bool { !medicamento.nombre.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section("Medicamento") {
                    TextField("Nombre (por ejemplo, Metformina)", text: $medicamento.nombre)
                        .textInputAutocapitalization(.sentences)
                    TextField("Dosis (por ejemplo, 850 mg)", text: $medicamento.dosis)
                }
                Section {
                    Toggle("Recordarme", isOn: $medicamento.recordatorio)
                        .tint(Color.rojoCruzRoja)
                    if medicamento.recordatorio {
                        ForEach(Array(medicamento.horas.enumerated()), id: \.offset) { indice, _ in
                            HStack {
                                DatePicker("Hora \(indice + 1)", selection: hora(indice), displayedComponents: .hourAndMinute)
                                Button("Quitar hora", systemImage: "minus.circle.fill") {
                                    medicamento.horas.remove(at: indice)
                                }
                                .labelStyle(.iconOnly)
                                .buttonStyle(.borderless)
                                .foregroundStyle(Color.rojoCruzRoja)
                            }
                        }
                        Button("Agregar hora", systemImage: "plus.circle.fill") {
                            medicamento.horas.append(Self.siguienteHora(despuesDe: medicamento.horas))
                        }
                        .tint(Color.rojoCruzRoja)
                    }
                } header: {
                    Text("Recordatorio")
                } footer: {
                    if permisoNegado {
                        Text("Las notificaciones de Cruz Roja están apagadas. Actívalas en Ajustes para recibir el recordatorio.")
                    } else if medicamento.recordatorio {
                        Text("Se repite todos los días. Se queda solo en tu iPhone.")
                    }
                }
            }
            .navigationTitle(esNuevo ? "Nuevo medicamento" : "Editar medicamento")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: medicamento.recordatorio) { _, activo in
                guard activo else { return }
                if medicamento.horas.isEmpty { medicamento.horas = [480] }
                Task { permisoNegado = !(await RecordatoriosMedicamentos.pedirPermiso()) }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar(listo()); cerrar() }.disabled(!valido)
                }
            }
        }
        .ocultarEnSelector()
    }

    private func listo() -> MedicamentoBorrador {
        var final = medicamento
        final.horas = Array(Set(final.horas)).sorted()
        if final.horas.isEmpty { final.recordatorio = false }
        return final
    }

    private func hora(_ indice: Int) -> Binding<Date> {
        Binding(
            get: {
                let minutos = medicamento.horas.indices.contains(indice) ? medicamento.horas[indice] : 0
                return Calendar.current.date(bySettingHour: minutos / 60, minute: minutos % 60, second: 0, of: .now) ?? .now
            },
            set: { fecha in
                guard medicamento.horas.indices.contains(indice) else { return }
                let partes = Calendar.current.dateComponents([.hour, .minute], from: fecha)
                medicamento.horas[indice] = (partes.hour ?? 0) * 60 + (partes.minute ?? 0)
            }
        )
    }

    private static func siguienteHora(despuesDe horas: [Int]) -> Int {
        guard let ultima = horas.max() else { return 480 }
        return (ultima + 480) % 1440
    }
}

// MARK: - Contacto de emergencia

struct EditorContactoView: View {
    @Environment(\.dismiss) private var cerrar
    @State private var contacto: ContactoBorrador
    @State private var intentoGuardar = false
    private let esNuevo: Bool
    private let guardar: (ContactoBorrador) -> Void

    init(contacto: ContactoBorrador?, guardar: @escaping (ContactoBorrador) -> Void) {
        _contacto = State(initialValue: contacto ?? ContactoBorrador())
        esNuevo = contacto == nil
        self.guardar = guardar
    }

    private var error: String? { ReglasFicha.errorContacto(contacto) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Contacto") {
                    TextField("Nombre completo", text: $contacto.nombre)
                        .textContentType(.name)
                        .textInputAutocapitalization(.words)
                    Picker("Parentesco", selection: $contacto.parentesco) {
                        Text("Sin especificar").tag(Parentesco?.none)
                        ForEach(Parentesco.allCases) { Text($0.nombre).tag(Parentesco?.some($0)) }
                    }
                }
                Section("Teléfonos") {
                    TextField("Teléfono principal", text: $contacto.telefonoPrincipal)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                    TextField("Teléfono secundario (opcional)", text: $contacto.telefonoSecundario)
                        .keyboardType(.phonePad)
                }
                if intentoGuardar, let error {
                    Section { MensajeError(texto: error) }
                }
            }
            .navigationTitle(esNuevo ? "Nuevo contacto" : "Editar contacto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        intentoGuardar = true
                        guard error == nil else { return }
                        guardar(contacto)
                        cerrar()
                    }
                }
            }
        }
        .ocultarEnSelector()
    }
}
