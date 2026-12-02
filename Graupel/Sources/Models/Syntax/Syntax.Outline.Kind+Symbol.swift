//
//  Syntax.Outline.Kind+Symbol.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2026-01-27.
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

import SwiftUI
import AppKit
import SyntaxFormat

extension Syntax.Outline.Kind {
    
    /// Returns a SwiftUI view representing the kind as an SF Symbol.
    ///
    /// - Parameters:
    ///   - mode: The symbol rendering mode to apply.
    ///   - style: The window’s colors, or `nil` to use the system colors.
    ///   - color: A color to use instead of the kind’s own, such as on a selected row.
    /// - Returns: A view that renders the symbol.
    func icon(mode: SymbolRenderingMode = .hierarchical, style: ChromeStyle? = nil, color: NSColor? = nil) -> some View {
        
        self.symbol.image
            .symbolRenderingMode(mode)
            .fontWeight(.medium)
            .foregroundStyle(Color(nsColor: color ?? self.color(in: style)))
    }
    
    
    /// Produces an AppKit `NSImage` for the kind symbol.
    ///
    /// - Parameter style: The window’s colors, or `nil` to use the system colors.
    func iconImage(style: ChromeStyle?) -> NSImage {
        
        self.symbol.nsImage(accessibilityDescription: String(localized: self.label))!
            .withSymbolConfiguration(.init(hierarchicalColor: self.color(in: style)))!
    }
    
    
    /// The color for the symbol on a selected row.
    func selectedColor(in style: ChromeStyle) -> NSColor {
        
        // -> A symbol in one piece looks like a hole in a dark theme if it takes the text’s color.
        switch self {
            case .container where style.isDark, .mark where style.isDark: style.deepAccent
            default: style.onSelection
        }
    }
    
    
    /// The color for the symbol.
    func color(in style: ChromeStyle?) -> NSColor {
        
        guard let style else {
            return switch self {
                case .container: .systemBlue
                case .value: .systemGreen
                case .function: .systemOrange
                case .title: .systemTeal
                case .heading: .systemIndigo
                case .mark: .systemRed
                case .separator: .systemGray
            }
        }
        
        return switch self {
            case .container: style.codeColors.types
            case .value: style.codeColors.variables
            case .function: style.codeColors.commands
            case .title: style.codeColors.keywords
            case .heading: style.codeColors.keywords
            case .mark: style.codeColors.attributes
            case .separator: style.secondaryText
        }
    }
}


private extension Syntax.Outline.Kind {
    
    /// The base symbol used to represent the kind.
    var symbol: SymbolResource {
        
        switch self {
            case .container: .system("hexagon.fill")
            case .value: .system("dot.square.fill")
            case .function: .system("f.square.fill")
            case .title: .system("tag.square.fill")
            case .heading(nil): .system("list.bullet.rectangle.fill")
            case .heading(let level?): .system("\(level).square.fill")
            case .mark: .system("flag.fill")
            case .separator: .system("minus")
        }
    }
}


// MARK: -

#Preview {
    VStack(alignment: .leading) {
        ForEach(Syntax.Outline.Kind.allCases, id: \.self) { kind in
            Label {
                Text(kind.label)
            } icon: {
                kind.icon()
            }
        }
    }
    .scenePadding()
}
