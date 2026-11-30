//
//  DocumentController+Tabs.swift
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
import Defaults

/// Where to show a document that has no window yet.
enum DocumentPlacement {
    
    /// A tab of the frontmost window.
    case tab
    /// A window of its own.
    case window
}


extension DocumentController {
    
    /// The document of the frontmost window that has tabs.
    var frontTabbedDocument: TabbedDocument? {
        
        // -> Don't use `NSApp.mainWindow` since it returns `nil` when the app is inactive.
        //    The other windows follow for when none is on screen, such as while the app is hidden.
        let windows = NSApp.orderedWindows + NSApp.windows.filter(\.isMiniaturized) + NSApp.windows
        
        // -> A window can outlive its document for a while after closing.
        return windows.lazy
            .compactMap { ($0.windowController as? DocumentWindowController)?.tabbedDocument }
            .first { self.documents.contains($0) }
    }
    
    
    /// Puts a document that has no window in a tab, of the frontmost window or of a new one.
    ///
    /// - Parameter document: The document to place. Its window isn’t brought forward.
    func place(_ document: DataDocument) {
        
        assert(document.hostWindowController == nil)
        
        let placement = self.requestedPlacement
            ?? (UserDefaults.standard[.opensFilesInNewWindows] ? .window : .tab)
        
        let target: TabbedDocument
        if placement == .tab, let front = self.frontTabbedDocument {
            target = front
        } else {
            let tabGroup = TabGroupDocument.make()
            tabGroup.makeWindowControllers()
            target = tabGroup
        }
        
        target.addTab(for: document, asPreview: false)
    }
    
    
    /// Performs an action that shows documents, putting them in the given place.
    func withPlacement(_ placement: DocumentPlacement, _ action: () -> Void) {
        
        let previous = self.requestedPlacement
        self.requestedPlacement = placement
        action()
        self.requestedPlacement = previous
    }
    
    
    /// Moves a document from its tab to a window of its own.
    func moveToNewWindow(_ document: TextDocument) {
        
        (document.hostWindowController?.tabbedDocument)?.detachTab(of: document)
        
        self.withPlacement(.window) {
            document.makeWindowControllers()
        }
        document.showWindows()
    }
}
