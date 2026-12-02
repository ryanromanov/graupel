//
//  SidebarViewController.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2026-05-14.
//
//  ---------------------------------------------------------------------------
//
//  © 2026 1024jp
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

enum SidebarPane: Int, CaseIterable {
    
    case fileBrowser
    case find
    case outline
}


/// The panes beside the content, which the icon rail chooses among.
final class SidebarViewController: NSTabViewController {
    
    // MARK: Public Properties
    
    /// The panes of the window, in the order the icon rail shows them. Files and Find need a folder.
    let panes: [SidebarPane]
    /// The document of the selected tab, which the Outline describes.
    var fileDocument: DataDocument?  { didSet { self.updateDocument() } }
    /// Called when another pane is selected.
    var paneDidChange: (() -> Void)?
    
    var selectedPane: SidebarPane  { self.panes[safe: self.selectedTabViewItemIndex] ?? self.panes[0] }
    
    
    // MARK: Private Properties
    
    private let directoryDocument: DirectoryDocument?
    private let chromeBackgroundView = NSView()
    private var chromeObserver: Task<Void, Never>?
    
    
    // MARK: Lifecycle
    
    init(directoryDocument: DirectoryDocument?, fileDocument: DataDocument?) {
        
        self.directoryDocument = directoryDocument
        self.fileDocument = fileDocument
        self.panes = (directoryDocument == nil) ? [.outline] : SidebarPane.allCases
        
        super.init(nibName: nil, bundle: nil)
    }
    
    
    @available(*, unavailable)
    required init?(coder: NSCoder) {
        
        fatalError("init(coder:) has not been implemented")
    }
    
    
    override func viewDidLoad() {
        
        super.viewDidLoad()
        
        // the icon rail switches the panes
        self.tabStyle = .unspecified
        
        // set identifier for pane restoration
        self.tabView.identifier = NSUserInterfaceItemIdentifier("SidebarTabView")
        
        self.tabViewItems = self.panes.map { pane in
            let item = NSTabViewItem(viewController: pane.viewController(directoryDocument: self.directoryDocument,
                                                                         fileDocument: self.fileDocument))
            item.label = pane.label
            return item
        }
        
        // prepare the background that is drawn in the theme's color when the window has a custom style
        self.chromeBackgroundView.wantsLayer = true
        self.chromeBackgroundView.isHidden = true
        self.chromeBackgroundView.frame = self.view.bounds
        self.chromeBackgroundView.autoresizingMask = [.width, .height]
        self.view.addSubview(self.chromeBackgroundView, positioned: .below, relativeTo: nil)
        
        // set accessibility
        self.view.setAccessibilityElement(true)
        self.view.setAccessibilityRole(.group)
        self.view.setAccessibilityLabel(String(localized: "Sidebar", table: "Document", comment: "accessibility label"))
    }
    
    
    override var selectedTabViewItemIndex: Int {
        
        didSet {
            guard selectedTabViewItemIndex != oldValue else { return }
            
            self.paneDidChange?()
        }
    }
    
    
    override func viewDidAppear() {
        
        super.viewDidAppear()
        
        guard let chrome = (self.view.window as? DocumentWindow)?.chrome else { return }
        
        self.applyChrome(chrome.style)
        self.chromeObserver?.cancel()
        self.chromeObserver = Task { [weak self] in
            for await _ in Observations({ chrome.revision }) {
                self?.applyChrome(chrome.style)
            }
        }
    }
    
    
    override func viewDidDisappear() {
        
        super.viewDidDisappear()
        
        self.chromeObserver?.cancel()
        self.chromeObserver = nil
    }
    
    
    // MARK: Public Methods
    
    /// Shows the given pane, if the window has it.
    ///
    /// - Returns: The view of the pane, or `nil` if the window doesn’t have it.
    @discardableResult func select(_ pane: SidebarPane) -> NSView? {
        
        guard let index = self.panes.firstIndex(of: pane) else { return nil }
        
        self.selectedTabViewItemIndex = index
        
        return self.tabViewItems[index].viewController?.view
    }
    
    
    // MARK: Private Methods
    
    /// Updates the document in the panes that describe it.
    private func updateDocument() {
        
        guard self.isViewLoaded else { return }
        
        for case let viewController as any InspectorPaneHosting in self.tabViewItems.map(\.viewController) {
            viewController.document = self.fileDocument
        }
    }
}


extension SidebarPane {
    
    var label: String {
        
        switch self {
            case .fileBrowser:
                String(localized: "SidebarPane.fileBrowser.label",
                       defaultValue: "File Browser", table: "Document")
            case .find:
                String(localized: "SidebarPane.find.label",
                       defaultValue: "Folder Find", table: "Document",
                       comment: "noun; feature searching for text in documents within a folder")
            case .outline:
                String(localized: "InspectorPane.outline.label",
                       defaultValue: "Outline", table: "Document")
        }
    }
    
    
    var systemImage: String {
        
        switch self {
            case .fileBrowser: "folder"
            case .find: "magnifyingglass"
            case .outline: "list.bullet.indent"
        }
    }
}


private extension SidebarPane {
    
    @MainActor func viewController(directoryDocument: DirectoryDocument?, fileDocument: DataDocument?) -> sending NSViewController {
        
        switch self {
            case .fileBrowser:
                FileBrowserViewController(document: directoryDocument!)
            case .find:
                NSHostingController(rootView: FolderFindView(model: FolderFinder(document: directoryDocument!)))
            case .outline:
                InspectorPaneHostingController(rootView: OutlineInspectorView(document: fileDocument))
        }
    }
}


private extension SidebarViewController {
    
    /// Draws the sidebar in the color of the window chrome, or leaves it to the system when there's no custom style.
    ///
    /// - Parameter style: The style of the chrome, or `nil` for the system style.
    func applyChrome(_ style: ChromeStyle?) {
        
        self.chromeBackgroundView.isHidden = (style == nil)
        self.chromeBackgroundView.layer?.backgroundColor = style?.sidebar.cgColor
    }
}
