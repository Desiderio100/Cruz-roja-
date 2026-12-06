// Ficha médica digital · Dónde y cómo se guarda (SwiftData, solo en este iPhone).
//
//   • La base vive en Application Support/FichaMedica/, con protección de archivos de iOS
//     (`completeUnlessOpen`): cifrada mientras el iPhone está bloqueado.
//   • Se excluye del respaldo de iCloud: son datos médicos y la ficha no se sincroniza.
//   • Si la base no se puede abrir, la app NO se cae: usa una en memoria y lo avisa. La
//     emergencia nunca debe depender de la ficha médica.
//   • Funciona sin internet: nada de esto pasa por el servidor.

import Foundation
import OSLog
import SwiftData

@MainActor
enum AlmacenFichaMedica {
    static let modelos: [any PersistentModel.Type] = [
        FichaMedica.self, AlergiaFicha.self, MedicamentoFicha.self, ContactoEmergenciaFicha.self,
    ]

    private static let registro = Logger(subsystem: "mx.tec.elrebano.CruzRoja", category: "FichaMedica")

    /// true si la base del teléfono no se pudo abrir y se está usando una en memoria.
    private(set) static var soloEnMemoria = false

    private static var contenedorUnico: ModelContainer?

    static func contenedorCompartido() -> ModelContainer {
        if let contenedorUnico { return contenedorUnico }
        let nuevo = crearContenedor()
        contenedorUnico = nuevo
        return nuevo
    }

    /// El contenedor de la app. Se crea una vez (CruzRojaApp).
    static func crearContenedor() -> ModelContainer {
        let esquema = Schema(modelos)
        do {
            let carpeta = try carpetaProtegida()
            // cloudKitDatabase: .none → nunca se sincroniza con iCloud, aunque la app lo active.
            let configuracion = ModelConfiguration("FichaMedica", schema: esquema,
                                                   url: carpeta.appending(path: "ficha.store"),
                                                   cloudKitDatabase: .none)
            return try ModelContainer(for: esquema, configurations: configuracion)
        } catch {
            registro.error("No se pudo abrir la ficha médica: \(error.localizedDescription, privacy: .public)")
            soloEnMemoria = true
            return contenedorEnMemoria()
        }
    }

    /// Contenedor que no escribe a disco: para las pruebas y como respaldo.
    static func contenedorEnMemoria() -> ModelContainer {
        let esquema = Schema(modelos)
        // Con un esquema fijo y en memoria no hay archivo que pueda fallar.
        // swiftlint:disable:next force_try
        return try! ModelContainer(for: esquema, configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }

    /// La ficha de esta instalación, o nil si la persona todavía no la ha llenado.
    static func ficha(en contexto: ModelContext) -> FichaMedica? {
        var consulta = FetchDescriptor<FichaMedica>(sortBy: [SortDescriptor(\.creadaEn)])
        consulta.fetchLimit = 1
        return (try? contexto.fetch(consulta))?.first
    }

    /// Guarda el borrador: crea la ficha si no existía.
    @discardableResult
    static func guardar(_ borrador: BorradorFicha, en contexto: ModelContext, ahora: Date = .now) throws -> FichaMedica {
        let ficha = ficha(en: contexto) ?? {
            let nueva = FichaMedica()
            nueva.creadaEn = ahora
            contexto.insert(nueva)
            return nueva
        }()
        borrador.aplicar(a: ficha, en: contexto, ahora: ahora)
        try contexto.save()
        RecordatoriosMedicamentos.reprogramar(ficha.medicamentos)
        return ficha
    }

    /// Borra la ficha completa (con alergias, medicamentos y contactos). El nombre y el
    /// teléfono de la cuenta no se tocan: siguen en Perfil.
    static func eliminar(en contexto: ModelContext) throws {
        for ficha in (try? contexto.fetch(FetchDescriptor<FichaMedica>())) ?? [] {
            contexto.delete(ficha)
        }
        try contexto.save()
        RecordatoriosMedicamentos.reprogramar([])
    }

    /// Carpeta de la base con protección de archivos y fuera del respaldo de iCloud.
    private static func carpetaProtegida() throws -> URL {
        var carpeta = URL.applicationSupportDirectory.appending(path: "FichaMedica", directoryHint: .isDirectory)
        let archivos = FileManager.default
        if !archivos.fileExists(atPath: carpeta.path) {
            try archivos.createDirectory(at: carpeta, withIntermediateDirectories: true,
                                         attributes: [.protectionKey: FileProtectionType.completeUnlessOpen])
        }
        var valores = URLResourceValues()
        valores.isExcludedFromBackup = true
        try? carpeta.setResourceValues(valores)
        return carpeta
    }
}
