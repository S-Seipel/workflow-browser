import Foundation

public enum BrowserAction: Equatable, Sendable {
    case selectProfile(UUID)
    case selectWorkflow(profileID: UUID, workflowID: UUID)
    case selectTab(workflowID: UUID, tabID: UUID)
    case createProfile(name: String)
    case renameProfile(UUID, String)
    case deleteProfile(UUID)
    case createWorkflow(profileID: UUID, name: String)
    case renameWorkflow(UUID, String)
    case archiveWorkflow(UUID, Bool)
    case deleteWorkflow(UUID)
    case duplicateWorkflow(UUID)
    case createTab(workflowID: UUID, url: String?)
    case closeTab(UUID)
    case reopenLastClosedTab
    case moveTab(tabID: UUID, toWorkflowID: UUID)
    case updateTabMetadata(tabID: UUID, title: String?, url: String?)
    case setTabPinned(UUID, Bool)
    case setTabProtected(UUID, Bool)
    case setTabKeepAlive(UUID, Bool)
    case setSettings(BrowserSettings)
}

extension BrowserState {
    /// Structural transitions are independent of WKWebView. A runtime must
    /// recreate a view if its tab moves to another profile's data store.
    /// Unknown identifiers are ignored; the last profile/workflow is retained.
    public mutating func apply(_ action: BrowserAction, at date: Date = Date()) {
        defer { normalizeSelections() }

        switch action {
        case .selectProfile(let id):
            guard profiles.contains(where: { $0.id == id }) else { return }
            selectedProfileID = id
            touchSelectedTab(at: date)

        case .selectWorkflow(let profileID, let workflowID):
            guard let p = profiles.firstIndex(where: { $0.id == profileID }),
                  let w = profiles[p].workflows.firstIndex(where: { $0.id == workflowID && !$0.isArchived }) else {
                return
            }
            selectedProfileID = profileID
            profiles[p].selectedWorkflowID = profiles[p].workflows[w].id
            touchSelectedTab(at: date)

        case .selectTab(let workflowID, let tabID):
            guard let (p, w) = workflowIndices(workflowID),
                  !profiles[p].workflows[w].isArchived,
                  let t = profiles[p].workflows[w].tabs.firstIndex(where: { $0.id == tabID }) else {
                return
            }
            selectedProfileID = profiles[p].id
            profiles[p].selectedWorkflowID = workflowID
            profiles[p].workflows[w].selectedTabID = tabID
            profiles[p].workflows[w].tabs[t].lastAccessedAt = date

        case .createProfile(let name):
            let tab = BrowserTab(createdAt: date, lastAccessedAt: date)
            let workflow = Workflow(name: "General", tabs: [tab], selectedTabID: tab.id)
            let colors = ["#7565A6", "#3A7A79", "#A66B45", "#567DA0"]
            let profile = BrowserProfile(
                name: nonemptyName(name, fallback: "Nuevo perfil"),
                colorHex: colors[profiles.count % colors.count],
                workflows: [workflow],
                selectedWorkflowID: workflow.id
            )
            profiles.append(profile)
            selectedProfileID = profile.id

        case .renameProfile(let id, let name):
            guard let p = profiles.firstIndex(where: { $0.id == id }),
                  let name = trimmedNonempty(name) else { return }
            profiles[p].name = name

        case .deleteProfile(let id):
            guard profiles.count > 1, let p = profiles.firstIndex(where: { $0.id == id }) else { return }
            profiles.remove(at: p)
            recentlyClosed.removeAll(where: { $0.profileID == id })
            if selectedProfileID == id {
                selectedProfileID = profiles[min(p, profiles.count - 1)].id
                touchSelectedTab(at: date)
            }

        case .createWorkflow(let profileID, let name):
            guard let p = profiles.firstIndex(where: { $0.id == profileID }) else { return }
            let tab = BrowserTab(createdAt: date, lastAccessedAt: date)
            let workflow = Workflow(
                name: nonemptyName(name, fallback: "Nuevo workflow"),
                tabs: [tab],
                selectedTabID: tab.id
            )
            profiles[p].workflows.append(workflow)
            profiles[p].selectedWorkflowID = workflow.id
            selectedProfileID = profileID

        case .renameWorkflow(let id, let name):
            guard let (p, w) = workflowIndices(id), let name = trimmedNonempty(name) else { return }
            profiles[p].workflows[w].name = name

        case .archiveWorkflow(let id, let archived):
            guard let (p, w) = workflowIndices(id) else { return }
            if archived, !profiles[p].workflows[w].isArchived,
               !profiles[p].workflows.contains(where: { $0.id != id && !$0.isArchived }) {
                return
            }
            profiles[p].workflows[w].isArchived = archived

        case .deleteWorkflow(let id):
            guard let (p, w) = workflowIndices(id), profiles[p].workflows.count > 1 else { return }
            profiles[p].workflows.remove(at: w)
            if profiles[p].selectedWorkflowID == id {
                profiles[p].selectedWorkflowID = profiles[p].workflows.first(where: { !$0.isArchived })?.id
            }
            // The normalizer makes a surviving workflow visible if this was
            // the only unarchived one; deleting never leaves a hidden context.

        case .duplicateWorkflow(let id):
            guard let (p, w) = workflowIndices(id) else { return }
            let source = profiles[p].workflows[w]
            var idMapping: [UUID: UUID] = [:]
            let tabs = source.tabs.map { original -> BrowserTab in
                var copy = original
                copy.id = UUID()
                copy.createdAt = date
                copy.lastAccessedAt = date
                copy.isProtected = false
                copy.keepAlive = false
                idMapping[original.id] = copy.id
                return copy
            }
            let workflow = Workflow(
                name: source.name + " copia",
                tabs: tabs,
                selectedTabID: source.selectedTabID.flatMap { idMapping[$0] } ?? tabs.first?.id
            )
            profiles[p].workflows.insert(workflow, at: w + 1)
            profiles[p].selectedWorkflowID = workflow.id
            selectedProfileID = profiles[p].id

        case .createTab(let workflowID, let input):
            guard let (p, w) = workflowIndices(workflowID) else { return }
            let url = input.flatMap { URLPolicy.navigableURL(from: $0) }.flatMap { URLPolicy.persistentURL($0) }
            let title = url.flatMap { URL(string: $0)?.host } ?? "Nueva pestaña"
            let tab = BrowserTab(title: title, url: url, createdAt: date, lastAccessedAt: date)
            profiles[p].workflows[w].isArchived = false
            profiles[p].workflows[w].tabs.append(tab)
            profiles[p].workflows[w].selectedTabID = tab.id
            profiles[p].selectedWorkflowID = workflowID
            selectedProfileID = profiles[p].id

        case .closeTab(let id):
            guard let (p, w, t) = tabIndices(id) else { return }
            let tab = profiles[p].workflows[w].tabs.remove(at: t)
            let entry = ClosedTab(
                tab: tab,
                profileID: profiles[p].id,
                workflowID: profiles[p].workflows[w].id,
                closedAt: date,
                originalIndex: t
            )
            recentlyClosed.removeAll(where: { $0.tab.id == id })
            recentlyClosed.insert(entry, at: 0)
            if recentlyClosed.count > 50 { recentlyClosed.removeLast(recentlyClosed.count - 50) }
            repairTabSelection(profileIndex: p, workflowIndex: w, removedIndex: t, removedID: id)

        case .reopenLastClosedTab:
            while !recentlyClosed.isEmpty {
                let closed = recentlyClosed.removeFirst()
                guard location(of: closed.tab.id) == nil,
                      let p = profiles.firstIndex(where: { $0.id == closed.profileID }) else { continue }

                var w: Int
                if let original = profiles[p].workflows.firstIndex(where: { $0.id == closed.workflowID }) {
                    w = original
                } else if let fallbackID = profiles[p].selectedWorkflow?.id,
                          let fallback = profiles[p].workflows.firstIndex(where: { $0.id == fallbackID }) {
                    w = fallback
                } else if !profiles[p].workflows.isEmpty {
                    w = 0
                } else {
                    profiles[p].workflows.append(Workflow(name: "General"))
                    w = profiles[p].workflows.count - 1
                }
                var tab = closed.tab
                tab.lastAccessedAt = date
                let insertion = min(max(0, closed.originalIndex), profiles[p].workflows[w].tabs.count)
                profiles[p].workflows[w].tabs.insert(tab, at: insertion)
                profiles[p].workflows[w].isArchived = false
                profiles[p].workflows[w].selectedTabID = tab.id
                profiles[p].selectedWorkflowID = profiles[p].workflows[w].id
                selectedProfileID = profiles[p].id
                break
            }

        case .moveTab(let tabID, let destinationID):
            guard let (sourceP, sourceW, sourceT) = tabIndices(tabID),
                  let (targetP, targetW) = workflowIndices(destinationID),
                  profiles[sourceP].workflows[sourceW].id != destinationID else { return }
            var tab = profiles[sourceP].workflows[sourceW].tabs.remove(at: sourceT)
            repairTabSelection(
                profileIndex: sourceP, workflowIndex: sourceW,
                removedIndex: sourceT, removedID: tabID
            )
            tab.lastAccessedAt = date
            profiles[targetP].workflows[targetW].tabs.append(tab)
            profiles[targetP].workflows[targetW].selectedTabID = tab.id
            profiles[targetP].workflows[targetW].isArchived = false
            profiles[targetP].selectedWorkflowID = destinationID
            selectedProfileID = profiles[targetP].id

        case .updateTabMetadata(let id, let title, let address):
            guard let (p, w, t) = tabIndices(id) else { return }
            if let title = title.flatMap({ trimmedNonempty($0) }) {
                profiles[p].workflows[w].tabs[t].title = title
            }
            if let address, let url = URL(string: address), let safeURL = URLPolicy.persistentURL(url) {
                profiles[p].workflows[w].tabs[t].url = safeURL
            }
            // nil and transient URLs leave the last restorable address intact.
            // The runtime still navigates the original in-memory request.

        case .setTabPinned(let id, let value):
            guard let (p, w, t) = tabIndices(id) else { return }
            profiles[p].workflows[w].tabs[t].isPinned = value

        case .setTabProtected(let id, let value):
            guard let (p, w, t) = tabIndices(id) else { return }
            profiles[p].workflows[w].tabs[t].isProtected = value

        case .setTabKeepAlive(let id, let value):
            guard let (p, w, t) = tabIndices(id) else { return }
            profiles[p].workflows[w].tabs[t].keepAlive = value

        case .setSettings(var settings):
            settings.retainedTabCount = max(0, settings.retainedTabCount)
            settings.allowedHosts = Array(Set(settings.allowedHosts.compactMap { value -> String? in
                let value = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !value.isEmpty else { return nil }
                let address = value.contains("://") ? value : "https://" + value
                guard let host = URLComponents(string: address)?.host, !host.isEmpty else { return nil }
                return host.lowercased()
            })).sorted()
            self.settings = settings
        }
    }

