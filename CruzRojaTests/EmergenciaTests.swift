// Responsable del módulo de emergencia: Ayhan Ben Halima Martinez · A01647593
import Foundation
import Testing
@testable import CruzRoja

@Suite("Emergencia · Respuesta de la API de llamadas")
struct EmergenciaTests {
    /// Contrato de POST /api/llamadas: la app necesita la sesión y la delegación
    /// para abrir la pantalla de llamada. Usa datos ficticios, sin servidor ni DB.
    @Test("Una respuesta válida conserva la llamada y la delegación asignada")
    func respuestaValida() throws {
        // Preparación: respuesta con el mismo formato que devuelve rutas/llamadas.js.
        let respuesta = Data(#"""
        {
          "id": "123e4567-e89b-42d3-a456-426614174000",
          "status": "en_curso",
          "delegation": {
            "id": 7,
            "name": "Delegación de prueba",
            "phone": "+528100000007"
          }
        }
        """#.utf8)

        // Acción: el mismo modelo y decodificador que usa EmergencyAPI.startCall.
        let sesion = try JSONDecoder().decode(EmergencySession.self, from: respuesta)

        // Verificación: no se pierden ni intercambian los datos de la llamada.
        #expect(sesion.id.uuidString.lowercased() == "123e4567-e89b-42d3-a456-426614174000")
        #expect(sesion.status == "en_curso")
        #expect(sesion.delegation.id == 7)
        #expect(sesion.delegation.name == "Delegación de prueba")
        #expect(sesion.delegation.phone == "+528100000007")
    }

    /// Sin delegación no hay información suficiente para mostrar a quién se asignó
    /// la llamada. El decodificador debe fallar en vez de inventar esa información.
    @Test("Una respuesta sin delegación se rechaza")
    func respuestaIncompleta() {
        let respuesta = Data(#"""
        {
          "id": "123e4567-e89b-42d3-a456-426614174000",
          "status": "en_curso"
        }
        """#.utf8)

        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(EmergencySession.self, from: respuesta)
        }
    }

    @Test("Una ficha con lesionados necesita lesión principal")
    func fichaConLesionados() {
        let incompleta = FichaIAEnvio(
            motivo: "Choque",
            numLesionados: 1,
            lesionPrincipal: nil,
            lugar: "Avenida Universidad",
            comentarios: nil
        )
        var completa = incompleta
        completa.lesionPrincipal = "Herida en la cabeza"

        #expect(!incompleta.estaCompleta)
        #expect(completa.estaCompleta)
    }

    @Test("Una ficha sin lesionados no inventa una lesión")
    func fichaSinLesionados() {
        let ficha = FichaIAEnvio(
            motivo: "Incendio controlado",
            numLesionados: 0,
            lesionPrincipal: nil,
            lugar: "Calle Hidalgo",
            comentarios: nil
        )

        #expect(ficha.estaCompleta)
    }

    @Test("La confirmación tolera mayúsculas y acentos, pero no datos diferentes")
    func coincidenciaDeFicha() {
        let primera = FichaIAEnvio(
            motivo: "Caída",
            numLesionados: 1,
            lesionPrincipal: "Lesión en brazo",
            lugar: "Clínica número 5",
            comentarios: "Consciente"
        )
        let equivalente = FichaIAEnvio(
            motivo: "caida",
            numLesionados: 1,
            lesionPrincipal: "lesion en brazo",
            lugar: "CLINICA NUMERO 5",
            comentarios: "Comentario actualizado"
        )
        var diferente = equivalente
        diferente.numLesionados = 2

        #expect(primera.coincideEnDatosEsenciales(con: equivalente))
        #expect(!primera.coincideEnDatosEsenciales(con: diferente))
    }

    // MARK: Ficha con IA en texto (FichaIATexto) · datos inventados

    @Test("Lee las cinco líneas del modelo y deja vacío lo que no se dijo")
    func leerRespuestaDelModelo() {
        let ficha = FichaIATexto.leer("""
        MOTIVO: Choque de dos autos
        LESIONADOS: 2
        LESION: Herida en la cabeza
        LUGAR: Avenida de Prueba y Calle Ejemplo, Centro
        COMENTARIOS: -
        """)
        #expect(ficha.motivo == "Choque de dos autos")
        #expect(ficha.numLesionados == 2)
        #expect(ficha.lesionPrincipal == "Herida en la cabeza")
        #expect(ficha.lugar == "Avenida de Prueba y Calle Ejemplo, Centro")
        #expect(ficha.comentarios == nil)
        #expect(ficha.estaCompleta)
    }

    @Test("Tolera acentos, negritas, números en palabras y frases como 'no se dijo'")
    func leerRespuestaConFormatoLibre() {
        let ficha = FichaIATexto.leer("""
        Aquí está la ficha:
        **1. Motivo:** Caída en casa
        **Lesionados:** una persona
        **Lesión principal:** No se dijo.
        **Lugar:** "Calle de Prueba 120"
        """)
        #expect(ficha.motivo == "Caída en casa")
        #expect(ficha.numLesionados == 1)
        #expect(ficha.lesionPrincipal == nil)
        #expect(ficha.lugar == "Calle de Prueba 120")
        #expect(FichaIATexto.leer("LESIONADOS: ninguno").numLesionados == 0)
        #expect(FichaIATexto.leer("LESIONADOS: no hay lesionados").numLesionados == 0)
        #expect(FichaIATexto.leer("LESIONADOS: no se dijo").numLesionados == nil)
    }

    @Test("Una negativa del modelo no manda nada y los textos largos se recortan al límite del servidor")
    func respuestaSinDatosYRecorte() {
        #expect(FichaIATexto.leer("Lo siento, no puedo ayudar con eso.").estaVacia)
        let largo = String(repeating: "a", count: 400)
        #expect(FichaIATexto.leer("LUGAR: \(largo)").lugar?.count == FichaIATexto.maximoLugar)
    }
}
