// Ficha médica digital · Asistente por pasos.
//   • Después de crear la cuenta (modo .registro): opcional, con "Omitir por ahora" siempre visible.
//   • Desde "Mi ficha médica" (modo .edicion): para completar o corregir.
// Nada aquí bloquea la emergencia: si la persona omite, entra a la app y pide ayuda igual.

import SwiftData
import SwiftUI

struct AsistenteFichaView: View {
    let modo: AsistenteFichaViewModel.Modo
    var pasoInicial: PasoFicha = .personal
    /// Se llama al guardar, al omitir o al cancelar.
    let alTerminar: () -> Void

    @Environment(\.modelContext) private var contexto
    @State private var vm: AsistenteFichaViewModel?

    var body: some View {
        Group {
            if let vm {
                ContenidoAsistente(vm: vm, alTerminar: alTerminar)
            } else {
                ProgressView()
            }
        }
        .onAppear {
            // El borrador se arma una sola vez con lo que haya guardado (o vacío).
            guard vm == nil else { return }
            vm = AsistenteFichaViewModel(modo: modo, ficha: AlmacenFichaMedica.ficha(en: contexto),
                                         nombre: Perfil.nombre, telefono: Perfil.telefono, paso: pasoInicial)
        }
    }
}

private struct ContenidoAsistente: View {
    @Bindable var vm: AsistenteFichaViewModel
    let alTerminar: () -> Void

    @Environment(\.modelContext) private var contexto
    @State private var confirmarSalida = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { desplazar in
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        EncabezadoAsistente(paso: vm.paso, numero: vm.numeroPaso, total: vm.totalPasos,
                                            progreso: vm.progresoPasos, porcentaje: vm.porcentaje)
                            .id("arriba")
                        if vm.modo == .registro && vm.esPrimerPaso {
                            Text("Todo es opcional. Lo que llenes ayuda a los paramédicos si algún día pides ayuda. Puedes completarlo después desde Mi perfil.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        PasoFichaView(vm: vm)
                    }
                    .padding(.horizontal, Medida.margen)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: vm.paso) { _, _ in
                    withAnimation { desplazar.scrollTo("arriba", anchor: .top) }
                }
            }
            .safeAreaInset(edge: .bottom) { botones }
            .pantalla(vm.modo == .registro ? "Tu ficha médica" : "Editar ficha médica", grande: false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(vm.modo == .registro ? "Omitir por ahora" : "Cancelar") {
                        if vm.modo == .edicion && vm.hayCambios { confirmarSalida = true } else { alTerminar() }
                    }
                }
            }
            .confirmationDialog("¿Salir sin guardar los cambios?", isPresented: $confirmarSalida,
                                titleVisibility: .visible) {
                Button("Salir sin guardar", role: .destructive) { alTerminar() }
                Button("Seguir editando", role: .cancel) { }
            }
            .alert("No se pudo guardar", isPresented: Binding(get: { vm.errorAlGuardar != nil },
                                                               set: { if !$0 { vm.errorAlGuardar = nil } })) {
                Button("Aceptar", role: .cancel) { }
            } message: {
                Text(vm.errorAlGuardar ?? "")
            }
        }
    }

    /// Regresar · Continuar (o Guardar) · Omitir esta sección.
    private var botones: some View {
        VStack(spacing: 4) {
            HStack(spacing: 12) {
                if !vm.esPrimerPaso {
                    Button { vm.regresar() } label: { Label("Regresar", systemImage: "chevron.left") }
                        .buttonStyle(BotonBorde())
                }
                Button {
                    if vm.esUltimoPaso {
                        if vm.guardar(en: contexto) { alTerminar() }
                    } else {
                        vm.continuar()
                    }
                } label: {
                    if vm.esUltimoPaso {
                        Label("Guardar ficha", systemImage: "checkmark")
                    } else {
                        Label("Continuar", systemImage: "chevron.right")
                    }
                }
                .buttonStyle(BotonRojo())
            }
            if !vm.erroresDelPaso.isEmpty && vm.mostrarErrores {
                Text("Revisa los datos marcados en rojo o deja esos campos vacíos.")
                    .font(.footnote)
                    .foregroundStyle(Color.rojoCruzRoja)
            }
            if !vm.esUltimoPaso {
                Button("Omitir esta sección") { vm.omitirPaso() }
                    .buttonStyle(BotonTexto())
            }
        }
        .padding(.horizontal, Medida.margen)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(.bar)
    }
}

#Preview("Registro") {
    AsistenteFichaView(modo: .registro) { }
        .modelContainer(AlmacenFichaMedica.contenedorEnMemoria())
}
