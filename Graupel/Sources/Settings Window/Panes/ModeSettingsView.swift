//
//  ModeSettingsView.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2023-09-13.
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
import Defaults
import SyntaxFormat

struct ModeSettingsView: View {
    
    private var manager: ModeManager = .shared
    
    @State private var syntaxes: [String] = []
    @State private var selection: Mode = .kind(.general)
    @State private var options: ModeOptions = .init()
    
    
    var body: some View {
        
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 16) {
                ModeListView(manager: self.manager, selection: $selection, options: $options, syntaxes: self.syntaxes)
                    .frame(width: 140)
                
                ModeOptionsView(options: $options)
                    .disabled(!self.selection.available(within: self.syntaxes))
                    .onChange(of: self.options) { _, newValue in
                        self.manager.save(setting: newValue, mode: self.selection)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(self.selection.label)
            }
            .fixedSize(horizontal: false, vertical: true)
            
            HStack {
                Spacer()
                HelpLink(anchor: "settings_mode")
            }
        }
        .onAppear {
            self.syntaxes = SyntaxManager.shared.settingNames
        }
        .onChange(of: self.selection, initial: true) { _, newValue in
            self.options = self.manager.setting(for: newValue)
        }
        .frame(width: SettingsPane.width + 28)
    }
}


private struct ModeListView: View {
    
    var manager: ModeManager
    
    @Binding var selection: Mode
    @Binding var options: ModeOptions
    
    var syntaxes: [String]
    @State private var syntaxModes: [Mode] = []
    @State private var error: any Error?
    
    
    var body: some View {
        
        List(selection: $selection) {
            Section(.init("Mode", table: "ModeSettings")) {
                ForEach(Syntax.Kind.allCases, id: \.self) { kind in
                    Text(kind.label)
                        .tag(Mode.kind(kind))
                        .flatRowSelection(self.selection == .kind(kind))
                        .listRowSeparator(.hidden)
                }
            }
            
            if !self.syntaxModes.isEmpty {
                Section(.init("Syntax", table: "ModeSettings")) {
                    ForEach(self.syntaxModes, id: \.self) { mode in
                        let available = mode.available(within: self.syntaxes)
                        HStack {
                            Text(mode.label)
                            if !available {
                                Spacer()
                                Label(.init("Not found", table: "ModeSettings", comment: "accessibility label"), systemImage: "exclamationmark.triangle")
                                    .labelStyle(.iconOnly)
                            }
                        }
                        .tag(mode)
                        .flatRowSelection(self.selection == mode)
                        .foregroundStyle(available ? .primary : .secondary)
                        .lineLimit(1)
                        .help(available ? "" : String(localized: "This syntax does not exist", table: "ModeSettings", comment: "tooltip"))
                        .listRowSeparator(.hidden)
                    }
                }
            }
        }
        .safeAreaBar(edge: .bottom) {
            if #available(macOS 27, *) {
                self.bottomAccessoryView
                    .padding(6)
            } else {
                VStack(spacing: 0) {
                    Divider()
                    self.bottomAccessoryView
                        .padding(6)
                }
            }
        }
        .scrollEdgeEffectStyle(.hard, for: .bottom)
        .flatListFrame()
        .contextMenu(forSelectionType: Mode.self) { selections in
            if let selection = selections.first {
                self.contextMenu(for: selection)
            }
        }
        .onAppear {
            self.syntaxModes = self.manager.syntaxModes
        }
        .alert(error: $error)
        .accessibilityLabel(.init("Mode", table: "ModeSettings"))
    }
    
    
    /// The action buttons to place at the bottom of the list.
    @ContentBuilder private var bottomAccessoryView: some View {
        
        HStack {
            Menu {
                Section(.init("Syntax", table: "ModeSettings")) {
                    ForEach(self.syntaxes, id: \.self) { syntaxName in
                        Button(syntaxName) {
                            do {
                                try self.manager.addSetting(for: syntaxName)
                            } catch {
                                self.error = error
                            }
                            let syntaxModes = self.manager.syntaxModes
                            withAnimation {
                                self.syntaxModes = syntaxModes
                                self.selection = .syntax(syntaxName)
                            }
                        }.disabled(self.syntaxModes.compactMap(\.syntaxName).contains(syntaxName))
                    }
                }
            } label: {
                Label(.init("Action.add.label", defaultValue: "Add"), systemImage: "plus")
            }
            .help(.init("Action.add.tooltip", defaultValue: "Add new item"))
            .menuIndicator(.hidden)
            
            Button {
                self.manager.removeSetting(for: self.selection)
                let syntaxModes = self.manager.syntaxModes
                withAnimation {
                    self.syntaxModes = syntaxModes
                    self.selection = .kind(.general)
                }
            } label: {
                Label(.init("Action.delete.label", defaultValue: "Delete"), systemImage: "minus")
                    .fontWeight(.medium)
                    .frame(width: 16, height: 16)
            }
            .help(.init("Action.delete.tooltip", defaultValue: "Delete selected items"))
            .disabled(self.selection.syntaxName == nil)
            
            Spacer()
        }
        .buttonStyle(.borderless)
        .labelStyle(.iconOnly)
    }
    
    
    /// Builds the context menu for a list item.
    ///
    /// - Parameter mode: The mode represented by the selected row.
    /// - Returns: The context menu content.
    @ContentBuilder private func contextMenu(for mode: Mode) -> some View {
        
        if case .kind(let kind) = mode {
            let defaultOptions = kind.defaultOptions
            
            Button(.init("Action.restore.label", defaultValue: "Restore")) {
                self.manager.save(setting: defaultOptions, mode: mode)
                if self.selection == mode {
                    self.options = defaultOptions
                }
            }
            .disabled(self.manager.setting(for: mode) == defaultOptions)
        }
    }
}


