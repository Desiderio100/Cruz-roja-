// Uso:
//     @Environment(Ubicacion.self) private var ubicacion
//
//     ubicacion.coordenada       // dónde estás según el GPS del teléfono (o nil si aún no sabemos)
//     ubicacion.rumbo            // hacia dónde vas o miras, en grados (0 = norte)
//     ubicacion.tienePermiso     // ¿ya nos dio permiso?
//     ubicacion.pedirPermiso()   // muestra la alerta de iOS
//
// Siempre es la ubicación REAL de la persona. El GPS no necesita internet: con o sin señal de
// datos, la app sabe dónde estás y calcula tu centro con el directorio guardado en el teléfono.
// Así nadie del equipo tiene que crear su propio CLLocationManager.

import CoreLocation
import Observation

@Observable
final class Ubicacion: NSObject, CLLocationManagerDelegate {
    private(set) var permiso: CLAuthorizationStatus = .notDetermined
    private(set) var coordenada: CLLocationCoordinate2D?
    /// Cuándo se tomó `coordenada`. Al abrir la app puede ser la última lectura que iOS ya tenía.
    private(set) var tomadaEn: Date?
    /// Hacia dónde vas (en carro, por el GPS) o hacia dónde apunta el teléfono
    /// (caminando, por la brújula). 0 = norte, 90 = este. Funciona sin internet.
    private(set) var rumbo: CLLocationDirection?
    /// La persona solo dio "ubicación aproximada": el centro más cercano puede no ser el correcto.
    private(set) var aproximada = false

    var tienePermiso: Bool { permiso == .authorizedWhenInUse || permiso == .authorizedAlways }
    var permisoNegado: Bool { permiso == .denied || permiso == .restricted }

    /// La última lectura tiene más de 5 minutos: probablemente todavía no hay señal de GPS.
    var esAntigua: Bool {
        guard let tomadaEn else { return false }
        return Date.now.timeIntervalSince(tomadaEn) > 5 * 60
    }

    @ObservationIgnored private let manager = CLLocationManager()
    /// En carro el teléfono va en el soporte y la brújula falla; usamos el GPS.
    @ObservationIgnored private var enMovimiento = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 50
        manager.headingFilter = 10
        permiso = manager.authorizationStatus
        aproximada = manager.accuracyAuthorization == .reducedAccuracy
    }

    func pedirPermiso() {
        manager.requestWhenInUseAuthorization()
    }

    // MARK: Avisos de iOS

    // Cuando cambia el permiso (también al abrir la app).
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        permiso = manager.authorizationStatus
        aproximada = manager.accuracyAuthorization == .reducedAccuracy
        guard tienePermiso else {
            // Si quitó el permiso, ya no mostramos dónde estaba.
            manager.stopUpdatingLocation()
            manager.stopUpdatingHeading()
            coordenada = nil
            tomadaEn = nil
            rumbo = nil
            return
        }
        // Mientras llega la primera lectura nueva, usa la última que iOS ya tiene (sirve sin internet).
        if coordenada == nil, let ultima = manager.location { usar(ultima) }
        manager.startUpdatingLocation()
        if CLLocationManager.headingAvailable() { manager.startUpdatingHeading() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let ultima = locations.last, ultima.horizontalAccuracy >= 0 else { return }
        usar(ultima)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading heading: CLHeading) {
        // Caminando o parado: el rumbo sale de la brújula.
        guard !enMovimiento, heading.headingAccuracy >= 0 else { return }
        rumbo = heading.trueHeading >= 0 ? heading.trueHeading : heading.magneticHeading
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Error temporal (p. ej. sin señal): iOS sigue intentando solo.
    }

    /// Toma una lectura del GPS: la guarda para Siri y decide de dónde sale el rumbo.
    private func usar(_ lectura: CLLocation) {
        coordenada = lectura.coordinate
        tomadaEn = lectura.timestamp
        UltimaUbicacion.guardar(lectura.coordinate)
        // Más de ~10 km/h: vas en carro → el rumbo sale del GPS.
        enMovimiento = lectura.speed > 3 && lectura.course >= 0
        if enMovimiento { rumbo = lectura.course }
    }
}
