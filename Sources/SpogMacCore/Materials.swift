import Foundation

/// What a linked folder is used for.
public enum MaterialCategory: String, Codable, CaseIterable {
    case submission
    case theory
    case other

    public func displayTitle(for language: AppLanguage) -> String {
        let strings = PlannerStrings(language: language)
        switch self {
        case .submission: return strings.materialsCategorySubmission
        case .theory: return strings.materialsCategoryTheory
        case .other: return strings.materialsCategoryOther
        }
    }
}

/// A folder on this Mac that holds materials for labs, submissions, or theory prep.
/// The bookmark lets the app reopen the folder even if the path changes or the app is sandboxed later.
public struct MaterialFolder: Identifiable, Codable, Equatable {
    public let id: UUID
    public var name: String
    public var path: String
    public var category: MaterialCategory
    public var bookmark: Data?
    public var addedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        path: String,
        category: MaterialCategory = .submission,
        bookmark: Data? = nil,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.path = path
        self.category = category
        self.bookmark = bookmark
        self.addedAt = addedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, path, category, bookmark, addedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.path = try container.decode(String.self, forKey: .path)
        self.category = try container.decodeIfPresent(MaterialCategory.self, forKey: .category) ?? .submission
        self.bookmark = try container.decodeIfPresent(Data.self, forKey: .bookmark)
        self.addedAt = try container.decodeIfPresent(Date.self, forKey: .addedAt) ?? Date()
    }
}

public enum MaterialError: Error, Equatable {
    case emptyName
    case emptyPath
    case duplicate
    case notFound
}

public struct MaterialsLibrary: Codable, Equatable {
    public private(set) var folders: [MaterialFolder]

    public init(folders: [MaterialFolder] = []) {
        self.folders = folders
    }

    private func normalizedPath(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.path
    }

    @discardableResult
    public mutating func addFolder(
        name: String,
        path: String,
        category: MaterialCategory = .submission,
        bookmark: Data? = nil,
        date: Date = Date()
    ) throws -> MaterialFolder {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { throw MaterialError.emptyName }
        guard !trimmedPath.isEmpty else { throw MaterialError.emptyPath }
        let normalized = normalizedPath(trimmedPath)
        let isDuplicate = folders.contains {
            normalizedPath($0.path) == normalized
        }
        guard !isDuplicate else { throw MaterialError.duplicate }

        let folder = MaterialFolder(
            name: trimmedName,
            path: normalized,
            category: category,
            bookmark: bookmark,
            addedAt: date
        )
        folders.append(folder)
        return folder
    }

    public mutating func rename(id: UUID, name: String) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw MaterialError.emptyName }
        guard let index = folders.firstIndex(where: { $0.id == id }) else {
            throw MaterialError.notFound
        }
        folders[index].name = trimmed
    }

    public mutating func setCategory(id: UUID, category: MaterialCategory) throws {
        guard let index = folders.firstIndex(where: { $0.id == id }) else {
            throw MaterialError.notFound
        }
        folders[index].category = category
    }

    @discardableResult
    public mutating func remove(id: UUID) -> Bool {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return false }
        folders.remove(at: index)
        return true
    }

    public func folder(id: UUID) -> MaterialFolder? {
        folders.first { $0.id == id }
    }

    public func folders(in category: MaterialCategory?) -> [MaterialFolder] {
        guard let category else { return folders }
        return folders.filter { $0.category == category }
    }
}

public enum MaterialsStore {
    public static func load(from url: URL) -> MaterialsLibrary {
        guard let data = try? Data(contentsOf: url) else {
            return MaterialsLibrary()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(MaterialsLibrary.self, from: data)) ?? MaterialsLibrary()
    }

    public static func save(_ library: MaterialsLibrary, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(library)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
