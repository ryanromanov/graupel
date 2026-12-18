//
//  DocumentController+Restoration.swift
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

/// Documents that AppKit reopens from their autosaved contents, such as untitled ones, while the app starts.
///
/// They would each get a window, though the window they were a tab of comes back too. So they are held back
/// until the windows have their tabs again, and what no window claimed is placed afterwards.
struct HeldDocuments {
    
    /// The autosaved contents that the app itself asks to reopen.
    var requested: Set<URL> = []
    /// The autosaved contents AppKit asked to reopen, whose documents wait for a window.
    var held: Set<URL> = []
    /// The documents to place if no window claims them.
    var waiting: [TextDocument] = []
    /// The number of held documents still being reopened.
    var reopening = 0
    /// The number of windows still bringing back their tabs.
    var restoringWindows = 0
    var didFinishLaunching = false
    var didFinishRestoringWindows = false
    /// Whether a window was brought back with none of its tabs, and so closed.
    var closedEmptyWindow = false
    
    
    /// Whether the app has started and every window it brings back has been made.
    var isAppReady: Bool  { self.didFinishLaunching && self.didFinishRestoringWindows }
}


extension DocumentController {
    
    /// Whether the document waits for a window to claim it, and so must not make one.
    func isHeld(_ document: NSDocument) -> Bool {
        
        guard let url = document.autosavedContentsFileURL ?? document.fileURL else { return false }
        
        return self.heldDocuments.held.contains(url.standardizedFileURL)
    }
    
    
    /// Reopens the autosaved contents of a tab for the window that holds it.
    func reopenTabContents(at url: URL) async throws -> DataDocument? {
        
        self.heldDocuments.requested.insert(url.standardizedFileURL)
        defer { self.heldDocuments.requested.remove(url.standardizedFileURL) }
        
        let (document, _) = try await self.reopenDocument(for: nil, withContentsOf: url, display: false)
        
        return document as? DataDocument
    }
    
    
    /// Notes that a window started bringing back its tabs.
    func beginRestoringWindow() {
        
        self.heldDocuments.restoringWindows += 1
    }
    
    
    /// Notes that a window has its tabs again.
    func endRestoringWindow() {
        
        self.heldDocuments.restoringWindows -= 1
        self.schedulePlacingHeldDocuments()
    }
    
    
    /// Notes that a window was brought back without any of its tabs and closed.
    ///
    /// AppKit counts the window as restored and so doesn't run the launch action itself.
    func didCloseEmptyRestoredWindow() {
        
        self.heldDocuments.closedEmptyWindow = true
        self.schedulePlacingHeldDocuments()
    }
    
    
    /// Notes that the app has started.
    func didFinishLaunching() {
        
        self.heldDocuments.didFinishLaunching = true
        self.schedulePlacingHeldDocuments()
        
        // -> Never leave documents without a window, in case AppKit doesn't report the end of restoration.
        Task {
            try? await Task.sleep(for: .seconds(10))
            self.didFinishRestoringWindows()
        }
    }
    
    
    /// Notes that every window the app brings back has been made.
    func didFinishRestoringWindows() {
        
        self.heldDocuments.didFinishRestoringWindows = true
        self.schedulePlacingHeldDocuments()
    }
    
    
    /// Places the held documents once the app is ready, the documents are reopened,
    /// and the windows have their tabs.
    func schedulePlacingHeldDocuments() {
        
        DispatchQueue.main.async { [weak self] in
            guard
                let self,
                self.heldDocuments.isAppReady,
                self.heldDocuments.reopening == 0,
                self.heldDocuments.restoringWindows == 0
            else { return }
            
            let documents = self.heldDocuments.waiting
            self.heldDocuments.waiting = []
            self.heldDocuments.held = []
            
            for document in documents where document.hostWindowController == nil && self.documents.contains(document) {
                document.makeWindowControllers()
                document.showWindows()
            }
            
            // do what the app does when it starts with nothing open, if the windows brought back all closed
            if self.heldDocuments.closedEmptyWindow {
                self.heldDocuments.closedEmptyWindow = false
                if !self.documents.contains(where: { $0 is TabbedDocument }) {
                    self.performOnLaunchAction()
                }
            }
        }
    }
}
