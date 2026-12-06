import CryptoKit
import Foundation
import Security

enum ConexionSegura {
    static let pines: Set<String> = []

    static let sesion: URLSession = {
        #if DEBUG
        return URLSession.shared
        #else
        if pines.isEmpty { return URLSession.shared }
        return URLSession(configuration: .default, delegate: DelegadoDePines(pines: pines), delegateQueue: nil)
        #endif
    }()
}

final class DelegadoDePines: NSObject, URLSessionDelegate {
    private let pines: Set<String>

    init(pines: Set<String>) {
        self.pines = pines
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let confianza = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        var falla: CFError?
        guard SecTrustEvaluateWithError(confianza, &falla),
              let cadena = SecTrustCopyCertificateChain(confianza) as? [SecCertificate],
              cadena.contains(where: { pines.contains(Self.huella(de: $0)) }) else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }
        completionHandler(.useCredential, URLCredential(trust: confianza))
    }

    static func huella(de certificado: SecCertificate) -> String {
        guard let clave = SecCertificateCopyKey(certificado),
              let datos = SecKeyCopyExternalRepresentation(clave, nil) as Data?,
              let atributos = SecKeyCopyAttributes(clave) as? [String: Any],
              let tipo = atributos[kSecAttrKeyType as String] as? String,
              let bits = atributos[kSecAttrKeySizeInBits as String] as? Int,
              let encabezado = encabezado(tipo: tipo, bits: bits) else { return "" }
        var completo = Data(encabezado)
        completo.append(datos)
        return Data(SHA256.hash(data: completo)).base64EncodedString()
    }

    private static func encabezado(tipo: String, bits: Int) -> [UInt8]? {
        if tipo == (kSecAttrKeyTypeRSA as String) {
            if bits == 2048 {
                return [0x30, 0x82, 0x01, 0x22, 0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x01, 0x0f, 0x00]
            }
            if bits == 4096 {
                return [0x30, 0x82, 0x02, 0x22, 0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x02, 0x0f, 0x00]
            }
        }
        if tipo == (kSecAttrKeyTypeECSECPrimeRandom as String) {
            if bits == 256 {
                return [0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03, 0x42, 0x00]
            }
            if bits == 384 {
                return [0x30, 0x76, 0x30, 0x10, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x05, 0x2b, 0x81, 0x04, 0x00, 0x22, 0x03, 0x62, 0x00]
            }
        }
        return nil
    }
}
