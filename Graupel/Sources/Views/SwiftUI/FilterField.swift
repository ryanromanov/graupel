//
//  FilterField.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2022-02-03.
//
//  ---------------------------------------------------------------------------
//
//  © 2022-2026 1024jp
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

import SwiftUI
import AppKit

struct FilterField: NSViewRepresentable {
    
    typealias NSViewType = NSSearchField
    
    @Binding private var text: String
    
    private var autosaveName: String?
    
    
    init(text: Binding<String>) {
        
        self._text = text
    }
    
    
    func makeNSView(context: Context) -> NSSearchField {
        
        let searchField = FilterSearchField()
        searchField.target = context.coordinator
        searchField.action = #selector(Coordinator.didChangeSearchString)
        searchField.recentsAutosaveName = self.autosaveName
        
        return searchField
    }
    
    
    func updateNSView(_ nsView: NSSearchField, context: Context) {
        
        if nsView.stringValue != self.text {
            nsView.stringValue = self.text
        }
    }
    
    
    func makeCoordinator() -> Coordinator {
        
        Coordinator(text: $text)
    }
    
    
    /// The name under which the search field automatically archives the list of recent search strings.
    ///
    /// - Parameter autosaveName: The unique name for saving recent search strings.
    func autosaveName(_ autosaveName: String?) -> Self {
        
        var view = self
        view.autosaveName = autosaveName
        return view
    }
    
    
    final class Coordinator: NSObject {
        
        @Binding private var text: String
        
        
        init(text: Binding<String>) {
            
            self._text = text
        }
        
        
        @MainActor @objc func didChangeSearchString(_ sender: NSSearchField) {
            
            self.text = sender.stringValue
        }
    }
}


/// A search field with rounded corners and a solid fill.
class FlatSearchField: NSSearchField {
    
    override static var cellClass: AnyClass? {
        
        get { FlatSearchFieldCell.self }
        set { super.cellClass = newValue }
    }
    
    
    // MARK: Lifecycle
    
    override init(frame frameRect: NSRect) {
        
        super.init(frame: frameRect)
        
        // a flat field, filled in `draw(_:)`
        self.isBezeled = false
        self.isBordered = false
        self.drawsBackground = false
        self.focusRingType = .none
    }
    
    
    required init?(coder: NSCoder) {
        
        super.init(coder: coder)
    }
    
    
    // MARK: Text Field Methods
    
    override var intrinsicContentSize: NSSize {
        
        NSSize(width: super.intrinsicContentSize.width, height: 24)
    }
    
    
    // center the icon and text, which a field without a bezel doesn't
    override var searchButtonBounds: NSRect {
        
        self.centered(super.searchButtonBounds, height: super.searchButtonBounds.height)
    }
    
    
    override var searchTextBounds: NSRect {
        
        self.centered(super.searchTextBounds, height: self.cell?.cellSize.height ?? super.searchTextBounds.height)
    }
    
    
    override var cancelButtonBounds: NSRect {
        
        self.centered(super.cancelButtonBounds, height: super.cancelButtonBounds.height)
    }
    
    
    // vibrancy would brighten the fill in the inspector
    override var allowsVibrancy: Bool  { false }
    
    
    override func draw(_ dirtyRect: NSRect) {
        
        ((self.window as? DocumentWindow)?.chrome?.style?.fill ?? .quaternarySystemFill).setFill()
        let radius = ChromeStyle.Radius.control
        NSBezierPath(roundedRect: self.bounds, xRadius: radius, yRadius: radius).fill()
        
        super.draw(dirtyRect)
    }
    
    
    // MARK: Private Methods
    
    /// Returns a rectangle moved to the vertical center of the field.
    private func centered(_ rect: NSRect, height: CGFloat) -> NSRect {
        
        let height = min(height, self.bounds.height)
        
        return NSRect(x: rect.minX, y: ((self.bounds.height - height) / 2).rounded(), width: rect.width, height: height)
    }
}


/// Keeps the text being typed where the field shows it.
///
/// Without a bezel, the field editor would cover the whole field, over the search button.
private final class FlatSearchFieldCell: NSSearchFieldCell {
    
