//
//  IconRail.swift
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

/// The strip of square buttons along the leading edge of a window, which choose what the sidebar shows.
final class IconRail: NSView, ChromeColoring {
    
    static let width: CGFloat = 44
    
    private static let cellHeight: CGFloat = 42
    
    
    // MARK: Public Properties
    
    /// Called when the user chooses a pane.
    var perform: ((SidebarPane) -> Void)?
    
    /// The pane the sidebar shows, or `nil` while it’s closed.
    var selectedPane: SidebarPane?  { didSet { self.update() } }
    
    
    // MARK: Private Properties
    
    private let panes: [SidebarPane]
    private let paneCells: [TopBarCell]
    private let settingsCell = TopBarCell()
    
    
    // MARK: Lifecycle
    
    init(panes: [SidebarPane]) {
        
        self.panes = panes
        self.paneCells = panes.map { _ in TopBarCell() }
        
        super.init(frame: .zero)
        
        for (index, (pane, cell)) in zip(panes, self.paneCells).enumerated() {
            cell.symbolName = pane.systemImage
            cell.label = pane.label
            cell.toolTip = pane.label
            cell.tag = index
            cell.target = self
            cell.action = #selector(didChoosePane)
            cell.cell?.setAccessibilityRole(.radioButton)
            self.addSubview(cell)
        }
        
        let settings = String(localized: "Settings", table: "Document", comment: "button that opens the Settings window")
        self.settingsCell.symbolName = "gearshape"
        self.settingsCell.label = settings
        self.settingsCell.toolTip = settings
        self.settingsCell.action = #selector(AppDelegate.showSettingsWindow)
        self.addSubview(self.settingsCell)
        
        self.setAccessibilityElement(true)
        self.setAccessibilityRole(.toolbar)
        self.setAccessibilityLabel(String(localized: "Sidebar", table: "Document", comment: "accessibility label"))
    }
    
    
    @available(*, unavailable)
    required init?(coder: NSCoder) {
        
        fatalError("init(coder:) has not been implemented")
    }
    
    
    // MARK: View Methods
    
    override var isFlipped: Bool  { true }
    
    
    override func layout() {
        
        super.layout()
        
        // leave the line along the inner edge uncovered
        let width = self.bounds.width - 1
        let x: CGFloat = (self.userInterfaceLayoutDirection == .rightToLeft) ? 1 : 0
        for (index, cell) in self.paneCells.enumerated() {
            cell.frame = NSRect(x: x, y: CGFloat(index) * Self.cellHeight, width: width, height: Self.cellHeight)
        }
        self.settingsCell.frame = NSRect(x: x, y: self.bounds.height - Self.cellHeight, width: width, height: Self.cellHeight)
    }
    
    
    override func draw(_ dirtyRect: NSRect) {
        
        let style = self.style
        
        (style?.sidebar ?? .underPageBackgroundColor).setFill()
        self.bounds.fill()
        
        (style?.border ?? .separatorColor).setFill()
        let x = (self.userInterfaceLayoutDirection == .rightToLeft) ? 0 : self.bounds.width - 1
        NSRect(x: x, y: 0, width: 1, height: self.bounds.height).fill()
    }
    
    
    override func viewDidMoveToWindow() {
        
        super.viewDidMoveToWindow()
        
        self.update()
    }
    
    
    // MARK: Public Methods
    
    func updateChromeColors() {
        
        self.update()
    }
    
    
    // MARK: Private Methods
    
    private var style: ChromeStyle? {
        
        (self.window as? DocumentWindow)?.chrome?.style
    }
    
    
    @objc private func didChoosePane(_ sender: NSButton) {
        
        self.perform?(self.panes[sender.tag])
    }
    
    
    /// Applies the selection and the colors to the buttons.
    private func update() {
        
        let style = self.style
        let secondaryText = style?.secondaryText ?? .secondaryLabelColor
        
        for (pane, cell) in zip(self.panes, self.paneCells) {
            cell.isOn = (pane == self.selectedPane)
        }
        for cell in self.paneCells + [self.settingsCell] {
            cell.fillColor = cell.isOn ? (style?.selection ?? .controlAccentColor) : nil
            cell.pressedColor = style?.fill ?? .quaternaryLabelColor
            cell.contentTintColor = cell.isOn ? (style?.onSelection ?? .alternateSelectedControlTextColor) : secondaryText
        }
        
        self.needsDisplay = true
    }
}
