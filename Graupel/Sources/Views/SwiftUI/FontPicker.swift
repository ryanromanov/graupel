//
//  FontPicker.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2024-02-17.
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

import SwiftUI

/// A button that opens the font panel to change the font.
struct FontPicker<Label: View>: View {
    
    private var titleResource: LocalizedStringResource
    @Binding private var font: NSFont
    private var label: Label
    
    @State private var delegate: Delegate?
    
    
    /// Creates a font picker that shows the given view as the button, such as a sample of the font.
    ///
    /// - Parameters:
    ///   - titleResource: The accessibility label of the button.
    ///   - selection: The font to change.
    ///   - label: The view to click.
    init(_ titleResource: LocalizedStringResource, selection: Binding<NSFont>, @ViewBuilder label: () -> Label) {
        
        self.titleResource = titleResource
        self._font = selection
        self.label = label()
    }
    
    
    var body: some View {
        
        Button {
            self.delegate = Delegate { manager in
                self.font = manager.convert(self.font)
            }
            NSFontManager.shared.target = self.delegate
            NSFontPanel.shared.setPanelFont(self.font, isMultiple: false)
            NSFontPanel.shared.orderBack(nil)
        } label: {
            self.label
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(self.titleResource))
        .onDisappear {
            NSFontManager.shared.target = nil
            NSFontManager.shared.fontPanel(false)?.close()
        }
    }
    
    
    private final class Delegate {
        
        var action: (NSFontManager) -> Void
        
        
        init(action: @escaping (NSFontManager) -> Void) {
            
            self.action = action
        }
        
        
        /// The font selection in the font panel did update.
        @objc func changeFont(_ sender: NSFontManager) {
            
            self.action(sender)
        }
        
        
        /// Restricts items to display in the font panel.
        @objc func validModesForFontPanel(_ fontPanel: NSFontPanel) -> NSFontPanel.ModeMask {
            
            [.collection, .face, .size]
        }
    }
}
