//
//  TabGroupDocument.swift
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

/// The document of a window that shows files in tabs without a folder.
///
/// It has no file of its own, and it closes with its last tab.
final class TabGroupDocument: TabbedDocument {
    
    /// The type declared for the document in the Info.plist.
    static var typeName: String  { Bundle.main.bundleIdentifier! + ".tab-group" }
    
    static let windowIdentifier = NSUserInterfaceItemIdentifier("TabGroupWindow")
    
    
    // MARK: Lifecycle
    
    /// Creates a window’s document and adds it to the document controller, without a window.
    static func make() -> TabGroupDocument {
        
        let document = TabGroupDocument()
        document.fileType = Self.typeName
        // -> Otherwise, it would take a number from the untitled files.
        //    The window shows the name of the selected tab instead.
        document.displayName = Bundle.main.bundleName
        NSDocumentController.shared.addDocument(document)
        
        return document
    }
    
    
    // MARK: Document Methods
    
    override nonisolated static var autosavesInPlace: Bool {
        
        true
    }
    
    
    override func makeWindowControllers() {
        
        super.makeWindowControllers()
        
        // restore the window by itself
        // -> AppKit would otherwise bring it back as a document of the default type.
        //    Set this after the window controller is added, which sets its own class.
        self.windowController?.window?.identifier = Self.windowIdentifier
        self.windowController?.window?.restorationClass = TabGroupRestorer.self
    }
    
    
    override func data(ofType typeName: String) throws -> Data {
        
        throw CocoaError(.featureUnsupported)
    }
    
    
    override nonisolated func read(from data: Data, ofType typeName: String) throws {
        
        throw CocoaError(.featureUnsupported)
    }
    
    
    override func rename(_ sender: Any?) {
        
        self.currentDocument?.rename(sender)
    }
    
    
    override func move(_ sender: Any?) {
        
        self.currentDocument?.move(sender)
    }
    
    
    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        
        switch item.action {
            case #selector(rename(_:)),
                 #selector(move(_:) as (Any?) -> Void):
                return (self.currentDocument as? TextDocument)?.validateUserInterfaceItem(item) ?? false
                
            default:
                return super.validateUserInterfaceItem(item)
        }
    }
    
    
    // MARK: Tabbed Document Methods
    
    override func makeDocumentWindowController() -> DocumentWindowController {
        
        DocumentWindowController(tabbedDocument: self)
    }
    
    
    override func restoreTab(at fileURL: URL, asPlainText: Bool, keeps: Bool) async {
        
        do {
            let (document, _) = try await NSDocumentController.shared.openDocument(withContentsOf: fileURL, display: false)
            
            guard let document = document as? DataDocument, document.hostWindowController == nil else { return }
            
            self.addTab(for: document, asPreview: !keeps, recordsHistory: false)
        } catch {
            Logger.app.error("Failed to reopen a tab: \(error)")
        }
    }
    
    
    override func selectRestoredTab(at fileURL: URL) async {
        
        guard let document = self.tabs.items.first(where: { $0.fileURL == fileURL }) else { return }
        
        self.show(document, recordsHistory: false)
    }
    
    
    override func didRestoreTabs() {
        
        // nothing came back
        if self.tabs.items.isEmpty {
            self.close()
            (NSDocumentController.shared as? DocumentController)?.didCloseEmptyRestoredWindow()
        }
    }
    
    
    override func didCloseLastTab() {
        
        self.close()
    }
}


// MARK: -

/// Brings back the windows of `TabGroupDocument`.
final class TabGroupRestorer: NSObject, NSWindowRestoration {
    
    static func restoreWindow(withIdentifier identifier: NSUserInterfaceItemIdentifier, state: NSCoder, completionHandler: @escaping (NSWindow?, (any Error)?) -> Void) {
        
        // don't bring back a window that had no tabs to keep, such as an empty untitled document
        if TabGroupDocument.hasRestorableTabs(in: state) == false {
            Logger.app.debug("Skipped restoring a window without tabs")
            completionHandler(nil, CocoaError(.userCancelled))
            (NSDocumentController.shared as? DocumentController)?.didCloseEmptyRestoredWindow()
            return
        }
        
        let document = TabGroupDocument.make()
        document.makeWindowControllers()
        
        completionHandler(document.windowController?.window, nil)
    }
}
