//
//  AppDelegate.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by nakamuxu on 2004-12-13.
//
//  ---------------------------------------------------------------------------
//
//  © 2004-2007 nakamuxu
//  © 2013-2026 1024jp
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//  https://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//

import AppKit
import SwiftUI
import OSLog
import ControlUI
import Defaults
import FileEncoding
import LineEnding
import StringUtils

extension Logger {
    
    static let app = Logger(subsystem: "com.ryanromanov.Graupel", category: "application")
}


@MainActor @objc protocol EncodingChanging: AnyObject {
    
    func changeEncoding(_ sender: NSMenuItem)
}


@MainActor @objc protocol SyntaxChanging: AnyObject {
    
    func changeSyntax(_ sender: NSMenuItem)
    func recolorAll(_ sender: Any?)
}


@MainActor @objc protocol TextSizeChanging: AnyObject {
    
    func biggerFont(_ sender: Any?)
    func smallerFont(_ sender: Any?)
    func resetFont(_ sender: Any?)
}


@main
@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    
    // MARK: Enums
    
    private enum AppWebURL: String {
        
        case website = "https://github.com/ryanromanov/graupel"
        case issueTracker = "https://github.com/ryanromanov/graupel/issues"
        
        var url: URL  { URL(string: self.rawValue)! }
    }
    
    
    private enum BundleIdentifier {
        
        static let scriptEditor = "com.apple.ScriptEditor2"
    }
    
    
    // MARK: Public Properties
    
    var needsRelaunch = false
    
    
    // MARK: Private Properties
    
    private var menuUpdateObservers: [Task<Void, Never>] = []
    
    private lazy var settingsWindowController = SettingsWindowController()
    private weak var aboutPanel: NSPanel?
    
    @IBOutlet private weak var encodingsMenu: NSMenu?
    @IBOutlet private weak var syntaxesMenu: NSMenu?
    @IBOutlet private weak var lineEndingsMenu: NSMenu?
    @IBOutlet private weak var normalizationMenu: NSMenu?
    @IBOutlet private weak var snippetMenu: NSMenu?
    @IBOutlet private weak var multipleReplaceMenu: NSMenu?
    @IBOutlet private weak var scriptMenu: NSMenu?
    
    
    // MARK: Lifecycle
    
    override init() {
        
        // register default setting values
        let defaults = DefaultSettings.defaults
            .compactMapValues(\.self)
            .mapKeys(\.rawValue)
        UserDefaults.standard.register(defaults: defaults)
    }
    
    
    // MARK: Application Delegate
    
    func applicationWillFinishLaunching(_ notification: Notification) {
        
        NSMenu.hideDuplicateCheckmarksInSwiftUIMenus()
        HelpRouting.install()  // Graupel: show Help in Graupel's own window
        
        if TextDocument.autosavesInPlace {
            ProcessInfo.processInfo.enableSuddenTermination()
        }
        
        if let lastVersion = UserDefaults.standard[.lastVersion].flatMap(Int.init) {
            // migrate syntax definitions to the format in CotEditor 7.0.0 (2026-04)
            if lastVersion < 809 {
                do {
                    try SyntaxManager.shared.migrateUserSettings()
                } catch {
                    Logger.app.error("Failed syntax definition migration: \(error)")
                }
            }
            
            // reset toolbar customization in CotEditor 7.1.0 (2026-08)
            if lastVersion < 844 {
                for identifier in ["Document", "DirectoryDocument"] {
                    let key = "NSToolbar Configuration " + identifier
                    guard
                        var dictionary = UserDefaults.standard.dictionary(forKey: key),
                        dictionary.removeValue(forKey: "TB Item Identifiers") != nil
                    else { continue }
                    
                    UserDefaults.standard.set(dictionary, forKey: key)
                }
            }
        }
        
        _ = DocumentController.shared
        
        // the app has its own tabs
        NSWindow.allowsAutomaticWindowTabbing = false
        
        // keep opening windows for those who turned the macOS tabs off
        // -> Look only at what the user saved, since the new setting has a registered default.
        let savedSettings = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier!) ?? [:]
        if savedSettings[DefaultKeys.opensFilesInNewWindows.rawValue] == nil,
           savedSettings["windowTabbing"] as? Int == NSWindow.UserTabbingPreference.manual.rawValue
        {
            UserDefaults.standard[.opensFilesInNewWindows] = true
        }
        
        // the Outline left the inspector, which moved the Warnings pane up
        if savedSettings[DefaultKeys.selectedInspectorPane.rawValue] == nil,
           savedSettings["selectedInspectorPaneIndex"] as? Int == 2
        {
            UserDefaults.standard[.selectedInspectorPane] = InspectorPane.warnings.rawValue
        }
        
        self.prepareMainMenu()
        
        _ = SoftwareUpdater.shared
    }
    
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        
        KeyBindingManager.shared.applyShortcutsToMainMenu()
        
        (DocumentController.shared as? DocumentController)?.didFinishLaunching()
        
        NSApp.servicesProvider = ServicesProvider()
        NSApp.registerServicesMenuSendTypes([.fileURL], returnTypes: [])
        NSTouchBar.isAutomaticCustomizeTouchBarMenuItemEnabled = true
        
        let lastVersion = UserDefaults.standard[.lastVersion].flatMap(Int.init)
        
        // store the latest version
        // -> Migration processes should be completed up to this point.
        let thisVersion = Bundle.main.bundleVersion!
        if lastVersion == nil || Int(thisVersion)! > lastVersion! {
            UserDefaults.standard[.lastVersion] = thisVersion
        }
    }
    
    
    func applicationWillTerminate(_ notification: Notification) {
        
        if self.needsRelaunch {
            NSApp.relaunch()
        }
    }
    
    
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        
        // be called on the open event when iCloud Drive is disabled (2024-05, macOS 14).
        // -> Otherwise, NSDocumentController.openDocument(_:) is directly called on launch.
        
        (DocumentController.shared as? DocumentController)?.performOnLaunchAction()
        
        return false
    }
    
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        
        // only on the *re*-open event (not called on the app launch)
        
        // Because the default reopen behavior varies depending on various conditions,
        // such as NSQuitAlwaysKeepsWindows, the iCloud Drive availability, etc,
        // execute the action directly by self (2024-05, macOS 14).
        if !flag {
            (DocumentController.shared as? DocumentController)?.performOnLaunchAction()
            return false
        } else {
            // -> bring a document in the Dock to the front if any exists.
            return true
        }
    }
    
    
    func application(_ sender: NSApplication, delegateHandlesKey key: String) -> Bool {
        
        // answer scripts that ask for the documents
        key == "orderedDocuments"
    }
    
    
    /// The documents scripts see: the files and folders, without the windows that only hold tabs.
    @objc var orderedDocuments: [NSDocument] {
        
        NSApp.orderedDocuments.flatMap { document -> [NSDocument] in
            guard let tabGroup = document as? TabGroupDocument else { return [document] }
            
            // the selected tab comes first
            let selected = tabGroup.currentDocument.map { [$0] } ?? []
            
            return selected + tabGroup.tabs.items.filter { $0 != tabGroup.currentDocument }
        }
        // -> AppKit also lists the documents of the tabs by themselves.
        .reduce(into: []) { documents, document in
            if !documents.contains(document) {
                documents.append(document)
            }
        }
    }
    
    
    /// Adds a document that a script made (`make new document`).
    ///
    /// - Note: Since the delegate handles `orderedDocuments`, AppKit sends the insertion here instead of adding the document itself.
    ///
    /// - Parameter document: The document the script made.
    @objc(insertInOrderedDocuments:) func insertInOrderedDocuments(_ document: NSDocument) {
    
        NSDocumentController.shared.addDocument(document)
        document.makeWindowControllers()
        document.showWindows()
    }
    
    
    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        
        assert(Thread.isMainThread)
        
        let urls = filenames.map { URL(filePath: $0) }
        
        Task {
            var reply: NSApplication.DelegateReply = .failure
            
            @MainActor func handleOpeningError(_ error: any Error) {
                
                if (error as? CocoaError)?.code == .userCancelled {
                    reply = (reply == .failure) ? .cancel : reply
                } else {
                    // ask user for opening file
                    NSApp.presentError(error)
                }
            }
            
            await withThrowingTaskGroup { group in
                for url in urls {
                    group.addTask { try await NSDocumentController.shared.openDocument(withContentsOf: url, display: true) }
                }
                
                while let result = await group.nextResult() {
                    switch result {
                        case .success:
                            reply = .success
                        case .failure(let error):
                            handleOpeningError(error)
                    }
                }
            }
            
            NSApp.reply(toOpenOrPrint: reply)
        }
    }
    
    
    // MARK: Action Messages
    
    /// Changes how folder windows lay out their tabs; the tag of the menu item is the value.
    @IBAction func changeTabRows(_ sender: NSMenuItem) {
        
        guard let rows = TabRows(rawValue: sender.tag) else { return assertionFailure() }
        
        UserDefaults.standard[.tabRows] = rows
    }
    
    
    /// Activates self and perform New menu action (from Dock menu).
    @IBAction func newDocumentActivatingApplication(_ sender: Any?) {
        
        NSApp.activate()
        NSDocumentController.shared.newDocument(sender)
    }
    
    
    /// Shows the about panel.
    @IBAction func showAboutPanel(_ sender: Any?) {
        
        let panel = self.aboutPanel ?? NSPanel(view: AboutView().themeTinted(), title: String(localized: "About \(Bundle.main.bundleName)", table: "About", comment: "window title; %@ is app name"))
        self.aboutPanel = panel
        
        panel.makeKeyAndOrderFront(sender)
    }
    
    
    /// Shows the Settings window.
    @IBAction func showSettingsWindow(_ sender: Any?) {
        
        self.settingsWindowController.showWindow(sender)
    }
    
    
    /// Shows the Quick Action command bar.
    @IBAction func showQuickActions(_ sender: Any?) {
        
        if CommandBarWindowController.shared.window?.isVisible == true {
            CommandBarWindowController.shared.close()
        } else {
            CommandBarWindowController.shared.showWindow(sender)
        }
    }
    
    
    /// Shows Snippet pane in the Settings window.
    @IBAction func showSnippetEditor(_ sender: Any?) {
        
        self.settingsWindowController.openPane(.snippets)
    }
    
    
    /// Shows the Language Servers pane in the Settings window.
    @IBAction func showLanguageServerSettings(_ sender: Any?) {
        
        // Graupel: language servers
        self.settingsWindowController.openPane(.languageServers)
    }
    
    
    /// Shows the Encoding List to customize encodings list.
    @IBAction func showEncodingsListEditor(_ sender: Any?) {
        
        self.settingsWindowController.openPane(.format)
        FormatSettingsView.Presentation.shared.requestEncodingList()
    }
    
    
    /// Shows the Color panel with the color code control.
    @IBAction func editColorCode(_ sender: Any?) {
        
        ColorCodePanelController.shared.showWindow()
    }
    
    
    /// Shows console panel.
    @IBAction func showConsolePanel(_ sender: Any?) {
        
        ConsolePanelController.shared.showWindow(sender)
    }
    
    
    /// Opens OSA script dictionary in Script Editor.
    @IBAction func openAppleScriptDictionary(_ sender: Any?) {
        
        guard let scriptEditorURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: BundleIdentifier.scriptEditor) else { return }
        
        let appURL = Bundle.main.bundleURL
        let configuration = NSWorkspace.OpenConfiguration()
        
        NSWorkspace.shared.open([appURL], withApplicationAt: scriptEditorURL, configuration: configuration)
    }
    
    
    /// Opens the Help window at its start page, or at the page it shows.
    @IBAction func showHelpWindow(_ sender: Any?) {
        
        HelpWindowController.shared.show()
    }
    
    
    /// Opens a specific page in the Help window.
    @IBAction func openHelpAnchor(_ sender: any NSUserInterfaceItemIdentification) {
        
        guard let identifier = sender.identifier else { return assertionFailure() }
        
        HelpWindowController.shared.show(anchor: identifier.rawValue)
    }
    
    
    /// Opens the application web site in the default web browser.
    @IBAction func openWebSite(_ sender: Any?) {
        
        NSWorkspace.shared.open(AppWebURL.website.url)
    }
    
    
    /// Opens the bug report page in the default web browser.
    @IBAction func reportBug(_ sender: Any?) {
        
        NSWorkspace.shared.open(AppWebURL.issueTracker.url)
    }
    
    
    /// Opens a new bug report window.
    @IBAction func createBugReport(_ sender: Any?) {
        
        let report = IssueReport()
        
        // open as document
        do {
            let document = try (NSDocumentController.shared as! DocumentController).openUntitledDocument(content: report.template, title: report.title, display: true)
            document.setSyntax(name: SyntaxName.markdown)
        } catch {
            NSApp.presentError(error)
        }
    }
    
    
    // MARK: Private Methods
    
    /// Prepares the main menu.
    private func prepareMainMenu() {
        
        assert(NSApp.mainMenu != nil)
        assert(self.menuUpdateObservers.isEmpty)
        
        self.syntaxesMenu?.delegate = self
        
        self.updateEncodingMenu(self.encodingsMenu!)
        
        self.lineEndingsMenu?.items = LineEnding.allCases.map { lineEnding in
            let item = NSMenuItem()
            item.title = "\(lineEnding.description) (\(lineEnding.label))"
            item.tag = lineEnding.index
            item.action = #selector(TextDocument.changeLineEnding(_:))
            item.isHidden = !lineEnding.isBasic
            item.keyEquivalentModifierMask = lineEnding.isBasic ? [] : [.option]
            
            return item
        }
        
        self.menuUpdateObservers = [
            Task(priority: .medium) { [menu = self.syntaxesMenu!] in
                for await names in Observations({ SyntaxManager.shared.settingNames }) {
                    let action = #selector((any SyntaxChanging).changeSyntax)
                    let noneItem = NSMenuItem(title: String(localized: "SyntaxName.none", defaultValue: "None"), action: action, keyEquivalent: "")
                    noneItem.representedObject = SyntaxName.none
                    let items = names.map { name in
                        let item = NSMenuItem(title: name, action: action, keyEquivalent: "")
                        item.representedObject = name
                        return item
                    }
                    
                    menu.items = [
                        noneItem,
                        .separator()
                    ] + items
                }
            },
            
            Task(priority: .medium) { [menu = self.multipleReplaceMenu!] in
                for await names in Observations({ ReplacementManager.shared.settingNames }) {
                    menu.items = names.map { name in
                        let item = NSMenuItem()
                        item.title = name
                        item.action = #selector(NSTextView.performTextFinderAction)
                        item.tag = TextFinder.Action.multipleReplace.rawValue
                        item.representedObject = name
                        return item
                    } + [
                        .separator(),
                        menu.items.last!,
                    ]
                }
            },
        ]
        
        SnippetManager.shared.menu = self.snippetMenu!
        ScriptManager.shared.menu = self.scriptMenu!
        // The Script menu's icon is Graupel's own symbol. The menu bar shows a custom symbol as a blank space, whether it
        // comes from the storyboard or is set as is, so it gets a plain template image that draws the symbol.
        let scroll = NSImage(resource: .scrollScript)
        let scriptIcon = NSImage(size: scroll.size, flipped: false) { rect in
            scroll.draw(in: rect)
            return true
        }
        scriptIcon.isTemplate = true
        scriptIcon.accessibilityDescription = scroll.accessibilityDescription
        NSApp.mainMenu?.items.first { $0.submenu === self.scriptMenu }?.image = scriptIcon
        
        // build Unicode normalization menu items
        self.normalizationMenu?.items = (UnicodeNormalizationForm.standardForms + [nil] +
                                         UnicodeNormalizationForm.modifiedForms)
        .map { form in
            guard let form else { return .separator() }
            
            let item = NSMenuItem()
            item.title = form.localizedName
            item.action = #selector(EditorTextView.normalizeUnicode(_:))
            item.representedObject = form
            item.tag = form.tag  // for the shortcut customization
            item.toolTip = form.localizedDescription
            return item
        }
    }
}