    override func edit(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText, delegate: Any?, event: NSEvent?) {
        
        super.edit(withFrame: self.textFrame(in: controlView) ?? rect, in: controlView, editor: textObj, delegate: delegate, event: event)
    }
    
    
    override func select(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText, delegate: Any?, start selStart: Int, length selLength: Int) {
        
        super.select(withFrame: self.textFrame(in: controlView) ?? rect, in: controlView, editor: textObj, delegate: delegate, start: selStart, length: selLength)
    }
    
    
    private func textFrame(in controlView: NSView) -> NSRect? {
        
        (controlView as? NSSearchField)?.searchTextBounds
    }
}


class FilterSearchField: FlatSearchField {
    
    // MARK: Lifecycle
    
    required init() {
        
        super.init(frame: .zero)
        
        self.sendsSearchStringImmediately = true
        
        if let searchButtonCell {
            searchButtonCell.image = NSImage(systemSymbolName: "line.3.horizontal.decrease.circle", accessibilityDescription: nil)
            // -> Filled, in the same color as the outlined one, while there's a filter.
            searchButtonCell.alternateImage = NSImage(systemSymbolName: "line.3.horizontal.decrease.circle.fill", accessibilityDescription: nil)
            searchButtonCell.setAccessibilityLabel(String(localized: "FilterField.recentMenu.label", defaultValue: "Recent Filters"))
        }
        
        self.placeholderString = String(localized: "FilterField.placeholder", defaultValue: "Filter")
    }
    
    
    @available(*, unavailable)
    required init?(coder: NSCoder) {
        
        fatalError("init(coder:) has not been implemented")
    }
    
    
    // MARK: Text Field Methods
    
    override var recentsAutosaveName: NSSearchField.RecentsAutosaveName? {
        
        didSet {
            self.invalidateSearchMenu()
        }
    }
    
    
    override var stringValue: String {
        
        didSet {
            self.invalidateHighlight()
        }
    }
    
    
    override func textDidChange(_ notification: Notification) {
        
        super.textDidChange(notification)
        
        self.invalidateHighlight()
    }
    
    
    // MARK: Private Methods
    
    /// Updates the visual highlight state of the search button.
    private func invalidateHighlight() {
        
        self.searchButtonCell?.isHighlighted = !self.stringValue.isEmpty
    }
    
    
    /// Sets up the search menu.
    private func invalidateSearchMenu() {
        
        let searchMenu = NSMenu(title: String(localized: "FilterField.recentMenu.label", defaultValue: "Recent Filters",
                                              comment: "noun; menu item header; Refer to the localization for “Recent Searches” by Apple"))
        searchMenu.addItem(withTitle: String(localized: "FilterField.recentMenu.label", defaultValue: "Recent Filters"), action: nil, keyEquivalent: "")
            .tag = NSSearchField.recentsTitleMenuItemTag
        searchMenu.addItem(withTitle: "", action: nil, keyEquivalent: "")
            .tag = NSSearchField.recentsMenuItemTag
        searchMenu.addItem(.separator())
        searchMenu.addItem(withTitle: String(localized: "FilterField.recentMenu.clear.label", defaultValue: "Clear Recent Filters",
                                             comment: "verb; menu item; Refer to the localization for “Clear Recent Searches” by Apple"),
                           action: nil, keyEquivalent: "")
            .tag = NSSearchField.clearRecentsMenuItemTag
        searchMenu.addItem(withTitle: String(localized: "FilterField.recentMenu.noItem.label", defaultValue: "No Recent Filters",
                                             comment: "verb; menu item; Refer to the localization for “No Recent Searches” by Apple"),
                           action: nil, keyEquivalent: "")
            .tag = NSSearchField.noRecentsMenuItemTag
        
        self.searchMenuTemplate = searchMenu
    }
}


private extension NSSearchField {
    
    /// The button cell used to display the search button image.
    var searchButtonCell: NSButtonCell? {
        
        (self.cell as? NSSearchFieldCell)?.searchButtonCell
    }
}


// MARK: - Preview

#Preview {
    @Previewable @State var text = ""
    
    FilterField(text: $text)
        .autosaveName("FilterField Preview")
        .frame(width: 160)
        .scenePadding()
}
