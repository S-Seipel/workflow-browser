import Foundation

/// The portable document contains organization and preferences, never web views,
/// cookies, passwords, or a serialized JavaScript execution state.
public struct BrowserState: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var profiles: [BrowserProfile]
    public var selectedProfileID: UUID?
    public var settings: BrowserSettings
    /// Newest entry first.
    public var recentlyClosed: [ClosedTab]

    public init(
        schemaVersion: Int = BrowserState.currentSchemaVersion,
        profiles: [BrowserProfile] = [],
        selectedProfileID: UUID? = nil,
        settings: BrowserSettings = BrowserSettings(),
        recentlyClosed: [ClosedTab] = []
    ) {
        self.schemaVersion = schemaVersion
        self.profiles = profiles
        self.selectedProfileID = selectedProfileID
        self.settings = settings
        self.recentlyClosed = recentlyClosed
    }

    public var selectedProfile: BrowserProfile? {
        profiles.first(where: { $0.id == selectedProfileID }) ?? profiles.first
    }

    public var selectedWorkflow: Workflow? { selectedProfile?.selectedWorkflow }
    public var selectedTab: BrowserTab? { selectedWorkflow?.selectedTab }

    /// Includes archived workflows, so a runtime can enforce one global budget.
    public var allTabs: [TabLocation] {
        profiles.flatMap { profile in
            profile.workflows.flatMap { workflow in
                workflow.tabs.map {
                    TabLocation(profileID: profile.id, workflowID: workflow.id, tab: $0)
                }
            }
        }
    }

    public func location(of tabID: UUID) -> TabLocation? {
        for profile in profiles {
            for workflow in profile.workflows {
                if let tab = workflow.tabs.first(where: { $0.id == tabID }) {
                    return TabLocation(profileID: profile.id, workflowID: workflow.id, tab: tab)
                }
            }
        }
        return nil
    }

    public static func starter(at date: Date = Date()) -> BrowserState {
        func tab(_ title: String, _ url: String) -> BrowserTab {
            BrowserTab(title: title, url: url, createdAt: date, lastAccessedAt: date)
        }

        let relaxTab = tab("YouTube", "https://www.youtube.com/")
        let relax = Workflow(name: "Relax", tabs: [relaxTab], selectedTabID: relaxTab.id)
        let searchTab = BrowserTab(title: "Inicio", createdAt: date, lastAccessedAt: date)
        let searches = Workflow(
            name: "Búsquedas de trabajo",
            tabs: [searchTab, tab("Gmail", "https://mail.google.com/"), tab("ChatGPT", "https://chatgpt.com/")],
            selectedTabID: searchTab.id
        )
        let personal = BrowserProfile(
            name: "Personal",
            colorHex: "#7565A6",
            workflows: [relax, searches],
            selectedWorkflowID: searches.id
        )

        let githubTab = tab("GitHub", "https://github.com/")
        let belavi = Workflow(name: "Belavi", tabs: [githubTab], selectedTabID: githubTab.id)
        let linkedinTab = tab("LinkedIn", "https://www.linkedin.com/")
        let outreach = Workflow(name: "Captación", tabs: [linkedinTab], selectedTabID: linkedinTab.id)
        let professional = BrowserProfile(
            name: "Profesional",
            colorHex: "#3A7A79",
            workflows: [belavi, outreach],
            selectedWorkflowID: belavi.id
        )
        return BrowserState(profiles: [personal, professional], selectedProfileID: personal.id)
    }
}

public struct BrowserProfile: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var colorHex: String
    public var dataStoreID: UUID
    public var workflows: [Workflow]
    public var selectedWorkflowID: UUID?

    public init(
        id: UUID = UUID(),
        name: String = "Nuevo perfil",
        colorHex: String = "#7565A6",
        dataStoreID: UUID = UUID(),
        workflows: [Workflow] = [],
        selectedWorkflowID: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.dataStoreID = dataStoreID
        self.workflows = workflows
        self.selectedWorkflowID = selectedWorkflowID
    }

    public var selectedWorkflow: Workflow? {
        workflows.first(where: { $0.id == selectedWorkflowID && !$0.isArchived })
            ?? workflows.first(where: { !$0.isArchived })
    }
}

