//
//  SettingsWindowController.swift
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
import SwiftUI

final class SettingsWindowController: NSWindowController {
    
    // MARK: Lifecycle
    
    /// Instantiates a SettingsWindowController.
    init() {
        
        let viewController = SettingsViewController()
        let window = SettingsWindow(contentViewController: viewController)
        window.styleMask = [.closable, .titled, .resizable, .fullSizeContentView]  // height only; see show(_:animates:)
        window.collectionBehavior.insert(.fullScreenNone)
        window.standardWindowButton(.zoomButton)?.isEnabled = false
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        
        super.init(window: window)
        
        viewController.updateWindowStyle()
    }
    
    
    @available(*, unavailable)
    required init?(coder: NSCoder) {
        
        fatalError("init(coder:) has not been implemented")
    }
    
    
    // MARK: Public Methods
    
    /// Opens a specific pane.
    ///
    /// - Parameter pane: The pane to display.
    func openPane(_ pane: SettingsPane) {
        
        (self.contentViewController as? SettingsViewController)?.selectedPane = pane
        self.showWindow(nil)
    }
}


// MARK: - Window

private final class SettingsWindow: NSWindow {
    
    override var canBecomeMain: Bool {
        
        // workaround ShareLink issue (2025-08, macOS 26, fixed in macOS 27, FB19287270)
        guard #available(macOS 27, *) else { return true }
        
        return false
    }
    
    
    override var isZoomable: Bool {
        
        // the window is resizable only to change its height
        false
    }
    
    
    override func cancelOperation(_ sender: Any?) {
        
        self.close()
    }
    
    
    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        
        switch menuItem.action {
            case #selector(toggleToolbarShown):
                return false
                
            default:
                return super.validateMenuItem(menuItem)
        }
    }
}


// MARK: - View Controller

/// The rail of panes and the pane beside it.
private final class SettingsViewController: NSViewController {
    
    // MARK: Public Properties
    
    var selectedPane: SettingsPane = .general {
        
        didSet {
            guard self.selectedPane != oldValue else { return }
            
            self.show(self.selectedPane)
            if self.isViewLoaded {  // avoid storing initial state
                UserDefaults.standard.setValue(self.selectedPane.rawValue, forKey: Self.lastPaneKey)
            }
        }
    }
    
    
    // MARK: Private Properties
    
    /// The user default key to store the last opened pane.
    private static let lastPaneKey = "lastPreferencesPaneIdentifier"
    
    /// The room above the pane for the window buttons.
    private static let topInset: Double = 28
    
    /// The extra room above a pane's content, so its first heading is level with the rail's first item.
    private static let contentTopPadding: Double = 5
    
    private let chrome = WindowChrome()
    private var paneControllers: [SettingsPane: NSHostingController<AnyView>] = [:]
    private weak var currentController: NSViewController?
    private let paneContainer = NSView()
    private let scrollView = NSScrollView()
    private let documentView = FlippedView()
    private var frameObserver: (any NSObjectProtocol)?
    
    
    // MARK: View Controller Methods
    
    override func loadView() {
        
        let model = SelectionModel(selection: self.selectedPane) { [unowned self] in self.selectedPane = $0 }
        let rail = NSHostingView(rootView: RailHost(model: model, chrome: self.chrome))
        rail.safeAreaRegions = []
        rail.translatesAutoresizingMaskIntoConstraints = false
        self.paneContainer.translatesAutoresizingMaskIntoConstraints = false
        
        // a pane taller than the screen scrolls; the scroll view starts below the window buttons
        // so the pane doesn't scroll under them
        self.scrollView.translatesAutoresizingMaskIntoConstraints = false
        self.scrollView.drawsBackground = false
        self.scrollView.automaticallyAdjustsContentInsets = false  // already below the title bar
        self.scrollView.hasVerticalScroller = true
        self.scrollView.hasHorizontalScroller = false
        self.scrollView.autohidesScrollers = true
        self.scrollView.horizontalScrollElasticity = .none
        self.documentView.translatesAutoresizingMaskIntoConstraints = false
        self.scrollView.documentView = self.documentView
        self.paneContainer.addSubview(self.scrollView)
        let clipView = self.scrollView.contentView
        NSLayoutConstraint.activate([
            self.scrollView.leadingAnchor.constraint(equalTo: self.paneContainer.leadingAnchor),
            self.scrollView.trailingAnchor.constraint(equalTo: self.paneContainer.trailingAnchor),
            self.scrollView.topAnchor.constraint(equalTo: self.paneContainer.topAnchor, constant: Self.topInset),
            self.scrollView.bottomAnchor.constraint(equalTo: self.paneContainer.bottomAnchor),
            self.documentView.leadingAnchor.constraint(equalTo: clipView.leadingAnchor),
            self.documentView.trailingAnchor.constraint(equalTo: clipView.trailingAnchor),
            self.documentView.topAnchor.constraint(equalTo: clipView.topAnchor),
            // a pane with a table fills a window made taller than the pane
            self.documentView.heightAnchor.constraint(greaterThanOrEqualTo: clipView.heightAnchor),
        ])
        
        let view = NSView()
        view.addSubview(rail)
        view.addSubview(self.paneContainer)
        NSLayoutConstraint.activate([
            rail.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            rail.topAnchor.constraint(equalTo: view.topAnchor),
            rail.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            rail.widthAnchor.constraint(equalToConstant: SettingsRail.width),
            self.paneContainer.leadingAnchor.constraint(equalTo: rail.trailingAnchor),
            self.paneContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            self.paneContainer.topAnchor.constraint(equalTo: view.topAnchor),
            self.paneContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        self.view = view
        self.model = model
        
        // select last used pane
        if let identifier = UserDefaults.standard.string(forKey: Self.lastPaneKey),
           let pane = SettingsPane(rawValue: identifier)
        {
            self.selectedPane = pane
        }
        self.model?.selection = self.selectedPane
        self.show(self.selectedPane, animates: false)
        self.observeChrome()
        
        self.frameObserver = NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: self.scrollView, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateScrollElasticity() }
        }
    }
    
    
    // MARK: Public Methods
    