private struct ModeOptionsView: View {
    
    @Binding var options: ModeOptions
    
    
    var body: some View {
        
        VStack(alignment: .leading, spacing: 18) {
            SettingsSection {
                SettingsRow(Text("Font", tableName: "ModeSettings")) {
                    FlatSegmented(.init("Font:", table: "ModeSettings"), selection: $options.fontType,
                                  options: FontType.allCases.map { ($0, Text($0.label)) })
                    .fixedSize()
                }
            }
            
            SettingsSection(Text("Substitution", tableName: "ModeSettings")) {
                SettingsRow(Text("Smart copy/paste", tableName: "ModeSettings", comment: "checkbox; refer to the same expression by Apple"),
                            isOn: $options.smartInsertDelete)
                SettingsRow(Text("Smart quotes", tableName: "ModeSettings", comment: "checkbox; refer to the same expression by Apple"),
                            isOn: $options.automaticQuoteSubstitution)
                SettingsRow(Text("Smart dashes", tableName: "ModeSettings", comment: "checkbox; refer to the same expression by Apple"),
                            isOn: $options.automaticDashSubstitution)
                SettingsRow(Text("Text replacement", tableName: "ModeSettings", comment: "checkbox; refer to the same expression by Apple"),
                            isOn: $options.automaticTextReplacement)
                SettingsRow(Text("Add period with double-space", tableName: "ModeSettings", comment: "checkbox; refer to the same expression by Apple"),
                            isOn: $options.automaticPeriodSubstitution)
                SettingsRow(Text("Automatically insert closing brackets and quotes", tableName: "ModeSettings", comment: "checkbox"),
                            isOn: $options.automaticSymbolBalancing)
            }
            
            SettingsSection(Text("Spelling", tableName: "ModeSettings")) {
                SettingsRow(Text("Check spelling while typing", tableName: "ModeSettings", comment: "checkbox; refer to the same expression by Apple"),
                            isOn: $options.continuousSpellChecking)
                SettingsRow(Text("Check grammar with spelling", tableName: "ModeSettings", comment: "checkbox; refer to the same expression by Apple"),
                            isOn: $options.grammarChecking)
                SettingsRow(Text("Correct spelling automatically", tableName: "ModeSettings", comment: "checkbox; refer to the same expression by Apple"),
                            isOn: $options.automaticSpellingCorrection)
            }
            
            SettingsSection(Text("Completion", tableName: "ModeSettings", comment: "noun, word completion")) {
                SettingsRow(Text("Completion list includes", tableName: "ModeSettings")) {
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(.init("CompletionWordTypes.standard.label", defaultValue: "Standard words", table: "ModeSettings"),
                               isOn: $options.completionWordTypes.bind(.standard))
                        Toggle(.init("CompletionWordTypes.document.label", defaultValue: "Words in document", table: "ModeSettings"),
                               isOn: $options.completionWordTypes.bind(.document))
                        Toggle(.init("CompletionWordTypes.syntax.label", defaultValue: "Words defined in syntax", table: "ModeSettings"),
                               isOn: $options.completionWordTypes.bind(.syntax))
                    }
                    .fixedSize()
                }
                SettingsRow(Text("Suggest completions while typing", tableName: "ModeSettings", comment: "checkbox; refer to the same expression in Script Editor.app"),
                            isOn: $options.automaticCompletion)
                .disabled(self.options.completionWordTypes.isEmpty)
            }
            
            SettingsSection(Text("Indentation", tableName: "ModeSettings")) {
                ModeIndentOptionsView(options: $options.indentOptions)
            }
        }
    }
}


