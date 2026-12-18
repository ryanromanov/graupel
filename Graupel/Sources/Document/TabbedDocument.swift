//
//  TabbedDocument.swift
//
//  Graupel
//  https://github.com/ryanromanov/graupel
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      https://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//

import AppKit
import OSLog
import URLUtils

/// A document that owns a window and shows other documents in its tabs.
///
/// The documents in the tabs have no windows of their own. A subclass decides how files are opened.
class TabbedDocument: NSDocument {
    
    private enum SerializationKey {
        
        static let currentDocument = "currentDocument"
        static let tabs = "tabs"
        static let tabsAsPlainText = "tabsAsPlainText"
        static let previewTab = "previewTab"
        /// The settings of each document in `tabs`.
        static let tabStates = "tabStates"
        static let untitledTabs = "untitledTabs"
        static let untitledTabPositions = "untitledTabPositions"
        static let untitledTabStates = "untitledTabStates"
        static let currentUntitledTab = "currentUntitledTab"
    }
    
    
    /// A tab to bring back.
    private struct RestorableTab {
        
        enum Source {
            
            case file(URL, asPlainText: Bool, isPreview: Bool)
            case untitled(URL)
        }
        
        var source: Source
        var state: Data?
    }
    
    
    // MARK: Public Properties
    
    /// The documents open in the window, each in a tab.
    private(set) var tabs = DocumentTabs<DataDocument>()  { didSet { self.invalidateTabs() } }
    /// Called when the tabs or what they show change, to update the window.
    var tabsDidChange: (() -> Void)?
    /// The document of the selected tab.
    var currentDocument: DataDocument?  { self.tabs.selection }
    
    /// The window that shows the tabs.
    private(set) weak var windowController: DocumentWindowController?
    
    
    // MARK: Private Properties
    
    private var documentObservers: [NotificationCenter.ObservationToken] = []
    
    
    // MARK: Document Methods
    