extension AppDelegate: NSMenuDelegate {
    
    func menuNeedsUpdate(_ menu: NSMenu) {
        
        switch menu {
            case self.encodingsMenu:
                self.updateEncodingMenu(menu, checksDocument: true)
            case self.syntaxesMenu:
                menu.items.forEach { $0.isHidden = false }
                if NSApp.target(forAction: #selector((any SyntaxChanging).changeSyntax)) == nil {
                    let hiddenSyntaxes = Set(UserDefaults.standard[.hiddenSyntaxes])
                    for item in menu.items {
                        if let name = item.representedObject as? String {
                            item.isHidden = hiddenSyntaxes.contains(name)
                        }
                    }
                }
            default:
                break
        }
    }
    
    
    /// Updates the Text Encoding menu.
    ///
    /// By considering the document, if the document's file encoding isn't already in the list, it is inserted at the top of the list.
    ///
    /// - Parameters:
    ///   - menu: The menu to update.
    ///   - checksDocument: `true` to consider the currently targeted document.
    private func updateEncodingMenu(_ menu: NSMenu, checksDocument: Bool = false) {
        
        let action = #selector((any EncodingChanging).changeEncoding)
        var fileEncodings = EncodingManager.shared.fileEncodings
        
        if checksDocument,
           let document = NSApp.target(forAction: action) as? TextDocument,
           !fileEncodings.contains(document.fileEncoding)
        {
            fileEncodings.insert(contentsOf: [document.fileEncoding, nil], at: 0)
        }
        
        menu.items = fileEncodings.map { fileEncoding in
            switch fileEncoding {
                case .some(let fileEncoding):
                    let item = NSMenuItem()
                    item.title = fileEncoding.localizedName
                    item.action = action
                    item.representedObject = fileEncoding
                    return item
                case .none:
                    return .separator()
            }
        } + [
            .separator(),
            NSMenuItem(title: String(localized: "Customize Encodings List…", table: "MainMenu", comment: "verb; menu item"),
                       systemImage: "square.and.pencil",
                       action: #selector(showEncodingsListEditor), keyEquivalent: ""),
        ]
    }
}


// MARK: - Private Extensions

private extension NSPanel {
    
