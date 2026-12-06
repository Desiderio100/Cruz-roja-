import Foundation
import UserNotifications

@MainActor
enum RecordatoriosMedicamentos {
    private static let prefijo = "medicamento."
    private static let clave = "ficha.recordatoriosProgramados"

    private struct Programado {
        let nombre: String
        let dosis: String
        let horas: [Int]
    }

    static func pedirPermiso() async -> Bool {
        let centro = UNUserNotificationCenter.current()
        let ajustes = await centro.notificationSettings()
        switch ajustes.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            return (try? await centro.requestAuthorization(options: [.alert, .sound])) ?? false
        @unknown default:
            return false
        }
    }

    static func reprogramar(_ medicamentos: [MedicamentoFicha]) {
        let programados = medicamentos.filter(\.recordatorioActivo).map {
            Programado(nombre: $0.nombre, dosis: $0.dosis ?? "", horas: MedicamentoBorrador.leerHoras($0.horasRaw))
        }
        let almacen = UserDefaults.standard
        guard !programados.isEmpty || almacen.bool(forKey: clave) else { return }
        almacen.set(!programados.isEmpty, forKey: clave)

        let centro = UNUserNotificationCenter.current()
        Task {
            let anteriores = await centro.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefijo) }
            centro.removePendingNotificationRequests(withIdentifiers: anteriores)
            for (indice, medicamento) in programados.enumerated() {
                for minutos in medicamento.horas {
                    let contenido = UNMutableNotificationContent()
                    contenido.title = "Hora de tu medicamento"
                    contenido.body = medicamento.dosis.isEmpty ? medicamento.nombre : "\(medicamento.nombre) · \(medicamento.dosis)"
                    contenido.sound = .default
                    var hora = DateComponents()
                    hora.hour = minutos / 60
                    hora.minute = minutos % 60
                    let disparador = UNCalendarNotificationTrigger(dateMatching: hora, repeats: true)
                    let peticion = UNNotificationRequest(identifier: "\(prefijo)\(indice).\(minutos)",
                                                         content: contenido, trigger: disparador)
                    try? await centro.add(peticion)
                }
            }
        }
    }
}
