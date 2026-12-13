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
        window.styleMask = [.closable, .titled, .fullSizeContentView]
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
    
    private let chrome = WindowChrome()
    private var paneControllers: [SettingsPane: NSHostingController<AnyView>] = [:]
    private weak var currentController: NSViewController?
    private let paneContainer = NSView()
    
    
    // MARK: View Controller Methods
    
    override func loadView() {
        
        let model = SelectionModel(selection: self.selectedPane) { [unowned self] in self.selectedPane = $0 }
        let rail = NSHostingView(rootView: RailHost(model: model, chrome: self.chrome))
        rail.safeAreaRegions = []
        rail.translatesAutoresizingMaskIntoConstraints = false
        self.paneContainer.translatesAutoresizingMaskIntoConstraints = false
        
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
            let controller = NSHostingController(rootView: AnyView(pane.contentView.padding(.top, Self.topInset).scenePadding()))
            controller.sizingOptions = .preferredContentSize
            self.paneControllers[pane] = controller
            return controller
        }()
        
        if self.currentController !== controller {
            self.currentController?.view.removeFromSuperview()
            self.currentController?.removeFromParent()
            self.addChild(controller)
            controller.view.translatesAutoresizingMaskIntoConstraints = false
            self.paneContainer.addSubview(controller.view)
            NSLayoutConstraint.activate([
                controller.view.leadingAnchor.constraint(equalTo: self.paneContainer.leadingAnchor),
                controller.view.topAnchor.constraint(equalTo: self.paneContainer.topAnchor),
                controller.view.trailingAnchor.constraint(equalTo: self.paneContainer.trailingAnchor),
                controller.view.bottomAnchor.constraint(equalTo: self.paneContainer.bottomAnchor),
            ])
            self.currentController = controller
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
        let contentSize = NSSize(width: SettingsRail.width + size.width, height: max(size.height, 320))
        let frameSize = window.frameRect(forContentRect: NSRect(origin: .zero, size: contentSize)).size
        let frame = NSRect(origin: window.frame.origin, size: frameSize)
            .offsetBy(dx: 0, dy: window.frame.height - frameSize.height)
        window.setFrame(frame, display: true, animate: animates && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }
    
    
    override func viewDidAppear() {
        
        super.viewDidAppear()
        
        self.updateWindowStyle()
        self.show(self.selectedPane, animates: false)
    }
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
