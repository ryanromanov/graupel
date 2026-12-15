//
//  HelpRouting.swift
//
//  Graupel
//  https://github.com/ryanromanov/graupel
//
//  ---------------------------------------------------------------------------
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
import ObjectiveC

enum HelpRouting {
    
    /// Sends every request for a Help page to Graupel's Help window and lists the pages in the Help menu's search.
    ///
    /// SwiftUI's `HelpLink(anchor:)`, the Help button of an `NSAlert`, and the alerts AppKit builds for errors
    /// with a help anchor all open their page through `NSHelpManager.openHelpAnchor(_:inBook:)`,
    /// so replacing that one method sends them all to the Help window, including alerts Graupel doesn't build itself.
    @MainActor static func install() {
        
        guard
            let original = class_getInstanceMethod(NSHelpManager.self, #selector(NSHelpManager.openHelpAnchor(_:inBook:))),
            let replacement = class_getInstanceMethod(NSHelpManager.self, #selector(NSHelpManager.graupel_openHelpAnchor(_:inBook:)))
        else { return assertionFailure() }
        
        method_exchangeImplementations(original, replacement)
        
        NSApp.registerUserInterfaceItemSearchHandler(HelpSearchHandler.shared)
    }
}


private extension NSHelpManager {
    
    /// Opens the page in Graupel's Help window instead of the system's Help viewer.
    @objc func graupel_openHelpAnchor(_ anchor: NSHelpManager.AnchorName, inBook book: NSHelpManager.BookName?) {
        
        MainActor.assumeIsolated {
            HelpWindowController.shared.show(anchor: anchor)
        }
    }
}


/// Lists Help pages in the search field of the Help menu.
private final class HelpSearchHandler: NSObject, NSUserInterfaceItemSearching, Sendable {
    
    static let shared = HelpSearchHandler()
    
    
    func searchForItems(withSearch searchString: String, resultLimit: Int, matchedItemHandler handleMatchedItems: @escaping ([Any]) -> Void) {
        
        let pages = HelpBook.main?.search(searchString) ?? []
        
        handleMatchedItems(pages.prefix(resultLimit).map { $0.url as NSURL })
    }
    
    
    func localizedTitles(forItem item: Any) -> [String] {
        
        guard let url = item as? URL else { return [] }
        
        return HelpBook.main?.page(at: url).map { [$0.title] } ?? []
    }
    
    
    func performAction(forItem item: Any) {
        
        guard let url = item as? URL else { return }
        
        DispatchQueue.main.async {
            HelpWindowController.shared.show(url: url)
        }
    }
    
    
    func showAllHelpTopics(forSearch searchString: String) {
        
        DispatchQueue.main.async {
            HelpWindowController.shared.show(search: searchString)
        }
    }
}