    override func encodeRestorableState(with coder: NSCoder, backgroundQueue queue: OperationQueue) {
        
        var bookmarks: [NSData] = []
        var asPlainText: [NSNumber] = []
        var states: [NSData] = []
        var untitledPaths: [NSString] = []
        var untitledPositions: [NSNumber] = []
        var untitledStates: [NSData] = []
        for (position, document) in self.tabs.items.enumerated() {
            let state = ((document as? TextDocument)?.tabState() ?? Data()) as NSData
            
            if let fileURL = document.fileURL {
                guard let bookmarkData = try? fileURL.bookmarkData(options: .withSecurityScope) else { continue }
                
                if document == self.tabs.selection {
                    coder.encode(bookmarkData, forKey: SerializationKey.currentDocument)
                }
                if document == self.tabs.preview {
                    coder.encode(bookmarks.count, forKey: SerializationKey.previewTab)
                }
                bookmarks.append(bookmarkData as NSData)
                asPlainText.append(NSNumber(value: self.opensAsPlainText(document)))
                states.append(state)
                
            } else if let contentsURL = document.autosavedContentsFileURL {
                let path = contentsURL.path(percentEncoded: false) as NSString
                if document == self.tabs.selection {
                    coder.encode(path, forKey: SerializationKey.currentUntitledTab)
                }
                untitledPaths.append(path)
                untitledPositions.append(NSNumber(value: position))
                untitledStates.append(state)
            }
        }
        coder.encode(bookmarks as NSArray, forKey: SerializationKey.tabs)
        coder.encode(asPlainText as NSArray, forKey: SerializationKey.tabsAsPlainText)
        coder.encode(states as NSArray, forKey: SerializationKey.tabStates)
        coder.encode(untitledPaths as NSArray, forKey: SerializationKey.untitledTabs)
        coder.encode(untitledPositions as NSArray, forKey: SerializationKey.untitledTabPositions)
        coder.encode(untitledStates as NSArray, forKey: SerializationKey.untitledTabStates)
        
        // -> Call this last, since it goes on writing to the coder in the background queue.
        super.encodeRestorableState(with: coder, backgroundQueue: queue)
    }
    
    
    /// Returns whether the restorable state lists any tab to bring back, or `nil` if it has no tab list.
    ///
    /// - Parameter coder: The restorable state of a window.
    static func hasRestorableTabs(in coder: NSCoder) -> Bool? {
        
        guard coder.containsValue(forKey: SerializationKey.tabs) else { return nil }
        
        let tabs = coder.decodeArrayOfObjects(ofClass: NSData.self, forKey: SerializationKey.tabs) ?? []
        let untitledTabs = coder.decodeArrayOfObjects(ofClass: NSString.self, forKey: SerializationKey.untitledTabs) ?? []
        
        return !tabs.isEmpty || !untitledTabs.isEmpty
    }
    
    
    override func restoreState(with coder: NSCoder) {
        
        super.restoreState(with: coder)
        
        func resolve(_ bookmarkData: NSData) -> URL? {
            var isStale = false
            guard
                let url = try? URL(resolvingBookmarkData: bookmarkData as Data, options: .withSecurityScope, bookmarkDataIsStale: &isStale),
                url.isReachable
            else { return nil }
            
            return url
        }
        
        func data(_ key: String) -> [NSData] {
            coder.decodeArrayOfObjects(ofClass: NSData.self, forKey: key) ?? []
        }
        
        // restore the tabs, and then show the one that was selected
        let selectedURL = coder.decodeObject(of: NSData.self, forKey: SerializationKey.currentDocument).flatMap(resolve)
        let selectedContentsPath = coder.decodeObject(of: NSString.self, forKey: SerializationKey.currentUntitledTab) as String?
        let bookmarks = data(SerializationKey.tabs)
        let asPlainText = coder.decodeArrayOfObjects(ofClass: NSNumber.self, forKey: SerializationKey.tabsAsPlainText) ?? []
        let states = data(SerializationKey.tabStates)
        let previewIndex = coder.containsValue(forKey: SerializationKey.previewTab)
            ? coder.decodeInteger(forKey: SerializationKey.previewTab)
            : nil
        var entries: [RestorableTab] = bookmarks.enumerated().compactMap { index, bookmark in
            resolve(bookmark).map { url in
                RestorableTab(source: .file(url,
                                            asPlainText: asPlainText.indices.contains(index) && asPlainText[index].boolValue,
                                            isPreview: index == previewIndex),
                              state: states.indices.contains(index) ? states[index] as Data : nil)
            }
        }
        
        // put the untitled tabs back between the others
        let untitledPaths = coder.decodeArrayOfObjects(ofClass: NSString.self, forKey: SerializationKey.untitledTabs) ?? []
        let untitledPositions = coder.decodeArrayOfObjects(ofClass: NSNumber.self, forKey: SerializationKey.untitledTabPositions) ?? []
        let untitledStates = data(SerializationKey.untitledTabStates)
        for (index, path) in untitledPaths.enumerated() {
            let url = URL(filePath: path as String)
            guard url.isReachable else { continue }
            
            let position = untitledPositions.indices.contains(index) ? untitledPositions[index].intValue : entries.count
            entries.insert(RestorableTab(source: .untitled(url),
                                         state: untitledStates.indices.contains(index) ? untitledStates[index] as Data : nil),
                           at: min(max(position, 0), entries.count))
        }
        
        let documentController = NSDocumentController.shared as? DocumentController
        documentController?.beginRestoringWindow()
        
        Task {
            var selectedDocument: DataDocument?
            for entry in entries {
                let document: DataDocument?
                switch entry.source {
                    case .file(let url, let asPlainText, let isPreview):
                        await self.restoreTab(at: url, asPlainText: asPlainText, keeps: !isPreview)
                        document = self.tabs.items.first { $0.fileURL == url }
                        
                    case .untitled(let url):
                        document = await self.restoreUntitledTab(contentsURL: url)
                        if url.path(percentEncoded: false) == selectedContentsPath {
                            selectedDocument = document
                        }
                }
                if let state = entry.state {
                    (document as? TextDocument)?.restoreTabState(state)
                }
            }
            // -> Only the selected document was saved before the window had tabs.
            if let selectedURL {
                await self.selectRestoredTab(at: selectedURL)
            } else if let selectedDocument {
                self.show(selectedDocument, recordsHistory: false)
            }
            self.didRestoreTabs()
            documentController?.endRestoringWindow()
        }
    }
    
    
    override func makeWindowControllers() {
        
        let windowController = self.makeDocumentWindowController()
        self.windowController = windowController
        self.addWindowController(windowController)
        
        NotificationCenter.default.post(DidMakeWindowMessage(), subject: self)
        
        // observe document updates for the tabs and the edited marker in the close button
        if self.documentObservers.isEmpty {
            self.documentObservers = [
                NotificationCenter.default.addObserver(for: TextDocument.DidUpdateChangeMessage.self) { [weak self] _ in
                    self?.documentsDidUpdate()
                },
                NotificationCenter.default.addObserver(for: NSDocument.DidChangeFileURLMessage.self) { [weak self] _ in
                    self?.tabsDidChange?()
                },
            ]
        }
    }
    
    
    override func shouldCloseWindowController(_ windowController: NSWindowController, delegate: Any?, shouldClose shouldCloseSelector: Selector?, contextInfo: UnsafeMutableRawPointer?) {
        
        Task {
            // save unsaved changes in the file documents before closing
            var canClose = true
            for document in self.tabs.items where document.isDocumentEdited {
                // ask to the user one-by-one
                guard await self.confirmClosing(document) else {
                    canClose = false
                    break
                }
            }
            
            DelegateContext(delegate: delegate, selector: shouldCloseSelector, contextInfo: contextInfo).perform(from: self, flag: canClose)
        }
    }
    
    
    override func close() {
        
        super.close()
        
        for document in self.tabs.items {
            document.windowController = nil
            // -> Without a host, the closing document leaves the tabs as they are.
            document.hostWindowController = nil
            document.close()
        }
        
        self.documentObservers.removeAll()
    }
    
    
    // MARK: Subclass Methods
    
