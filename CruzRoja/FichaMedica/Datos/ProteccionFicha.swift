// Ficha médica digital · Protección opcional con Face ID (o Touch ID, o el código del iPhone).
//
// Si la persona la activa, "Mi ficha médica" pide desbloquear antes de mostrarse. Se usa
// `.deviceOwnerAuthentication`: si Face ID falla o no está configurado, iOS ofrece el código del
// iPhone, así nadie se queda fuera de su propia ficha. Necesita NSFaceIDUsageDescription
// (CruzRoja-Info.plist).

import Foundation
import LocalAuthentication

/// Qué protección ofrece este iPhone.
enum TipoBiometria: Equatable {
    case faceID, touchID, opticID, soloCodigo, ninguna

    var nombre: String {
        switch self {
        case .faceID: "Face ID"
        case .touchID: "Touch ID"
        case .opticID: "Optic ID"
        case .soloCodigo: "el código del iPhone"
        case .ninguna: "—"
        }
    }

    var icono: String {
        switch self {
        case .faceID: "faceid"
        case .touchID: "touchid"
        case .opticID: "opticid"
        case .soloCodigo, .ninguna: "lock.fill"
        }
    }
}

/// Lo que la ficha necesita para desbloquearse. Las pruebas usan uno falso.
@MainActor
protocol Autenticador {
    func biometria() -> TipoBiometria
    func autenticar(motivo: String) async -> Bool
}

/// El de verdad, con LocalAuthentication.
@MainActor
struct AutenticadorDispositivo: Autenticador {
    func biometria() -> TipoBiometria {
        let contexto = LAContext()
        var error: NSError?
        if contexto.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            switch contexto.biometryType {
            case .faceID: return .faceID
            case .touchID: return .touchID
            case .opticID: return .opticID
            default: break
            }
        }
        return contexto.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) ? .soloCodigo : .ninguna
    }

    func autenticar(motivo: String) async -> Bool {
        let contexto = LAContext()
        contexto.localizedCancelTitle = "Cancelar"
        guard contexto.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            // Sin código ni biometría configurados no hay con qué proteger: se deja pasar
            // para que la persona no pierda acceso a su ficha.
            return true
        }
        return (try? await contexto.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: motivo)) ?? false
    }
}
