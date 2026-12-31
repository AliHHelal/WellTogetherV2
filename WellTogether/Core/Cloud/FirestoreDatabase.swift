import Foundation
import FirebaseFirestore

/// The real database. The only file, with FirebaseAuthService and BackendConfig, that talks to Firebase.
final class FirestoreDatabase: CloudDatabase {
    private var store: Firestore { Firestore.firestore() }

    /// Sends all changes as one group: either all are saved or none.
    func commit(_ writes: [CloudWrite], completion: @escaping (Error?) -> Void) {
        let batch = store.batch()
        for write in writes {
            switch write {
            case .set(let path, let fields): batch.setData(Self.outgoing(fields), forDocument: store.document(path))
            case .update(let path, let fields): batch.updateData(Self.outgoing(fields), forDocument: store.document(path))
            case .delete(let path): batch.deleteDocument(store.document(path))
            }
        }
        batch.commit(completion: completion)
    }

    func listen(_ query: CloudQuery,
                onChange: @escaping (CloudSnapshot) -> Void,
                onError: @escaping (Error) -> Void) -> CloudListener {
        let registration: ListenerRegistration
        if query.isDocument {
            registration = store.document(query.path).addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let error { onError(error) }
                guard let snapshot else { return }
                let documents = Self.document(snapshot).map { [$0] } ?? []
                onChange(CloudSnapshot(documents: documents, isFromCache: snapshot.metadata.isFromCache))
            }
        } else {
            registration = reference(query).addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let error { onError(error) }
                guard let snapshot else { return }
                onChange(CloudSnapshot(documents: snapshot.documents.compactMap(Self.document),
                                       isFromCache: snapshot.metadata.isFromCache))
            }
        }
        return Listener(registration)
    }

    /// Reads the data once, either one document or a list.
    func fetch(_ query: CloudQuery, completion: @escaping (Result<[CloudDocument], Error>) -> Void) {
        if query.isDocument {
            store.document(query.path).getDocument { snapshot, error in
                if let error { return completion(.failure(error)) }
                completion(.success(snapshot.flatMap(Self.document).map { [$0] } ?? []))
            }
        } else {
            reference(query).getDocuments { snapshot, error in
                if let error { return completion(.failure(error)) }
                completion(.success(snapshot?.documents.compactMap(Self.document) ?? []))
            }
        }
    }

    /// Builds the Firestore query with its conditions.
    private func reference(_ query: CloudQuery) -> Query {
        var result: Query = store.collection(query.path)
        for filter in query.filters {
            switch filter {
            case .equal(let field, let value): result = result.whereField(field, isEqualTo: value)
            case .arrayContains(let field, let value): result = result.whereField(field, arrayContains: value)
            }
        }
        return result.limit(to: query.limit)
    }

    // MARK: Values

    /// Turns a Firestore document into the app's own type.
    private static func document(_ snapshot: DocumentSnapshot) -> CloudDocument? {
        guard let fields = snapshot.data(with: .estimate) else { return nil }
        return CloudDocument(id: snapshot.documentID, data: fields.mapValues(incoming))
    }

    /// Changes Firestore dates into Swift dates, also inside lists and maps.
    private static func incoming(_ value: Any) -> Any {
        if let timestamp = value as? Timestamp { return timestamp.dateValue() }
        if let list = value as? [Any] { return list.map(incoming) }
        if let map = value as? [String: Any] { return map.mapValues(incoming) }
        return value
    }

    /// Changes the app's special values, such as the server's time, into Firestore's own.
    private static func outgoing(_ fields: [String: Any]) -> [String: Any] {
        fields.mapValues { value in
            guard let special = value as? CloudValue else { return value }
            switch special {
            case .serverTime: return FieldValue.serverTimestamp()
            case .addToArray(let items): return FieldValue.arrayUnion(items)
            case .removeFromArray(let items): return FieldValue.arrayRemove(items)
            case .deleteField: return FieldValue.delete()
            }
        }
    }

    /// Keeps the Firestore listener, so that it can be stopped later.
    private final class Listener: CloudListener {
        private let registration: ListenerRegistration
        init(_ registration: ListenerRegistration) { self.registration = registration }
        func stop() { registration.remove() }
    }
}