    /// Returns the window that shows the tabs.
    func makeDocumentWindowController() -> DocumentWindowController {
        
        preconditionFailure("A subclass must make the window.")
    }
    
    
    /// Whether the document shows as text a file that would otherwise open as a preview.
    func opensAsPlainText(_ document: DataDocument) -> Bool {
        
        false
    }
    
    
    /// Opens a tab the window had.
    func restoreTab(at fileURL: URL, asPlainText: Bool, keeps: Bool) async {
        
        preconditionFailure("A subclass must open the file.")
    }
    
    
    /// Selects the tab that was selected, after all the tabs came back.
    func selectRestoredTab(at fileURL: URL) async {
        
        preconditionFailure("A subclass must select the tab.")
    }
    
    
    /// Called after the tabs of the window came back.
    func didRestoreTabs() { }
    
    
    /// Called after the window lost its last tab.
    func didCloseLastTab() { }
    
    
    /// Called after the window shows the document of the selected tab, if any.
    func didDisplaySelectedDocument() { }
    
    
    /// Called when the user is taken to a document.
    func didShow(_ document: DataDocument) { }
    
    
    // MARK: Public Methods
    
    /// Puts a document in a tab and shows it.
    ///
    /// - Parameters:
    ///   - document: The new document.
    ///   - oldDocument: The document of the same file whose tab the new one takes, which is closed.
    ///   - asPreview: Whether a new tab is a preview that the next one replaces.
    ///   - recordsHistory: If `true`, reports the document as one the user went to.
    func addTab(for document: DataDocument, replacing oldDocument: DataDocument? = nil, asPreview: Bool, recordsHistory: Bool = true) {
        
        document.hostWindowController = self.windowController
        if !NSDocumentController.shared.documents.contains(document) {
            NSDocumentController.shared.addDocument(document)
        }
        
        let replacedDocument: DataDocument?
        if let oldDocument {
            self.tabs.replace(oldDocument, with: document)
            self.tabs.select(document)
            replacedDocument = oldDocument
        } else {
            // never replace a preview that has changes
            if let preview = self.tabs.preview, preview.hasChanges {
                self.keepTab(of: preview)
            }
            replacedDocument = self.tabs.open(document, asPreview: asPreview)
        }
        self.show(document, recordsHistory: recordsHistory)
        replacedDocument.map(self.discard)
    }
    
    
    /// Shows the document of a tab.
    ///
    /// - Parameters:
    ///   - document: The document to show.
    ///   - recordsHistory: If `true`, reports the document as one the user went to.
    func show(_ document: DataDocument, recordsHistory: Bool = true) {
        
        guard self.tabs.items.contains(document) else { return assertionFailure() }
        
        self.tabs.select(document)
        self.displaySelectedDocument()
        
        if recordsHistory {
            self.didShow(document)
        }
    }
    
    
    /// Makes the preview tab of the document stay open.
    func keepTab(of document: DataDocument) {
        
        guard self.tabs.preview == document else { return }
        
        self.tabs.keep(document)
    }
    
    
    /// Moves the tab of the document.
    func moveTab(of document: DataDocument, to index: Int) {
        
        self.tabs.move(document, to: index)
    }
    
    
    /// Closes the tab of the document, saving its changes or asking about them first.
    ///
    /// - Returns: `false` if the user canceled.
    @discardableResult func closeTab(of document: DataDocument) async -> Bool {
        
        guard self.tabs.items.contains(document) else { return true }
        
        if document.hasChanges {
            guard await self.confirmClosing(document) else { return false }
        }
        
        // -> The tab may have gone while the user was asked.
        guard self.tabs.items.contains(document) else { return true }
        
        self.removeTab(of: document)
        self.discard(document)
        self.didRemoveTab()
        
        return true
    }
    
    
    /// Closes all the tabs but that of the document, until the user cancels.
    func closeTabs(except document: DataDocument) async {
        
        for other in self.tabs.items where other != document {
            guard await self.closeTab(of: other) else { return }
        }
    }
    
    
    /// Takes the tab of the document out of the window, without closing the document.
    ///
    /// Call `documentsDidUpdate()` or `didRemoveTab()` afterwards.
    func removeTab(of document: DataDocument) {
        
        self.tabs.close(document)
        self.displaySelectedDocument()
        document.windowController = nil
        document.hostWindowController = nil
    }
    
    
    /// Takes the tab of the document out of the window, and does what follows.
    func detachTab(of document: DataDocument) {
        
        guard self.tabs.items.contains(document) else { return }
        
        self.removeTab(of: document)
        self.didRemoveTab()
    }
    
    
    /// Updates the window after a tab left it.
    func didRemoveTab() {
        
        self.documentsDidUpdate()
        
        if self.tabs.items.isEmpty {
            self.didCloseLastTab()
        }
    }
    
    
    /// Closes a document that has no tab anymore.
    func discard(_ document: DataDocument) {
        
        assert(!self.tabs.items.contains(document))
        
        document.windowController = nil
        document.hostWindowController = nil
        document.close()
    }
    
    
    /// Keeps the tabs and the window in step with the documents.
    func documentsDidUpdate() {
        
        // a preview stays open once it's edited
        if let preview = self.tabs.preview, preview.isDocumentEdited {
            self.keepTab(of: preview)
        }
        
        self.windowController?.setDocumentEdited(self.tabs.items.contains(where: \.isDocumentEdited))
        self.tabsDidChange?()
    }
    
    
    // MARK: Private Methods
    