public struct Workflow: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var tabs: [BrowserTab]
    public var selectedTabID: UUID?
    public var isArchived: Bool

    public init(
        id: UUID = UUID(),
        name: String = "Nuevo workflow",
        tabs: [BrowserTab] = [],
        selectedTabID: UUID? = nil,
        isArchived: Bool = false
    ) {
        self.id = id
        self.name = name
        self.tabs = tabs
        self.selectedTabID = selectedTabID
        self.isArchived = isArchived
    }

    public var selectedTab: BrowserTab? {
        tabs.first(where: { $0.id == selectedTabID }) ?? tabs.first
    }
}

public struct BrowserTab: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    /// A restorable URL, not necessarily the transient address currently loading.
    public var url: String?
    public var isPinned: Bool
    public var isProtected: Bool
    public var keepAlive: Bool
    public var createdAt: Date
    public var lastAccessedAt: Date

    public init(
        id: UUID = UUID(),
        title: String = "Nueva pestaña",
        url: String? = nil,
        isPinned: Bool = false,
        isProtected: Bool = false,
        keepAlive: Bool = false,
        createdAt: Date = Date(),
        lastAccessedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.url = url
        self.isPinned = isPinned
        self.isProtected = isProtected
        self.keepAlive = keepAlive
        self.createdAt = createdAt
        self.lastAccessedAt = lastAccessedAt
    }
}

public struct BrowserSettings: Codable, Equatable, Sendable {
    public var retainedTabCount: Int
    public var blockingEnabled: Bool
    public var allowedHosts: [String]
    public var inspectorEnabled: Bool
    public var googleSearchDarkEnabled: Bool

    public init(
        retainedTabCount: Int = 3,
        blockingEnabled: Bool = true,
        allowedHosts: [String] = [],
        inspectorEnabled: Bool = true,
        googleSearchDarkEnabled: Bool = true
    ) {
        self.retainedTabCount = retainedTabCount
        self.blockingEnabled = blockingEnabled
        self.allowedHosts = allowedHosts
        self.inspectorEnabled = inspectorEnabled
        self.googleSearchDarkEnabled = googleSearchDarkEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case retainedTabCount, blockingEnabled, allowedHosts, inspectorEnabled
        case googleSearchDarkEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        retainedTabCount = try container.decode(Int.self, forKey: .retainedTabCount)
        blockingEnabled = try container.decode(Bool.self, forKey: .blockingEnabled)
        allowedHosts = try container.decode([String].self, forKey: .allowedHosts)
        inspectorEnabled = try container.decode(Bool.self, forKey: .inspectorEnabled)
        // Earlier schema-1 documents have no Google appearance preference.
        // Only absence uses the new default; malformed stored values still fail.
        if container.contains(.googleSearchDarkEnabled) {
            googleSearchDarkEnabled = try container.decode(Bool.self, forKey: .googleSearchDarkEnabled)
        } else {
            googleSearchDarkEnabled = true
        }
    }
}

public struct ClosedTab: Codable, Equatable, Sendable {
    public var tab: BrowserTab
    public var profileID: UUID
    public var workflowID: UUID
    public var closedAt: Date
    public var originalIndex: Int

    public init(
        tab: BrowserTab = BrowserTab(),
        profileID: UUID = UUID(),
        workflowID: UUID = UUID(),
        closedAt: Date = Date(),
        originalIndex: Int = 0
    ) {
        self.tab = tab
        self.profileID = profileID
        self.workflowID = workflowID
        self.closedAt = closedAt
        self.originalIndex = originalIndex
    }
}

public struct TabLocation: Codable, Equatable, Sendable {
    public var profileID: UUID
    public var workflowID: UUID
    public var tab: BrowserTab

