import Foundation

private struct PaqueteDeTokens: Decodable {
    let accessToken: String
    let refreshToken: String
    let expiresIn: Int
}

enum ResultadoDeRecuperacion {
    case recuperada
    case perdida
    case sinRespuesta
}

@MainActor
final class SesionAPI {
    static let compartida = SesionAPI()

    private let cuentaAcceso = "api_token_acceso"
    private let cuentaRenovacion = "api_token_renovacion"
    private let cuentaVencimiento = "api_token_vencimiento"

    private var renovando: Task<ResultadoDeRecuperacion, Never>?
    private var intentoIniciar = false
    private var pausaHasta: Date?

    nonisolated static func vigente(vencimiento: Date, ahora: Date = Date(), margen: TimeInterval = 60) -> Bool {
        vencimiento.timeIntervalSince(ahora) > margen
    }

    func guardar(acceso: String, renovacion: String, expiraEn segundos: Int) {
        let vence = Date().addingTimeInterval(TimeInterval(segundos))
        Keychain.guardar(acceso, cuenta: cuentaAcceso, soloEsteDispositivo: true)
        Keychain.guardar(renovacion, cuenta: cuentaRenovacion, soloEsteDispositivo: true)
        Keychain.guardar(String(vence.timeIntervalSince1970), cuenta: cuentaVencimiento, soloEsteDispositivo: true)
    }

    func olvidar() {
        Keychain.borrar(cuentaAcceso)
        Keychain.borrar(cuentaRenovacion)
        Keychain.borrar(cuentaVencimiento)
        intentoIniciar = false
    }

    func tokenDeAcceso(dispositivoId: String) async -> String? {
        if let token = Keychain.leer(cuentaAcceso), let vence = vencimiento(), Self.vigente(vencimiento: vence) {
            return token
        }
        if Keychain.leer(cuentaRenovacion) != nil {
            if await recuperar(dispositivoId: dispositivoId) == .recuperada { return Keychain.leer(cuentaAcceso) }
            return nil
        }
        if await iniciar(dispositivoId: dispositivoId) == .recuperada { return Keychain.leer(cuentaAcceso) }
        return nil
    }

    func recuperar(dispositivoId: String) async -> ResultadoDeRecuperacion {
        if Keychain.leer(cuentaRenovacion) != nil {
            let resultado = await renovar()
            if resultado != .perdida { return resultado }
        }
        intentoIniciar = false
        return await iniciar(dispositivoId: dispositivoId)
    }

    private func vencimiento() -> Date? {
        guard let texto = Keychain.leer(cuentaVencimiento), let segundos = TimeInterval(texto) else { return nil }
        return Date(timeIntervalSince1970: segundos)
    }

    private func renovar() async -> ResultadoDeRecuperacion {
        if let renovando { return await renovando.value }
        let tarea = Task { await self.pedirRenovacion() }
        renovando = tarea
        let resultado = await tarea.value
        renovando = nil
        return resultado
    }

    private func pedirRenovacion() async -> ResultadoDeRecuperacion {
        guard let renovacion = Keychain.leer(cuentaRenovacion) else { return .perdida }
        switch await llamar("/api/auth/refrescar", ["refresh_token": renovacion]) {
        case .paquete(let paquete):
            guardar(acceso: paquete.accessToken, renovacion: paquete.refreshToken, expiraEn: paquete.expiresIn)
            return .recuperada
        case .rechazada:
            Keychain.borrar(cuentaAcceso)
            Keychain.borrar(cuentaRenovacion)
            Keychain.borrar(cuentaVencimiento)
            return .perdida
        case .sinRespuesta:
            return .sinRespuesta
        }
    }

    private func iniciar(dispositivoId: String) async -> ResultadoDeRecuperacion {
        if intentoIniciar { return .perdida }
        switch await llamar("/api/auth/iniciar", ["deviceId": dispositivoId]) {
        case .paquete(let paquete):
            guardar(acceso: paquete.accessToken, renovacion: paquete.refreshToken, expiraEn: paquete.expiresIn)
            intentoIniciar = true
            return .recuperada
        case .rechazada:
            intentoIniciar = true
            return .perdida
        case .sinRespuesta:
            return .sinRespuesta
        }
    }

    private enum Respuesta {
        case paquete(PaqueteDeTokens)
        case rechazada
        case sinRespuesta
    }

    private func llamar(_ ruta: String, _ cuerpo: [String: String]) async -> Respuesta {
        if let pausaHasta, pausaHasta > Date() { return .sinRespuesta }
        let respuesta = await enviar(ruta, cuerpo)
        if case .sinRespuesta = respuesta {
            pausaHasta = Date().addingTimeInterval(30)
        } else {
            pausaHasta = nil
        }
        return respuesta
    }

    private func enviar(_ ruta: String, _ cuerpo: [String: String]) async -> Respuesta {
        guard let url = URL(string: Configuracion.urlBase + ruta),
              let datos = try? JSONSerialization.data(withJSONObject: cuerpo) else { return .sinRespuesta }
        var peticion = URLRequest(url: url)
        peticion.httpMethod = "POST"
        peticion.timeoutInterval = 8
        peticion.setValue("application/json", forHTTPHeaderField: "Content-Type")
        peticion.httpBody = datos

        let resultado = try? await ConexionSegura.sesion.data(for: peticion)
        guard let resultado, let http = resultado.1 as? HTTPURLResponse else { return .sinRespuesta }
        if (200..<300).contains(http.statusCode) {
            let decodificador = JSONDecoder()
            decodificador.keyDecodingStrategy = .convertFromSnakeCase
            if let paquete = try? decodificador.decode(PaqueteDeTokens.self, from: resultado.0) { return .paquete(paquete) }
            return .sinRespuesta
        }
        if [400, 401, 403, 404].contains(http.statusCode) { return .rechazada }
        return .sinRespuesta
    }
}