    /// Puts the document of the selected tab in the window.
    private func displaySelectedDocument() {
        
        // -> Without a window, a document would make one of its own.
        guard let windowController else { return }
        
        let document = self.currentDocument
        
        // remove window controller from the document shown until now
        if let shownDocument = windowController.fileDocument, shownDocument != document {
            shownDocument.windowController = nil
        }
        
        document?.windowController = windowController
        windowController.fileDocument = document
        document?.makeWindowControllers()
        
        self.didDisplaySelectedDocument()
    }
    
    
    /// Saves the changes of the document or asks the user about them.
    ///
    /// - Returns: `true` if the document can be closed.
    private func confirmClosing(_ document: DataDocument) async -> Bool {
        
        // show the document the question is about
        // -> A document that saves itself doesn’t ask in the usual case.
        if !type(of: document).autosavesInPlace {
            self.show(document, recordsHistory: false)
        }
        
        return await document.canClose()
    }
    
    
    /// Brings back an untitled tab from its autosaved contents.
    private func restoreUntitledTab(contentsURL: URL) async -> DataDocument? {
        
        do {
            guard
                let document = try await (NSDocumentController.shared as? DocumentController)?.reopenTabContents(at: contentsURL),
                document.hostWindowController == nil
            else { return nil }
            
            self.addTab(for: document, asPreview: false, recordsHistory: false)
            
            return document
        } catch {
            Logger.app.error("Failed to reopen an untitled tab: \(error)")
            return nil
        }
    }
    
    
    private func invalidateTabs() {
        
        self.invalidateRestorableState()
        self.tabsDidChange?()
    }
}


private extension DataDocument {
    
    /// Whether closing the document would lose something without saving it first.
    var hasChanges: Bool {
        
        self.isDocumentEdited || self.hasUnautosavedChanges
    }
}
