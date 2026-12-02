import Foundation
import os.log

/// Lit et écrit le résumé dans le conteneur partagé entre l'app et ses widgets.
struct WidgetSnapshotStore {
    static let appGroup = "group.fr.vincentlauriat.healthcheck"
    static let fileName = "widget-snapshot.json"

    /// Nul quand le conteneur partagé n'existe pas (App Group absent de la
    /// signature) : rien ne se lit, rien ne s'écrit.
    let directory: URL?

    init(directory: URL?) {
        self.directory = directory
    }

    static var shared: WidgetSnapshotStore {
        WidgetSnapshotStore(directory: FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroup))
    }

    private var fileURL: URL? { directory?.appendingPathComponent(Self.fileName) }

    /// Nul s'il n'y a pas de résumé, s'il est illisible ou d'une autre version.
    func read() -> WidgetSnapshot? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        guard let snapshot = try? Self.decoder.decode(WidgetSnapshot.self, from: data),
              snapshot.version == WidgetSnapshot.currentVersion else { return nil }
        return snapshot
    }

    func write(_ snapshot: WidgetSnapshot) throws {
        guard let fileURL else {
            os_log(.error, "Conteneur partagé indisponible : résumé des widgets non écrit")
            return
        }
        try Self.encoder.encode(snapshot).write(to: fileURL, options: .atomic)
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}
