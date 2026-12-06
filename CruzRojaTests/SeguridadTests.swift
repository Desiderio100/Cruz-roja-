import Foundation
import Testing
@testable import CruzRoja

@Suite("Seguridad · Tokens de la API")
struct SeguridadTests {
    @Test("Un token que vence en más de un minuto sigue vigente")
    func tokenVigente() {
        let ahora = Date()
        #expect(SesionAPI.vigente(vencimiento: ahora.addingTimeInterval(600), ahora: ahora))
    }

    @Test("Un token que vence en menos de un minuto o que ya venció se renueva")
    func tokenPorVencer() {
        let ahora = Date()
        #expect(!SesionAPI.vigente(vencimiento: ahora.addingTimeInterval(30), ahora: ahora))
        #expect(!SesionAPI.vigente(vencimiento: ahora.addingTimeInterval(-10), ahora: ahora))
    }

}