    /// Instantiates a panel with a SwiftUI view.
    ///
    /// - Parameters:
    ///   - view: The SwiftUI view.
    ///   - hidesTitleButtons: If `true`, the close/miniaturize/zoom buttons are hidden.
    ///   - title: The window title mainly for the accessibility.
    convenience init(view: some View, hidesTitleButtons: Bool = false, title: String? = nil) {
        
        let viewController = NSHostingController(rootView: view)
        viewController.safeAreaRegions = []
        
        self.init(contentViewController: viewController)
        
        self.styleMask = [.closable, .titled, .fullSizeContentView]
        self.titleVisibility = .hidden
        self.titlebarAppearsTransparent = true
        self.hidesOnDeactivate = false
        self.setContentSize(viewController.view.intrinsicContentSize)
        if title == nil {
            self.toolbar = NSToolbar()
        }
        
        if hidesTitleButtons {
            self.standardWindowButton(.closeButton)?.isHidden = true
            self.standardWindowButton(.miniaturizeButton)?.isHidden = true
            self.standardWindowButton(.zoomButton)?.isHidden = true
        }
        
        if let title {
            self.title = title
        }
        
        self.center()
    }
}


private extension UnicodeNormalizationForm {
    
    /// Unique identifier for menu item.
    var tag: Int {
        
        Self.allCases.firstIndex(of: self)!
    }
}
