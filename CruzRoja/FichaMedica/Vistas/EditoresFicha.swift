// Ficha médica digital · Hojas para agregar o editar una alergia, un medicamento o un contacto.
// Cada una edita su propia copia: "Cancelar" no cambia nada; "Guardar" la regresa al asistente.

import SwiftUI

// MARK: - Alergia

struct EditorAlergiaView: View {
    @Environment(\.dismiss) private var cerrar
    @State private var alergia: AlergiaBorrador
    private let esNueva: Bool
    private let guardar: (AlergiaBorrador) -> Void

    init(alergia: AlergiaBorrador?, guardar: @escaping (AlergiaBorrador) -> Void) {
        _alergia = State(initialValue: alergia ?? AlergiaBorrador())
        esNueva = alergia == nil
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
                Section("Gravedad") {
                    Picker("Gravedad", selection: $alergia.gravedad) {
                        ForEach(GravedadAlergia.allCases) { Text($0.nombre).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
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
    }
}

// MARK: - Medicamento

struct EditorMedicamentoView: View {
    @Environment(\.dismiss) private var cerrar
    @State private var medicamento: MedicamentoBorrador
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
                    TextField("Frecuencia", text: $medicamento.frecuencia)
                    Menu("Elegir una frecuencia común") {
                        ForEach(FrecuenciasMedicamento.comunes, id: \.self) { frecuencia in
                            Button(frecuencia) { medicamento.frecuencia = frecuencia }
                        }
                    }
                    .tint(Color.rojoCruzRoja)
                } header: {
                    Text("¿Cada cuándo?")
                }
            }
            .navigationTitle(esNuevo ? "Nuevo medicamento" : "Editar medicamento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar(medicamento); cerrar() }.disabled(!valido)
                }
            }
        }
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
                Section {
                    Toggle("Avisarle si pido ayuda", isOn: $contacto.recibeNotificaciones)
                        .tint(Color.rojoCruzRoja)
                } footer: {
                    Text("Es tu preferencia. Por ahora la app no manda avisos automáticos a tus contactos.")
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
    }
}
