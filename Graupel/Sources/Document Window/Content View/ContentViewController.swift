//
//  ContentViewController.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2024-05-04.
//
//  ---------------------------------------------------------------------------
//
//  © 2024-2026 1024jp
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
import StringUtils
import ControlUI

final class ContentViewController: NSViewController {
    
    // MARK: Public Properties
    
    var document: DataDocument?  { didSet { self.updateDocument(from: oldValue) } }
    
    private(set) var hostedViewController: NSViewController
    
    /// The window's runs, which the Run panel shows. They outlive the hosted view controller, which is replaced
    /// when a folder window shows another document.
    let runController = RunController()
    
    /// Whether the document shown has a program running.
    var isRunningDocument: Bool {
        
        guard let fileURL = self.document?.fileURL else { return false }
        
        return self.runController.session(for: fileURL)?.isRunning == true
    }
    
    
    /// Whether the Run panel is shown.
    var isRunPanelShown: Bool  { self.runPanelItem?.isCollapsed == false }
    
    /// Called when the Run panel was shown or hidden.
    var runPanelDidToggle: (() -> Void)?
    
    
    // MARK: Private Properties
    
    /// The editor above and the Run panel below.
    private let splitViewController = NSSplitViewController()
    private let editorViewController = NSViewController()
    private var runPanelItem: NSSplitViewItem?
    private var runPanelObserver: NSKeyValueObservation?
    
    /// Whether the Run panel has had a picture to make room for.
    private var hasMadeRoomForPicture = false
    
    private var windowCloseObserver: (any NSObjectProtocol)?
    /// The editors of the documents shown so far, which keep their scroll position, selection and split views.
    private var editorViewControllers: [ObjectIdentifier: DocumentViewController] = [:]
    
    
    // MARK: Lifecycle
    
