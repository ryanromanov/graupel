//
//  SettingsRail.swift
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

import SwiftUI

/// The list of panes at the left edge of the Settings window: plain labels, the selected one on the theme’s selection color.
struct SettingsRail: View {
    
    static let width: Double = 160
    
    let panes: [SettingsPane]
    @Binding var selection: SettingsPane
    let chrome: WindowChrome
    
    
    var body: some View {
        
        let style = self.chrome.style
        
        VStack(spacing: 0) {
            ForEach(self.panes, id: \.self) { pane in
                Button {
                    self.selection = pane
                } label: {
                    Text(pane.label)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .frame(height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(RowStyle(isSelected: pane == self.selection, style: style))
                .accessibilityAddTraits(pane == self.selection ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.top, 44)  // below the window buttons
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .background(style.map { Color(nsColor: $0.sidebar) } ?? Color(nsColor: .underPageBackgroundColor))
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(style.map { Color(nsColor: $0.border) } ?? Color(nsColor: .separatorColor))
                .frame(width: 1)
        }
    }
    
    
    private struct RowStyle: ButtonStyle {
        
        let isSelected: Bool
        let style: ChromeStyle?
        
        
        func makeBody(configuration: Configuration) -> some View {
            
            configuration.label
                .foregroundStyle(self.foreground)
                .background(self.isSelected ? self.selection : .clear, in: RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous))
        }
        
        
        private var foreground: Color {
            
            guard let style else { return self.isSelected ? .primary : .secondary }
            
            return Color(nsColor: self.isSelected ? style.onSelection : style.secondaryText)
        }
        
        
        private var selection: Color {
            
            self.style.map { Color(nsColor: $0.selection) } ?? Color(nsColor: .selectedContentBackgroundColor)
        }
    }
}