private struct ModeIndentOptionsView: View {
    
    @Binding var options: ModeOptions.IndentOptions?
    
    @AppStorage(.autoExpandTab) private var defaultExpandsTab
    @AppStorage(.tabWidth) private var defaultIndentWidth
    
    
    var body: some View {
        
        SettingsRow(Text("Use custom settings", tableName: "ModeSettings", comment: "verb; checkbox"),
                    description: Text("Otherwise, the settings in Edit are used.", tableName: "ModeSettings"),
                    isOn: self.usesCustomIndentation)
        
        Group {
            SettingsRow(Text("Prefer using", tableName: "EditSettings")) {
                FlatMenu(selection: self.expandsTab, choices: [
                    .item(true, Text("Spaces", tableName: "EditSettings", comment: "noun; menu item; indent style")),
                    .item(false, Text("Tabs", tableName: "EditSettings", comment: "noun; menu item; indent style")),
                ])
            }
            
            SettingsRow(Text("Indent width", tableName: "EditSettings")) {
                HStack(alignment: .firstTextBaseline) {
                    StepperNumberField(value: self.indentWidth, default: self.defaultIndentWidth, in: 1...99)
                    Text("spaces", tableName: "EditSettings", comment: "unit for indentation")
                        .dimmedWhenDisabled()
                }
            }
        }
        .disabled(self.options == nil)
    }
    
    
    /// Whether the mode uses custom indentation settings.
    private var usesCustomIndentation: Binding<Bool> {
        
        Binding(
            get: { self.options != nil },
            set: { self.options = $0 ? .init(expandsTab: self.defaultExpandsTab, width: self.defaultIndentWidth) : nil })
    }
    
    
    /// Whether tabs are expanded in the custom indentation settings.
    private var expandsTab: Binding<Bool> {
        
        Binding(
            get: { self.options?.expandsTab ?? self.defaultExpandsTab },
            set: { self.options?.expandsTab = $0 })
    }
    
    
    /// The custom indentation width.
    private var indentWidth: Binding<Int> {
        
        Binding(
            get: { self.options?.width ?? self.defaultIndentWidth },
            set: { self.options?.width = $0 })
    }
}


private extension Mode {
    
    /// Syntax name for `case .syntax`.
    var syntaxName: String? {
        
        switch self {
            case .kind: nil
            case .syntax(let name): name
        }
    }
    
    
    /// Whether the given mode is available in the current user environment.
    ///
    /// - Parameter syntaxes: The available syntax names.
    /// - Returns: `true` if available.
    func available(within syntaxes: [String]) -> Bool {
        
        switch self {
            case .kind: true
            case .syntax(let name): syntaxes.contains(name)
        }
    }
}


private extension FontType {
    
    var label: LocalizedStringResource {
        
        switch self {
            case .standard:
                .init("FontType.standard.label", defaultValue: "Standard", table: "ModeSettings")
            case .monospaced:
                .init("FontType.monospaced.label", defaultValue: "Monospaced", table: "ModeSettings")
        }
    }
}


// MARK: - Preview

#Preview {
    ModeSettingsView()
        .scenePadding()
}
