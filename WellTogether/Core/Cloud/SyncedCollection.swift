import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ SyncedCollection — keeps one list in a store equal to one collection.    │
// │ SHARED (Sprint 5, Ali).                                                  │
// │                                                                          │
// │   store changes  → `push(items)` sends only what is different            │
// │   server changes → `onChange(items)` and the store shows them            │
// │                                                                          │
// │ A refused change comes back through `onChange` with the old value, so    │
// │ the screen never keeps something that was not saved.                     │
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps one list in the app and one Firestore collection the same.
final class SyncedCollection<Item: Codable & Equatable> {
    private let context: CloudContext
    private let query: CloudQuery
    private let name: String
    /// What the server has, as far as we know.
    private(set) var items: [String: Item] = [:]
    private(set) var isLoaded = false
    /// Changes made before the first answer arrived.
    private var early: [String: Item]?
    private var listener: CloudListener?
    private var onChange: (([String: Item]) -> Void)?

    /// Prepares the search. Nothing is loaded until start() is called.
    init(_ path: String, filters: [CloudQuery.Filter] = [], limit: Int = 1_000, context: CloudContext) {
        self.context = context
        self.query = CloudQuery(path: path, filters: filters, limit: limit)
        self.name = path
    }

    /// `required`: the app waits for this before it shows the first screen.
    func start(required: Bool = true, onChange: @escaping ([String: Item]) -> Void) {
        self.onChange = onChange
        if required { context.wait(for: name) }
        listener = context.database.listen(query, onChange: { [weak self] snapshot in
            self?.receive(snapshot)
        }, onError: { [weak self] error in
            guard let self else { return }
            context.report(error)
            context.arrived(name)   // never leave the member on the loading screen
        })
    }

    /// Stops listening for changes.
    func stop() {
        listener?.stop()
        listener = nil
        onChange = nil
    }

    /// Handles new data from the server and tells the store when something changed.
    private func receive(_ snapshot: CloudSnapshot) {
        // An empty answer from the phone's cache only means "not known yet".
        if snapshot.isFromCache && snapshot.documents.isEmpty && !isLoaded { return }

        var fresh: [String: Item] = [:]
        for document in snapshot.documents {
            if let item = CloudCoder.decode(Item.self, from: document.data) { fresh[document.id] = item }
        }
        let isFirst = !isLoaded
        guard isFirst || fresh != items else { return }
        isLoaded = true
        items = fresh
        if let early {
            self.early = nil
            var merged = fresh
            for (id, item) in early where merged[id] == nil { merged[id] = item }
            onChange?(merged)
            push(merged)
        } else {
            onChange?(fresh)
        }
        if isFirst { context.arrived(name) }
    }

    /// Makes the collection equal to `wanted`: adds, replaces and deletes documents as needed.
    func push(_ wanted: [String: Item]) {
        guard isLoaded else {
            early = wanted
            return
        }
        var writes: [CloudWrite] = []
        for (id, item) in wanted where items[id] != item {
            guard let fields = CloudCoder.encode(item) else { continue }
            writes.append(.set("\(query.path)/\(id)", fields))
        }
        for id in items.keys where wanted[id] == nil {
            writes.append(.delete("\(query.path)/\(id)"))
        }
        guard !writes.isEmpty else { return }
        items = wanted
        context.send(writes)
    }

    func push(_ wanted: [Item], id: (Item) -> String) {
        push(Dictionary(wanted.map { (id($0), $0) }, uniquingKeysWith: { _, last in last }))
    }
}

/// The same for ONE document. `value` is nil when it does not exist yet.
final class SyncedDocument<Value: Codable & Equatable> {
    private let context: CloudContext
    private let path: String
    private(set) var value: Value?
    private(set) var isLoaded = false
    private var early: Value?
    private var listener: CloudListener?

    /// Prepares one document. Nothing is loaded until start() is called.
    init(_ path: String, context: CloudContext) {
        self.path = path
        self.context = context
    }

    /// Listens to the document and reports every new version of it.
    func start(required: Bool = true, onOffline: ((Bool) -> Void)? = nil, onChange: @escaping (Value?) -> Void) {
        if required { context.wait(for: path) }
        listener = context.database.listen(CloudQuery(path: path), onChange: { [weak self] snapshot in
            guard let self else { return }
            onOffline?(snapshot.isFromCache)
            if snapshot.isFromCache && snapshot.documents.isEmpty && !isLoaded { return }
            let fresh = snapshot.documents.first.flatMap { CloudCoder.decode(Value.self, from: $0.data) }
            let isFirst = !isLoaded
            guard isFirst || fresh != value else { return }
            isLoaded = true
            value = fresh
            onChange(fresh)
            if let early {
                self.early = nil
                push(early)
            }
            if isFirst { context.arrived(path) }
        }, onError: { [weak self] error in
            guard let self else { return }
            context.report(error)
            context.arrived(path)
        })
    }

    /// Stops listening for changes.
    func stop() {
        listener?.stop()
        listener = nil
    }

    /// Saves the document, but only when it is really different.
    func push(_ wanted: Value) {
        guard isLoaded else {
            early = wanted
            return
        }
        guard wanted != value, let fields = CloudCoder.encode(wanted) else { return }
        value = wanted
        context.send([.set(path, fields)])
    }

    /// Deletes the document.
    func remove() {
        guard value != nil else { return }
        value = nil
        context.send([.delete(path)])
    }
}
