//
//  Configuracion.swift
//  Compartido por TODAS las pantallas (Comun/).
//
//  Aquí vive la dirección del backend. Si cambia (otra IP, el dominio real),
//  se cambia en este único archivo y todas las pantallas se enteran.
//

import Foundation

enum Configuracion {
    /// Dirección base del backend (la API que habla con la base de datos).
    /// La app NUNCA se conecta directo a MySQL: siempre pasa por esta API.
    static let apiBaseURL: URL = {
        #if DEBUG && targetEnvironment(simulator)
        // Simulador: el backend corre en tu Mac.
        return URL(string: "http://localhost:3000")!
        #elseif DEBUG
        // "My Mac (Designed for iPhone)": la app corre en la misma Mac que el backend.
        if ProcessInfo.processInfo.isiOSAppOnMac { return URL(string: "http://localhost:3000")! }
        // iPhone real: la IP de la Mac donde corre el backend (misma red Wi‑Fi).
        // Cambia cada vez que la Mac se conecta a otra red: actualízala aquí.
        return URL(string: "http://192.168.1.21:3000")!
        #else
        // Producción: cambia por el dominio real del backend. Siempre https.
        return URL(string: "https://api.tu-dominio.com")!
        #endif
    }()

    /// La misma dirección como texto, sin "/" al final (la usa el módulo de citas).
    static var urlBase: String { apiBaseURL.absoluteString }

    /// Delegación que usa la agenda de citas por ahora (2 = Cruz Roja Monterrey, Sede Alfonso
    /// Reyes, después de db/14_directorio_nuevo_leon.sql).
    /// Provisional: cuando la pantalla de delegaciones entregue la más cercana, se toma de ahí.
    static let delegacionId = 2

    /// Botón Donar de la pantalla principal: abre el canal oficial de Cruz Roja Mexicana.
    /// Cambiar por la página exacta de donativos que nos dé el socio formador.
    static let urlDonar = URL(string: "https://www.cruzrojamexicana.org.mx")!

    /// El directorio de delegaciones ya es el OFICIAL (db/14_directorio_nuevo_leon.sql): los
    /// números son líneas reales de Cruz Roja. Mientras desarrollamos (compilación Debug) la app
    /// pide confirmación antes de marcar, para no llamar por accidente al probar en un iPhone.
    /// En la versión publicada (Release) marca directo: en una emergencia no hay que estorbar.
    static let confirmarAntesDeMarcar: Bool = {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }()
}
