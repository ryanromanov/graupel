//
//  View+FlatListSelection.swift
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

import SwiftUI
import AppKit

extension View {
    
    /// Lets the rows of a list mark the selection themselves, as square blocks from edge to edge.
    ///
    /// Apply to a `List`, and `flatListRow(isSelected:style:)` to its rows.
    /// Without a chrome style, the list keeps the system selection.
    ///
    /// - Parameter style: The window’s colors.
    func flatListSelection(style: ChromeStyle?) -> some View {
        
        self.listStyle(.plain)
            .background(SelectionHighlightSwitch(isHidden: style != nil))
    }
    
    
    /// Draws a list row in the window’s colors, filled while it’s selected.
    ///
    /// - Parameters:
    ///   - isSelected: Whether the row is selected.
    ///   - style: The window’s colors.
    @ContentBuilder func flatListRow(isSelected: Bool, style: ChromeStyle?) -> some View {
        
        if let style {
            self.foregroundStyle(Color(nsColor: isSelected ? style.onSelection : style.text),
                                 Color(nsColor: isSelected ? style.onSelection : style.secondaryText))
                .listRowBackground(Color(nsColor: isSelected ? style.selection : .clear))
        } else {
            self
        }
    }
}


/// Turns off the selection highlight of the table behind a list.
private struct SelectionHighlightSwitch: NSViewRepresentable {
    
    var isHidden: Bool
    
    
    func makeNSView(context: Context) -> SwitchView {
        
        SwitchView()
    }
    
    
    func updateNSView(_ nsView: SwitchView, context: Context) {
        
        nsView.isHighlightHidden = self.isHidden
    }
    
    
    final class SwitchView: NSView {
        
        var isHighlightHidden = false  { didSet { self.apply() } }
        
        
        override func viewDidMoveToWindow() {
            
            super.viewDidMoveToWindow()
            
            self.apply()
        }
        
        
        override func layout() {
            
            super.layout()
            
            self.apply()
        }
        
        
        /// Finds the nearest table and sets how it draws the selection.
        private func apply() {
            
            // -> The list may make its table after this view.
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                
                let table = sequence(first: self as NSView, next: \.superview).lazy
                    .compactMap(\.firstTableView)
                    .first
                table?.selectionHighlightStyle = self.isHighlightHidden ? .none : .regular
            }
        }
    }
}


private extension NSView {
    
    var firstTableView: NSTableView? {
        
        self as? NSTableView ?? self.subviews.lazy.compactMap(\.firstTableView).first
    }
}
