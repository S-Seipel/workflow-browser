import Foundation
import XCTest
@testable import WorkflowsCore

final class BrowserStateTests: XCTestCase {
    private let date = Date(timeIntervalSince1970: 1_700_000_000)

    func testStarterHasIndependentDataStoresAndValidSelections() throws {
        let state = BrowserState.starter(at: date)
        try state.validate()
        XCTAssertEqual(state.profiles.map(\.name), ["Personal", "Profesional"])
        XCTAssertEqual(Set(state.profiles.map(\.dataStoreID)).count, 2)
        XCTAssertEqual(state.selectedWorkflow?.name, "Búsquedas de trabajo")
        XCTAssertEqual(state.allTabs.count, 6)
        XCTAssertEqual(state.allTabs.first?.tab.createdAt, date)
    }

    func testSwitchingProfilesPreservesEachSelectedWorkflowAndTab() throws {
        var state = BrowserState.starter(at: date)
        let personal = state.profiles[0]
        let professional = state.profiles[1]
        let relax = personal.workflows[0]
        let outreach = professional.workflows[1]
        let later = date.addingTimeInterval(30)

        state.apply(.selectWorkflow(profileID: personal.id, workflowID: relax.id), at: date)
        state.apply(.selectWorkflow(profileID: professional.id, workflowID: outreach.id), at: date)
        state.apply(.selectProfile(personal.id), at: later)
        XCTAssertEqual(state.selectedWorkflow?.id, relax.id)
        XCTAssertEqual(state.selectedTab?.id, relax.tabs[0].id)
        XCTAssertEqual(state.selectedTab?.lastAccessedAt, later)
        state.apply(.selectProfile(professional.id), at: later)
        XCTAssertEqual(state.selectedWorkflow?.id, outreach.id)
        XCTAssertEqual(state.profiles.map(\.dataStoreID), [personal.dataStoreID, professional.dataStoreID])
        try state.validate()
    }

    func testCreatingContextSelectsItAndCreatesAnIndependentStore() throws {
        var state = BrowserState.starter(at: date)
        let existingStores = Set(state.profiles.map(\.dataStoreID))
        state.apply(.createProfile(name: "  Pruebas  "), at: date)
        let created = try XCTUnwrap(state.selectedProfile)
        XCTAssertEqual(created.name, "Pruebas")
        XCTAssertFalse(existingStores.contains(created.dataStoreID))
        XCTAssertNotNil(state.selectedTab)
        state.apply(.createWorkflow(profileID: created.id, name: "Investigación"), at: date)
        XCTAssertEqual(state.selectedWorkflow?.name, "Investigación")
        state.apply(.createTab(workflowID: try XCTUnwrap(state.selectedWorkflow?.id), url: "localhost:3000"), at: date)
        XCTAssertEqual(state.selectedTab?.url, "http://localhost:3000")
        try state.validate()
    }

    func testLastProfileWorkflowAndVisibleWorkflowAreRetained() throws {
        var state = BrowserState()
        state.apply(.createProfile(name: "Único"), at: date)
        let profile = try XCTUnwrap(state.selectedProfile)
        let workflow = try XCTUnwrap(state.selectedWorkflow)
        state.apply(.deleteProfile(profile.id), at: date)
        state.apply(.deleteWorkflow(workflow.id), at: date)
        state.apply(.archiveWorkflow(workflow.id, true), at: date)
        XCTAssertEqual(state.profiles.count, 1)
        XCTAssertEqual(state.selectedProfile?.workflows.count, 1)
        XCTAssertEqual(state.selectedWorkflow?.isArchived, false)
        try state.validate()
    }

    func testDeletingOnlyVisibleWorkflowUnarchivesSurvivingContext() throws {
        var state = BrowserState.starter(at: date)
        let personal = state.profiles[0]
        let hiddenID = personal.workflows[0].id
        let visibleID = personal.workflows[1].id
        state.apply(.archiveWorkflow(hiddenID, true), at: date)
        state.apply(.deleteWorkflow(visibleID), at: date)
        XCTAssertEqual(state.selectedWorkflow?.id, hiddenID)
        XCTAssertEqual(state.selectedWorkflow?.isArchived, false)
        try state.validate()
    }