    init(document: DataDocument?) {
        
        self.document = document
        self.hostedViewController = Self.viewController(document: document)
        
        super.init(nibName: nil, bundle: nil)
        
        if let document, let viewController = self.hostedViewController as? DocumentViewController {
            self.editorViewControllers[ObjectIdentifier(document)] = viewController
        }
        
        self.editorViewController.addChild(self.hostedViewController)
    }
    
    
    @available(*, unavailable)
    required init?(coder: NSCoder) {
        
        fatalError("init(coder:) has not been implemented")
    }
    
    
    isolated deinit {
        
        if let windowCloseObserver {
            NotificationCenter.default.removeObserver(windowCloseObserver)
        }
    }
    
    
    override func loadView() {
        
        let editorView = NSView()
        editorView.embedSubview(self.hostedViewController.view)
        self.editorViewController.view = editorView
        
        let runPanel = RunPanel(controller: self.runController,
                                run: { [weak self] in self?.runDocument(nil) },
                                hide: { [weak self] in self?.setRunPanelShown(false) },
                                open: { [weak self] in self?.open($0) },
                                pictureDidAppear: { [weak self] in self?.makeRoomForPicture() })
        let runPanelController = NSHostingController(rootView: runPanel)
        runPanelController.sizingOptions = []
        
        let editorItem = NSSplitViewItem(viewController: self.editorViewController)
        let runPanelItem = NSSplitViewItem(viewController: runPanelController)
        runPanelItem.canCollapse = true
        runPanelItem.isCollapsed = true
        runPanelItem.minimumThickness = 90
        runPanelItem.holdingPriority = .init(251)  // above the editor’s, to keep its height when the window resizes
        self.runPanelItem = runPanelItem
        self.runPanelObserver = runPanelItem.observe(\.isCollapsed) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.runPanelDidToggle?() }
        }
        
        self.splitViewController.splitView.isVertical = false
        self.splitViewController.splitView.dividerStyle = .thin
        self.splitViewController.addSplitViewItem(editorItem)
        self.splitViewController.addSplitViewItem(runPanelItem)
        self.addChild(self.splitViewController)
        
        let view = NSView()
        view.embedSubview(self.splitViewController.view)
        
        self.view = view
    }
    
    
    override func viewWillAppear() {
        
        super.viewWillAppear()
        
        // remember the Run panel's height and whether it's shown, for new windows
        // -> Set the `autosaveName` after the view is placed in the window, as WindowContentViewController does.
        let splitView = self.splitViewController.splitView
        if splitView.autosaveName == nil {
            splitView.identifier = NSUserInterfaceItemIdentifier("RunPanelSplitView")
            splitView.autosaveName = "RunPanelSplitView"
        }
    }
    
    
    override func viewDidAppear() {
        
        super.viewDidAppear()
        
        // stop the window's runs when it closes
        if self.windowCloseObserver == nil, let window = self.view.window {
            self.windowCloseObserver = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.runController.stopAll()
                }
            }
        }
    }
    
    
    // MARK: Public Methods
    
    /// Lets go of the editors of the documents that are no longer open.
    ///
    /// - Parameter documents: The documents that are still open.
    func discardEditors(except documents: [DataDocument]) {
        
        let ids = Set(documents.map { ObjectIdentifier($0) })
        self.editorViewControllers = self.editorViewControllers.filter { ids.contains($0.key) }
    }
    
    
    // MARK: Actions
    
    /// Saves the document and runs it.
    @IBAction func runDocument(_ sender: Any?) {
        
        guard let document = self.document as? TextDocument else { return }
        
        self.setRunPanelShown(true)
        
        if let fileURL = document.fileURL, !document.isDocumentEdited {
            self.run(document: document, fileURL: fileURL)
        } else {
            // an untitled document gets a Save panel; nothing runs if the user cancels it or the save fails
            document.save(withDelegate: self, didSave: #selector(document(_:didSave:contextInfo:)), contextInfo: nil)
        }
    }
    
    
    /// Stops the program that's running.
    @IBAction func stopRun(_ sender: Any?) {
        
        self.runController.stop()
    }
    
    
    /// Runs the document, or stops its run if one is going; the top bar's Run button.
    @IBAction func toggleRun(_ sender: Any?) {
        
        if self.isRunningDocument, let fileURL = self.document?.fileURL {
            self.runController.session(for: fileURL)?.stop()
        } else {
            self.runDocument(sender)
        }
    }
    
    
    /// Shows or hides the Run panel.
    @IBAction func toggleRunPanel(_ sender: Any?) {
        
        self.setRunPanelShown(self.runPanelItem?.isCollapsed == true)
    }
    
    
    // MARK: Private Methods
    
    /// Runs the saved document after `runDocument(_:)` saved it.
    @objc private func document(_ document: NSDocument, didSave: Bool, contextInfo: UnsafeMutableRawPointer?) {
        
        guard didSave, let document = document as? TextDocument, let fileURL = document.fileURL else { return }
        
        self.run(document: document, fileURL: fileURL)
    }
    
    
    /// Runs the saved file with the command for the document's syntax.
    private func run(document: TextDocument, fileURL: URL) {
        
        guard let command = RunCommand.command(syntaxName: document.syntaxName) else {
            let syntaxName = (document.syntaxName == SyntaxName.none)
                ? String(localized: "this document", table: "Run", comment: "used in place of the syntax name when the document has none")
                : document.syntaxName
            self.runController.show(notice: String(localized: "Graupel doesn’t know how to run \(syntaxName). Set a run command in Settings > Language Servers.", table: "Run"))
            return
        }
        
        Task {
            await self.runController.run(fileURL: fileURL, command: command)
        }
    }
    
    
    /// Opens the file that a link in the output points to and selects the line, or the column if it's given.
    private func open(_ link: RunOutputLink) {
        
        NSDocumentController.shared.openTextDocument(at: link.fileURL) { string in
            guard let lineRange = (string as String).rangeForLine(in: FuzzyRange(location: link.line, length: 1),
                                                                   includingLineEnding: false)
            else { return nil }
            
            if let column = link.column, column > 0 {
                return NSRange(location: min(lineRange.location + column - 1, lineRange.upperBound), length: 0)
            }
            return lineRange
        }
    }
    
    
    /// Shows or hides the Run panel.
    private func setRunPanelShown(_ isShown: Bool) {
        
        guard let runPanelItem = self.runPanelItem, runPanelItem.isCollapsed == isShown else { return }
        
        runPanelItem.animator().isCollapsed = !isShown
    }
    
    
    /// Makes a low Run panel higher for the window's first picture, which would be too small to read.
    ///
    /// Only the first one, so that the panel keeps the height the user gives it.
    private func makeRoomForPicture() {
        
        guard !self.hasMadeRoomForPicture, let runPanelItem = self.runPanelItem, !runPanelItem.isCollapsed else { return }
        
        self.hasMadeRoomForPicture = true
        
        let splitView = self.splitViewController.splitView
        let height = min(280, splitView.bounds.height / 2)
        
        guard runPanelItem.viewController.view.frame.height < height else { return }
        
        splitView.setPosition(splitView.bounds.height - height - splitView.dividerThickness, ofDividerAt: 0)
    }
    
    
    // MARK: Private Methods
    
    /// Updates the hosted view controller when the document changes.
    ///
    /// - Parameter oldDocument: The previous document.
    private func updateDocument(from oldDocument: DataDocument?) {
        
        guard oldDocument != self.document else { return }
        
        // remove only the hosted view controller to preserve accessories such as the status bar
        // -> Split view item accessory controllers can be attached as children (2026-05, macOS 26).
        self.hostedViewController.viewIfLoaded?.removeFromSuperview()
        self.hostedViewController.removeFromParent()
        
        self.hostedViewController = self.viewController(for: self.document)
        self.editorViewController.addChild(self.hostedViewController)
        self.editorViewController.viewIfLoaded?.embedSubview(self.hostedViewController.view)
        
        // the Run panel follows the editor to the document's run
        if let fileURL = self.document?.fileURL {
            self.runController.select(fileURL: fileURL)
        }
    }
    
    
    /// Returns the view controller to show the document, reusing the editor shown before.
    private func viewController(for document: DataDocument?) -> NSViewController {
        
        guard let document = document as? TextDocument else { return Self.viewController(document: document) }
        
        if let viewController = self.editorViewControllers[ObjectIdentifier(document)] {
            return viewController
        }
        
        let viewController = DocumentViewController(document: document)
        self.editorViewControllers[ObjectIdentifier(document)] = viewController
        
        return viewController
    }
    
    
    /// Creates a new view controller with the passed-in document.
    ///
    /// - Parameter document: The represented document.
    /// - Returns: A view controller.
    private static func viewController(document: DataDocument?) -> sending NSViewController {
        
        switch document {
            case let document as TextDocument:
                DocumentViewController(document: document)
            case let document as PreviewDocument:
                Self.hostingController(rootView: FilePreviewView(item: document))
            case .none:
                Self.hostingController(rootView: NoDocumentView())
            default:
                preconditionFailure()
        }
    }
    
    
    /// Creates a hosting controller that doesn’t propagate the SwiftUI content’s ideal size to the split view pane layout.
    ///
    /// - Parameter rootView: The SwiftUI view to host.
    /// - Returns: A hosting controller.
    private static func hostingController(rootView: some View) -> sending NSViewController {
        
        let controller = NSHostingController(rootView: rootView)
        controller.sizingOptions = []
        
        return controller
    }
}


extension ContentViewController: NSUserInterfaceValidations {
    
    func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        
        switch item.action {
            case #selector(runDocument):
                return self.document is TextDocument
            case #selector(stopRun):
                return self.runController.isRunning
            case #selector(toggleRun):
                return self.document is TextDocument
            case #selector(toggleRunPanel):
                (item as? NSMenuItem)?.title = (self.runPanelItem?.isCollapsed == false)
                    ? String(localized: "Hide Run Panel", table: "MainMenu", comment: "verb; menu item")
                    : String(localized: "Show Run Panel", table: "MainMenu", comment: "verb; menu item")
                return self.document is TextDocument
            default:
                return true
        }
    }

}


private extension NSView {
    
    /// Adds a subview constrained to fill the receiver.
    ///
    /// - Parameter subview: The subview to embed.
    func embedSubview(_ subview: NSView) {
        
        subview.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(subview)
        
        NSLayoutConstraint.activate([
            subview.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            subview.trailingAnchor.constraint(equalTo: self.trailingAnchor),
            subview.topAnchor.constraint(equalTo: self.topAnchor),
            subview.bottomAnchor.constraint(equalTo: self.bottomAnchor),
        ])
    }
}