    public init(profileID: UUID = UUID(), workflowID: UUID = UUID(), tab: BrowserTab = BrowserTab()) {
        self.profileID = profileID
        self.workflowID = workflowID
        self.tab = tab
    }
}

public enum BrowserStateValidationError: Error, Equatable, LocalizedError, Sendable {
    case unsupportedSchemaVersion(Int)
    case duplicateIdentifier(UUID)
    case duplicateDataStoreIdentifier(UUID)
    case invalidDataStoreIdentifier
    case invalidSelection
    case invalidRetentionLimit
    case unsafePersistentURL(tabID: UUID)
    case invalidDate(tabID: UUID)

    public var errorDescription: String? {
        switch self {
        case .unsupportedSchemaVersion(let version):
            return "La versión de datos \(version) no es compatible. No se modificó el documento."
        case .duplicateIdentifier:
            return "El documento contiene identificadores repetidos."
        case .duplicateDataStoreIdentifier:
            return "Dos perfiles comparten un identificador de datos web."
        case .invalidDataStoreIdentifier:
            return "Un perfil contiene un identificador de datos web inválido."
        case .invalidSelection:
            return "El documento contiene una selección que no pertenece a su contexto."
        case .invalidRetentionLimit:
            return "El número de pestañas retenidas no puede ser negativo."
        case .unsafePersistentURL:
            return "Una dirección no es apta para el guardado local. No se guardó el documento."
        case .invalidDate:
            return "El documento contiene una fecha de pestaña inválida."
        }
    }
}

extension BrowserState {
    public func validate() throws {
        guard schemaVersion == Self.currentSchemaVersion else {
            throw BrowserStateValidationError.unsupportedSchemaVersion(schemaVersion)
        }
        guard settings.retainedTabCount >= 0 else {
            throw BrowserStateValidationError.invalidRetentionLimit
        }
        var ids = Set<UUID>()
        var stores = Set<UUID>()
        func insert(_ id: UUID) throws {
            guard ids.insert(id).inserted else {
                throw BrowserStateValidationError.duplicateIdentifier(id)
            }
        }
        func checkTab(_ tab: BrowserTab) throws {
            try insert(tab.id)
            guard tab.createdAt.timeIntervalSinceReferenceDate.isFinite,
                  tab.lastAccessedAt.timeIntervalSinceReferenceDate.isFinite else {
                throw BrowserStateValidationError.invalidDate(tabID: tab.id)
            }
            if let storedURL = tab.url {
                guard let url = URL(string: storedURL),
                      url.user == nil, url.password == nil,
                      URLPolicy.persistentURL(url) != nil else {
                    throw BrowserStateValidationError.unsafePersistentURL(tabID: tab.id)
                }
            }
        }
        if let selection = selectedProfileID, !profiles.contains(where: { $0.id == selection }) {
            throw BrowserStateValidationError.invalidSelection
        }
        for profile in profiles {
            try insert(profile.id)
            guard profile.dataStoreID != UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)) else {
                throw BrowserStateValidationError.invalidDataStoreIdentifier
            }
            guard stores.insert(profile.dataStoreID).inserted else {
                throw BrowserStateValidationError.duplicateDataStoreIdentifier(profile.dataStoreID)
            }
            if let selection = profile.selectedWorkflowID,
               !profile.workflows.contains(where: { $0.id == selection && !$0.isArchived }) {
                throw BrowserStateValidationError.invalidSelection
            }
            for workflow in profile.workflows {
                try insert(workflow.id)
                if let selection = workflow.selectedTabID,
                   !workflow.tabs.contains(where: { $0.id == selection }) {
                    throw BrowserStateValidationError.invalidSelection
                }
                for tab in workflow.tabs { try checkTab(tab) }
            }
        }
        for closed in recentlyClosed {
            try checkTab(closed.tab)
            guard closed.closedAt.timeIntervalSinceReferenceDate.isFinite else {
                throw BrowserStateValidationError.invalidDate(tabID: closed.tab.id)
            }
        }
    }
}