    func testClosingLastTabLeavesEmptyWorkflowAndReopenRestoresIdentity() throws {
        var state = BrowserState.starter(at: date)
        let relax = state.profiles[0].workflows[0]
        let tab = relax.tabs[0]
        state.apply(.selectTab(workflowID: relax.id, tabID: tab.id), at: date)
        state.apply(.closeTab(tab.id), at: date)
        XCTAssertEqual(state.selectedWorkflow?.tabs, [])
        XCTAssertNil(state.selectedWorkflow?.selectedTabID)
        XCTAssertNil(state.selectedTab)
        XCTAssertEqual(state.recentlyClosed.first?.tab.id, tab.id)

        let later = date.addingTimeInterval(20)
        state.apply(.reopenLastClosedTab, at: later)
        XCTAssertEqual(state.selectedTab?.id, tab.id)
        XCTAssertEqual(state.selectedTab?.lastAccessedAt, later)
        XCTAssertTrue(state.recentlyClosed.isEmpty)
        try state.validate()
    }

    func testReopenAfterDeletingWorkflowStaysInOriginalProfile() throws {
        var state = BrowserState.starter(at: date)
        let personal = state.profiles[0]
        let professional = state.profiles[1]
        let original = personal.workflows[0]
        let tabID = original.tabs[0].id
        state.apply(.closeTab(tabID), at: date)
        state.apply(.deleteWorkflow(original.id), at: date)
        state.apply(.selectProfile(professional.id), at: date)
        state.apply(.reopenLastClosedTab, at: date)
        XCTAssertEqual(state.location(of: tabID)?.profileID, personal.id)
        XCTAssertEqual(state.location(of: tabID)?.workflowID, personal.workflows[1].id)
        XCTAssertEqual(state.selectedProfile?.id, personal.id)
        try state.validate()
    }

    func testDeletingProfileRemovesItsClosedTabHistory() throws {
        var state = BrowserState.starter(at: date)
        let personal = state.profiles[0]
        state.apply(.closeTab(personal.workflows[0].tabs[0].id), at: date)
        state.apply(.deleteProfile(personal.id), at: date)
        XCTAssertTrue(state.recentlyClosed.isEmpty)
        state.apply(.reopenLastClosedTab, at: date)
        XCTAssertEqual(state.profiles.count, 1)
        try state.validate()
    }

    func testMoveAcrossProfilesChangesOwnershipWithoutChangingStores() throws {
        var state = BrowserState.starter(at: date)
        let stores = state.profiles.map(\.dataStoreID)
        let tabID = state.profiles[0].workflows[0].tabs[0].id
        let destination = state.profiles[1].workflows[0]
        state.apply(.moveTab(tabID: tabID, toWorkflowID: destination.id), at: date)
        XCTAssertEqual(state.location(of: tabID)?.profileID, state.profiles[1].id)
        XCTAssertEqual(state.location(of: tabID)?.workflowID, destination.id)
        XCTAssertEqual(state.selectedTab?.id, tabID)
        XCTAssertEqual(state.profiles.map(\.dataStoreID), stores)
        XCTAssertEqual(state.allTabs.filter { $0.tab.id == tabID }.count, 1)
        XCTAssertTrue(state.recentlyClosed.isEmpty)
        try state.validate()
    }

