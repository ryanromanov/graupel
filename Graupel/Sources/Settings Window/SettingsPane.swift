//
//  SettingsPane.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2023-01-23.
//
//  ---------------------------------------------------------------------------
//
//  © 2023-2026 1024jp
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

enum SettingsPane: String, CaseIterable {
    
    case general
    case appearance
    case view  // Graupel: was window
    case edit
    case mode
    case format
    case snippets
    case shortcuts
    case languageServers  // Graupel
    
    
    static let width: Double = 580
    
    
    /// The localized label.
    var label: String {
        
        switch self {
            case .general:
                String(localized: "SettingsPane.general.label",
                       defaultValue: "General",
                       table: "Settings")
            case .appearance:
                String(localized: "SettingsPane.appearance.label",
                       defaultValue: "Appearance",
                       table: "Settings")
            case .view:
                String(localized: "SettingsPane.view.label",
                       defaultValue: "View",
                       table: "Settings")
            case .edit:
                String(localized: "SettingsPane.edit.label",
                       defaultValue: "Edit",
                       table: "Settings")
            case .mode:
                String(localized: "SettingsPane.mode.label",
                       defaultValue: "Mode",
                       table: "Settings")
            case .format:
                String(localized: "SettingsPane.format.label",
                       defaultValue: "Format",
                       table: "Settings")
            case .snippets:
                String(localized: "SettingsPane.snippets.label",
                       defaultValue: "Snippets",
                       table: "Settings")
            case .shortcuts:
                String(localized: "SettingsPane.shortcuts.label",
                       defaultValue: "Shortcuts",
                       table: "Settings")
            case .languageServers:
                String(localized: "SettingsPane.languageServers.label",
                       defaultValue: "Language Servers",
                       table: "Settings")
        }
    }
    
    
    /// Whether the pane has a table that takes the room when the window is made taller than the pane.
    ///
    /// Other panes can be made shorter, and then scroll, but not taller than their content.
    var hasFlexibleHeight: Bool {
        
        switch self {
            case .format, .snippets, .shortcuts: true
            default: false
        }
    }
    
    
    /// The content view.
    @MainActor var contentView: any View {
        
        // the panes draw their own outlined cards
        AnyView(self.paneView).flatControls().themeTinted()
    }
    
    
    @MainActor private var paneView: any View {
        
        switch self {
            case .general: GeneralSettingsView()
            case .appearance: AppearanceSettingsView()
            case .view: ViewSettingsView()
            case .edit: EditSettingsView()
            case .mode: ModeSettingsView()
            case .format: FormatSettingsView()
            case .snippets: SnippetsSettingsView()
            case .shortcuts: ShortcutsSettingsView()
            case .languageServers: LanguageServerSettingsView()
        }
    }
}