    /// Draws the window in the colors of the window theme.
    func updateWindowStyle() {
        
        guard let window = self.view.window, let style = self.chrome.style else { return }
        
        window.appearance = NSAppearance(named: style.isDark ? .darkAqua : .aqua)
        window.backgroundColor = style.background
    }
    
    
    // MARK: Private Methods
    
    private var model: SelectionModel?
    
    
    private func observeChrome() {
        
        withObservationTracking {
            _ = self.chrome.revision
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.updateWindowStyle()
                self?.observeChrome()
            }
        }
    }
    
    
    /// Shows a pane and fits the window to it.
    private func show(_ pane: SettingsPane, animates: Bool = true) {
        
        self.model?.selection = pane
        guard self.isViewLoaded else { return }
        
        let controller = self.paneControllers[pane] ?? {
            let controller = NSHostingController(rootView: AnyView(pane.contentView.scenePadding().padding(.top, Self.contentTopPadding)))
            controller.sizingOptions = .intrinsicContentSize
            self.paneControllers[pane] = controller
            return controller
        }()
        
        if self.currentController !== controller {
            self.currentController?.view.removeFromSuperview()
            self.currentController?.removeFromParent()
            self.addChild(controller)
            controller.view.translatesAutoresizingMaskIntoConstraints = false
            // let a pane with a table be stretched taller than its own height
            controller.view.setContentHuggingPriority(.defaultLow, for: .vertical)
            self.documentView.addSubview(controller.view)
            NSLayoutConstraint.activate([
                controller.view.leadingAnchor.constraint(equalTo: self.documentView.leadingAnchor),
                controller.view.topAnchor.constraint(equalTo: self.documentView.topAnchor),
                controller.view.trailingAnchor.constraint(equalTo: self.documentView.trailingAnchor),
                controller.view.bottomAnchor.constraint(equalTo: self.documentView.bottomAnchor),
            ])
            self.currentController = controller
            self.documentView.scroll(.zero)
        }
        
        self.view.window?.title = pane.label
        
        // don't put the cursor in the pane's first text field on opening it;
        // the hosting view focuses it a moment after the pane appears
        DispatchQueue.main.async { [weak self] in
            guard let window = self?.view.window, window.firstResponder is NSTextView else { return }
            window.makeFirstResponder(nil)
        }
        
        // fit the window to the pane
        guard let window = self.view.window else { return }
        controller.view.layoutSubtreeIfNeeded()
        let size = controller.view.fittingSize
        let paneHeight = max(Self.topInset + size.height, 320)
        // stop at the screen's usable height; the rest of the pane scrolls
        let visibleFrame = (window.screen ?? NSScreen.main)?.visibleFrame
        let chromeHeight = window.frameRect(forContentRect: .zero).height
        let maxHeight = visibleFrame.map { $0.height - chromeHeight } ?? .greatestFiniteMagnitude
        let width = SettingsRail.width + size.width
        let contentSize = NSSize(width: width, height: min(paneHeight, maxHeight))
        
        // the width is fixed; the height can go down to scroll the pane,
        // and up past the pane's own height only if a table can take the room
        window.contentMinSize = NSSize(width: width, height: min(320, contentSize.height))
        window.contentMaxSize = NSSize(width: width, height: pane.hasFlexibleHeight ? .greatestFiniteMagnitude : paneHeight)
        let frameSize = window.frameRect(forContentRect: NSRect(origin: .zero, size: contentSize)).size
        var frame = NSRect(origin: window.frame.origin, size: frameSize)
            .offsetBy(dx: 0, dy: window.frame.height - frameSize.height)
        // keep the whole window on screen when it grows
        if let visibleFrame, frame.minY < visibleFrame.minY {
            frame.origin.y = visibleFrame.minY
        }
        window.setFrame(frame, display: true, animate: animates && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        self.updateScrollElasticity()
    }
    
    
    /// Lets the pane bounce when it scrolls, and keeps it still when it fits.
    private func updateScrollElasticity() {
        
        self.view.layoutSubtreeIfNeeded()
        let scrolls = self.documentView.frame.height > self.scrollView.contentView.bounds.height + 0.5
        self.scrollView.verticalScrollElasticity = scrolls ? .automatic : .none
    }
    
    
    override func viewDidAppear() {
        
        super.viewDidAppear()
        
        self.updateWindowStyle()
        self.show(self.selectedPane, animates: false)
    }
}


/// The document view of the pane's scroll view, flipped so a pane starts at the top.
private final class FlippedView: NSView {
    
    override var isFlipped: Bool { true }
}


/// The selected pane, shared between the rail and the view controller.
@Observable private final class SelectionModel {
    
    var selection: SettingsPane { didSet { if self.selection != oldValue { self.onChange(self.selection) } } }
    @ObservationIgnored private let onChange: (SettingsPane) -> Void
    
    
    init(selection: SettingsPane, onChange: @escaping (SettingsPane) -> Void) {
        
        self.selection = selection
        self.onChange = onChange
    }
}


private struct RailHost: View {
    
    let model: SelectionModel
    let chrome: WindowChrome
    
    
    var body: some View {
        
        SettingsRail(panes: SettingsPane.allCases.map { $0 },
                     selection: Bindable(self.model).selection,
                     chrome: self.chrome)
    }
}