    func testDuplicatedWorkflowHasFreshIdentitiesAndNoLiveWorkFlags() throws {
        var state = BrowserState.starter(at: date)
        let original = state.profiles[0].workflows[1]
        let firstID = original.tabs[0].id
        state.apply(.setTabPinned(firstID, true), at: date)
        state.apply(.setTabProtected(firstID, true), at: date)
        state.apply(.setTabKeepAlive(firstID, true), at: date)
        state.apply(.duplicateWorkflow(original.id), at: date)
        let copy = try XCTUnwrap(state.selectedWorkflow)
        XCTAssertNotEqual(copy.id, original.id)
        XCTAssertTrue(Set(copy.tabs.map(\.id)).isDisjoint(with: Set(original.tabs.map(\.id))))
        XCTAssertEqual(copy.tabs.map(\.url), original.tabs.map(\.url))
        XCTAssertTrue(copy.tabs[0].isPinned)
        XCTAssertFalse(copy.tabs[0].isProtected)
        XCTAssertFalse(copy.tabs[0].keepAlive)
        state.apply(.renameWorkflow(copy.id, "Copia modificada"), at: date)
        XCTAssertEqual(state.profiles[0].workflows.first { $0.id == original.id }?.name, original.name)
        try state.validate()
    }

    func testTransientNavigationDoesNotReplaceRestorableAddress() throws {
        var state = BrowserState.starter(at: date)
        let tab = try XCTUnwrap(state.selectedTab)
        state.apply(.updateTabMetadata(tabID: tab.id, title: "Accediendo", url: "https://example.test/callback?code=SECRET&state=NONCE"), at: date)
        XCTAssertEqual(state.selectedTab?.url, tab.url)
        XCTAssertEqual(state.selectedTab?.title, "Accediendo")
        state.apply(.updateTabMetadata(tabID: tab.id, title: nil, url: "https://example.test/search?q=swift&page=2"), at: date)
        XCTAssertEqual(state.selectedTab?.url, "https://example.test/search?q=swift&page=2")
        try state.validate()
    }

    func testSettingsNormalizeHostsAndRejectNegativeRetention() {
        var state = BrowserState.starter(at: date)
        state.apply(.setSettings(BrowserSettings(retainedTabCount: -3, allowedHosts: [" EXAMPLE.COM ", "https://example.com/path", "", "https://localhost:3000"])), at: date)
        XCTAssertEqual(state.settings.retainedTabCount, 0)
        XCTAssertEqual(state.settings.allowedHosts, ["example.com", "localhost"])
    }

    func testValidationRejectsDuplicateIdentifiersAndSharedOrZeroDataStores() {
        var state = BrowserState.starter(at: date)
        let firstTab = state.profiles[0].workflows[0].tabs[0]
        state.profiles[1].workflows[0].tabs.append(firstTab)
        XCTAssertThrowsError(try state.validate()) { error in
            XCTAssertEqual(error as? BrowserStateValidationError, .duplicateIdentifier(firstTab.id))
        }
        state = BrowserState.starter(at: date)
        state.profiles[1].dataStoreID = state.profiles[0].dataStoreID
        XCTAssertThrowsError(try state.validate()) { error in
            XCTAssertEqual(error as? BrowserStateValidationError, .duplicateDataStoreIdentifier(state.profiles[0].dataStoreID))
        }
        state.profiles[1].dataStoreID = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
        XCTAssertThrowsError(try state.validate()) { error in
            XCTAssertEqual(error as? BrowserStateValidationError, .invalidDataStoreIdentifier)
        }
    }

    func testValidationRejectsForeignSelectionsAndUnsafeImportedURLs() {
        var state = BrowserState.starter(at: date)
        state.profiles[0].selectedWorkflowID = state.profiles[1].workflows[0].id
        XCTAssertThrowsError(try state.validate()) { error in
            XCTAssertEqual(error as? BrowserStateValidationError, .invalidSelection)
        }
        state = BrowserState.starter(at: date)
        let tabID = state.profiles[0].workflows[0].tabs[0].id
        state.profiles[0].workflows[0].tabs[0].url = "https://example.test/?access_token=secret"
        XCTAssertThrowsError(try state.validate()) { error in
            XCTAssertEqual(error as? BrowserStateValidationError, .unsafePersistentURL(tabID: tabID))
        }
    }
}
