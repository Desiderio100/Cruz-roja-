// Responsable del módulo de emergencia: Ayhan Ben Halima Martinez · A01647593
import LiveKit
import SwiftUI

struct EmergencyCallView: View {
    let session: EmergencySession
    let endCall: () -> Void
    let llamarPorTelefono: () -> Void

    private enum Fase {
        case llamando
        case contestada
        case sinRespuesta
    }

    @State private var fase: Fase = .llamando
    @State private var elapsedSeconds = 0
    @State private var llamada: LlamadaEnVivo
    @Environment(\.openURL) private var abrirURL

    init(session: EmergencySession, endCall: @escaping () -> Void, llamarPorTelefono: @escaping () -> Void) {
        self.session = session
        self.endCall = endCall
        self.llamarPorTelefono = llamarPorTelefono
        _llamada = State(initialValue: LlamadaEnVivo(llamadaId: session.id))
    }

    private var isVideoActive: Bool { llamada.camaraActiva }

    var body: some View {
        ZStack {
            if isVideoActive {
                // Lo que está captando la cámara, a pantalla completa.
                if let pista = llamada.camaraLocal {
                    SwiftUIVideoView(pista, layoutMode: .fill, mirrorMode: .off)
                        .ignoresSafeArea()
                }
                // Oscurece arriba y abajo para que se lean el texto y los botones.
                LinearGradient(
                    colors: [.black.opacity(0.65), .clear, .clear, .black.opacity(0.75)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            } else {
                callBackground
            }

            VStack(spacing: 0) {
                statusHeader
                Spacer()

                if isVideoActive {
                    videoStatus
                        .padding(.bottom, 24)
                }

                controles
                    .padding(.bottom, 38)
            }
            .padding(.horizontal, 24)
        }
        .preferredColorScheme(.dark)
        .task {
            await esperarRespuesta()
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                elapsedSeconds += 1
            }
        }
        .onChange(of: llamada.terminoElOperador) { _, termino in
            if termino { endCall() }
        }
        .alert("El operador solicita ver tu cámara", isPresented: $llamada.solicitudDeCamara) {
            Button("Rechazar", role: .cancel) {
                Task { await llamada.rechazarCamara() }
            }
            Button("Aceptar") {
                Task { await llamada.aceptarCamara() }
            }
        } message: {
            Text("El video es unidireccional: solo el operador podrá ver tu cámara.")
        }
        .alert("No se puede usar la cámara", isPresented: $llamada.camaraNegada) {
            Button("Abrir Configuración") {
                if let url = URL(string: UIApplication.openSettingsURLString) { abrirURL(url) }
            }
            Button("Ahora no", role: .cancel) { }
        } message: {
            Text("Permite el acceso a la cámara en Configuración para enviar video al operador.")
        }
        .onDisappear {
            Task { await llamada.terminar() }
        }
    }

    private var estadoDeLaLlamada: String {
        switch fase {
        case .llamando: "Llamando a la delegación"
        case .sinRespuesta: "Nadie contestó"
        case .contestada: estadoConectada
        }
    }

    private var estadoConectada: String {
        switch llamada.conexion {
        case .conectando: "Conectando la llamada"
        case .fallo: "No se pudo conectar el audio"
        case .conectada:
            if llamada.microfonoDenegado { "Sin acceso al micrófono" }
            else if llamada.operadorPresente { "Operador en la llamada" }
            else { "Esperando al operador" }
        }
    }

    private var callBackground: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.13, green: 0.16, blue: 0.19), .black],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            Circle()
                .fill(Color.rojoCruzRoja.opacity(0.16))
                .frame(width: 360, height: 360)
                .blur(radius: 60)
                .offset(y: -250)
        }
    }

    private var statusHeader: some View {
        VStack(spacing: 12) {
            // Con video se quita la cruz para que se vea más de la cámara.
            if !isVideoActive {
                ZStack {
                    Circle()
                        .fill(.white)
                        .frame(width: 72, height: 72)
                    Image(systemName: "cross.fill")
                        .font(.largeTitle.bold())
                        .foregroundStyle(Color.rojoCruzRoja)
                }
                .accessibilityHidden(true)
            }

            Text("Cruz Roja Mexicana")
                .font(.title2.bold())
            Text(session.delegation.name)
                .font(.headline)
                .foregroundStyle(.white.opacity(0.72))
            Text(formattedDuration)
                .font(.title3.monospacedDigit())
                .foregroundStyle(.white.opacity(0.82))
            Text(estadoDeLaLlamada)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.82))

            Label("GPS, nombre y número enviados", systemImage: "checkmark.shield.fill")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(red: 0.45, green: 0.9, blue: 0.58))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.white.opacity(0.1), in: Capsule())
                .padding(.top, 4)
        }
        .padding(.top, 28)
    }

    private var videoStatus: some View {
        HStack(spacing: 12) {
            Image(systemName: "video.fill")
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(Color.rojoCruzRoja, in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text("Video activo")
                    .font(.headline)
                Text("Solo el operador puede verte")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.68))
            }
            Spacer()
            Button("Cambiar cámara", systemImage: "arrow.triangle.2.circlepath.camera.fill") {
                Task { await llamada.cambiarCamara() }
            }
            .labelStyle(.iconOnly)
            .font(.title3)
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private func esperarRespuesta() async {
        let limite = Date().addingTimeInterval(75)
        while !Task.isCancelled, Date() < limite {
            if let estado = try? await EmergencyAPI.shared.callStatus(id: session.id) {
                switch estado {
                case "en_curso":
                    elapsedSeconds = 0
                    fase = .contestada
                    await llamada.iniciar()
                    return
                case "perdida", "cortada", "finalizada":
                    fase = .sinRespuesta
                    return
                default:
                    break
                }
            }
            try? await Task.sleep(for: .seconds(2))
        }
        if !Task.isCancelled { fase = .sinRespuesta }
    }

    @ViewBuilder
    private var controles: some View {
        switch fase {
        case .llamando: controlesLlamando
        case .sinRespuesta: controlesSinRespuesta
        case .contestada: callControls
        }
    }

    private var controlesLlamando: some View {
        CallControl(title: "Cancelar", icon: "phone.down.fill", color: .rojoCruzRoja) {
            Task {
                try? await EmergencyAPI.shared.updateCall(id: session.id, status: "cortada")
                await MainActor.run {
                    endCall()
                }
            }
        }
    }

    private var controlesSinRespuesta: some View {
        VStack(spacing: 12) {
            Button {
                llamarPorTelefono()
            } label: {
                Label("Llamar por teléfono", systemImage: "phone.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.rojoCruzRoja)
            .controlSize(.large)

            Button("Cerrar") {
                endCall()
            }
            .buttonStyle(.bordered)
            .tint(.white)
            .controlSize(.large)
        }
    }

    private var callControls: some View {
        HStack(alignment: .top, spacing: 4) {
            CallControl(
                title: llamada.microfonoActivo ? "Silenciar" : "Activar audio",
                icon: llamada.microfonoActivo ? "mic.slash.fill" : "mic.fill",
                isActive: !llamada.microfonoActivo
            ) {
                Task { await llamada.alternarMicrofono() }
            }

            CallControl(
                title: "Bocina",
                icon: llamada.usaBocina ? "speaker.wave.3.fill" : "speaker.fill",
                isActive: llamada.usaBocina
            ) {
                llamada.alternarBocina()
            }

            CallControl(
                title: llamada.camaraActiva ? "Apagar cámara" : "Prender cámara",
                icon: llamada.camaraActiva ? "video.slash.fill" : "video.fill",
                isActive: llamada.camaraActiva,
                isEnabled: llamada.camaraAutorizada
            ) {
                Task {
                    if llamada.camaraActiva {
                        await llamada.apagarCamara()
                    } else {
                        _ = await llamada.encenderCamara()
                    }
                }
            }

            CallControl(title: "Colgar", icon: "phone.down.fill", color: .rojoCruzRoja) {
                Task {
                    await llamada.terminar()
                    try? await EmergencyAPI.shared.updateCall(
                        id: session.id,
                        status: "finalizada"
                    )
                    await MainActor.run {
                        endCall()
                    }
                }
            }
        }
    }

    private var formattedDuration: String {
        let minutes = elapsedSeconds / 60
        let seconds = elapsedSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

private struct CallControl: View {
    let title: LocalizedStringKey
    let icon: String
    var color: Color = .white.opacity(0.16)
    var isActive = false
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.title2)
                    .frame(width: 62, height: 62)
                    .background(isActive ? Color.white : color, in: Circle())
                    .foregroundStyle(isActive ? Color.black : Color.white)

                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .frame(width: 76)
            }
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
    }
}

#Preview {
    EmergencyCallView(
        session: EmergencySession(
            id: UUID(),
            status: "en_curso",
            delegation: Delegation(
                id: 2,
                name: "Cruz Roja Monterrey",
                phone: "+528100000002"
            )
        ),
        endCall: { },
        llamarPorTelefono: { }
    )
}