    private func workflowIndices(_ workflowID: UUID) -> (Int, Int)? {
        for p in profiles.indices {
            if let w = profiles[p].workflows.firstIndex(where: { $0.id == workflowID }) { return (p, w) }
        }
        return nil
    }

    private func tabIndices(_ tabID: UUID) -> (Int, Int, Int)? {
        for p in profiles.indices {
            for w in profiles[p].workflows.indices {
                if let t = profiles[p].workflows[w].tabs.firstIndex(where: { $0.id == tabID }) {
                    return (p, w, t)
                }
            }
        }
        return nil
    }

    private mutating func repairTabSelection(
        profileIndex p: Int, workflowIndex w: Int, removedIndex: Int, removedID: UUID
    ) {
        guard profiles[p].workflows[w].selectedTabID == removedID else { return }
        let tabs = profiles[p].workflows[w].tabs
        profiles[p].workflows[w].selectedTabID = tabs.isEmpty
            ? nil : tabs[min(removedIndex, tabs.count - 1)].id
    }

    private mutating func touchSelectedTab(at date: Date) {
        guard let tabID = selectedTab?.id, let (p, w, t) = tabIndices(tabID) else { return }
        profiles[p].workflows[w].tabs[t].lastAccessedAt = date
    }

    private mutating func normalizeSelections() {
        if !profiles.contains(where: { $0.id == selectedProfileID }) {
            selectedProfileID = profiles.first?.id
        }
        for p in profiles.indices {
            if !profiles[p].workflows.isEmpty,
               profiles[p].workflows.allSatisfy(\.isArchived) {
                profiles[p].workflows[0].isArchived = false
            }
            if !profiles[p].workflows.contains(where: { $0.id == profiles[p].selectedWorkflowID && !$0.isArchived }) {
                profiles[p].selectedWorkflowID = profiles[p].workflows.first(where: { !$0.isArchived })?.id
            }
            for w in profiles[p].workflows.indices {
                if !profiles[p].workflows[w].tabs.contains(where: { $0.id == profiles[p].workflows[w].selectedTabID }) {
                    profiles[p].workflows[w].selectedTabID = profiles[p].workflows[w].tabs.first?.id
                }
            }
        }
    }

    private func trimmedNonempty(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func nonemptyName(_ name: String, fallback: String) -> String {
        trimmedNonempty(name) ?? fallback
    }
}
