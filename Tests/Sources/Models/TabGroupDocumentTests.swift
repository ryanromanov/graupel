//
//  TabGroupDocumentTests.swift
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
import Testing
import Defaults
import URLUtils
@testable import Graupel

@MainActor struct TabGroupDocumentTests {
    
    @Test func closingTheLastTabClosesTheDocument() async throws {
        
        let (tabGroup, documents, folderURL) = try self.makeTabGroup(files: ["a.txt", "b.txt"])
        defer { try? FileManager.default.removeItem(at: folderURL) }
        
        #expect(await tabGroup.closeTab(of: documents[0]))
        #expect(NSDocumentController.shared.documents.contains(tabGroup))
        
        #expect(await tabGroup.closeTab(of: documents[1]))
        #expect(!NSDocumentController.shared.documents.contains(tabGroup))
    }
    
    
    @Test func closingADocumentRemovesItsTab() throws {
        
        // -> A document finds its tab through the window.
        // -> Tests share the app’s settings, and an editor in a window changes this one of the system.
        let key = "NSAutomaticPeriodSubstitutionEnabled"
        let savedValue = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier!)?[key]
        
        let (tabGroup, documents, folderURL) = try self.makeTabGroup(files: ["a.txt", "b.txt"], withWindow: true)
        defer {
            tabGroup.close()
            UserDefaults.standard.set(savedValue, forKey: key)
            try? FileManager.default.removeItem(at: folderURL)
        }
        
        documents[0].close()
        
        #expect(tabGroup.tabs.items == [documents[1]])
        #expect(documents[0].hostWindowController == nil)
    }
    
    
    @Test func closingTheWindowClosesItsDocuments() throws {
        
        let (tabGroup, documents, folderURL) = try self.makeTabGroup(files: ["a.txt", "b.txt"])
        defer { try? FileManager.default.removeItem(at: folderURL) }
        
        tabGroup.close()
        
        #expect(documents.allSatisfy { !NSDocumentController.shared.documents.contains($0) })
    }
    
    
    @Test func tabsAreRestoredWithTheirSettings() async throws {
        
        let (tabGroup, documents, folderURL) = try self.makeTabGroup(files: ["a.txt", "b.txt"])
        // -> Tests share the app’s settings, and choosing a syntax notes it as recently used.
        let recentSyntaxNames = UserDefaults.standard[.recentSyntaxNames]
        defer {
            UserDefaults.standard[.recentSyntaxNames] = recentSyntaxNames
            try? FileManager.default.removeItem(at: folderURL)
        }
        documents[1].setSyntax(name: "Swift")
        tabGroup.show(documents[0])
        
        let archiver = NSKeyedArchiver(requiringSecureCoding: true)
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        tabGroup.encodeRestorableState(with: archiver, backgroundQueue: queue)
        await withCheckedContinuation { continuation in  // AppKit encodes part of the state there
            queue.addBarrierBlock { continuation.resume() }
        }
        archiver.finishEncoding()
        tabGroup.close()
        
        let restored = TabGroupDocument.make()
        defer { restored.close() }
        restored.restoreState(with: try NSKeyedUnarchiver(forReadingFrom: archiver.encodedData))
        
        // -> The settings come last, so wait for the selection that follows them.
        #expect(await Task.waitFor { restored.tabs.items.count == 2 && restored.currentDocument?.fileURL?.lastPathComponent == "a.txt" })
        #expect(restored.tabs.items.compactMap(\.fileURL?.lastPathComponent) == ["a.txt", "b.txt"])
        #expect((restored.tabs.items.last as? TextDocument)?.syntaxName == "Swift")
    }
    
    
    // MARK: Private Methods
    
    /// Makes a window’s document with a tab for each of new files.
    private func makeTabGroup(files: [String], withWindow: Bool = false) throws -> (TabGroupDocument, [TextDocument], URL) {
        
        let folderURL = try FileManager.default.makeTemporaryDirectory().resolvingSymlinksInPath()
        let tabGroup = TabGroupDocument.make()
        if withWindow {
            tabGroup.makeWindowControllers()
        }
        let documents = try files.map { name in
            let url = folderURL.appending(path: name, directoryHint: .notDirectory)
            try Data("text\n".utf8).write(to: url)
            let document = try TextDocument(contentsOf: url, ofType: "public.plain-text")
            tabGroup.addTab(for: document, asPreview: false)
            
            return document
        }
        
        return (tabGroup, documents, folderURL)
    }
}
