//
//  EditSettingsView.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2023-11-29.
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

struct EditSettingsView: View {
    
    @Environment(\.layoutDirection) private var layoutDirection
    
    @AppStorage(.autoExpandTab) private var autoExpandTab
    @AppStorage(.tabWidth) private var tabWidth
    @AppStorage(.detectsIndentStyle) private var detectsIndentStyle
    @AppStorage(.autoIndent) private var autoIndent
    @AppStorage(.indentWithTabKey) private var indentWithTabKey
    
    @AppStorage(.autoTrimsTrailingWhitespace) private var autoTrimsTrailingWhitespace
    @AppStorage(.trimsWhitespaceOnlyLines) private var trimsWhitespaceOnlyLines
    
    @AppStorage(.insertsCommentDelimitersAfterIndent) private var insertsCommentDelimitersAfterIndent
    @AppStorage(.appendsCommentSpacer) private var appendsCommentSpacer
    
    @AppStorage(.autoLinkDetection) private var autoLinkDetection
    @AppStorage(.highlightBraces) private var highlightBraces
    @AppStorage(.highlightSelectionInstance) private var highlightSelectionInstance
    @AppStorage(.selectionInstanceHighlightDelay) private var selectionInstanceHighlightDelay
    
    
    var body: some View {
        
        VStack(alignment: .leading, spacing: 18) {
            SettingsSection(Text("Indentation", tableName: "EditSettings")) {
                SettingsRow(Text("Prefer using", tableName: "EditSettings", comment: "label followed by either \"Spaces\" or \"Tabs\"")) {
                    FlatMenu(selection: $autoExpandTab, choices: [
                        .item(true, Text("Spaces", tableName: "EditSettings", comment: "noun; menu item; indent style")),
                        .item(false, Text("Tabs", tableName: "EditSettings", comment: "noun; menu item; indent style")),
                    ])
                }
                SettingsRow(Text("Indent width", tableName: "EditSettings")) {
                    HStack(alignment: .firstTextBaseline) {
                        StepperNumberField(value: $tabWidth, default: UserDefaults.standard[initial: .tabWidth], in: 1...99)
                        Text("spaces", tableName: "EditSettings", comment: "unit for indentation")
                    }
                }
                SettingsRow(Text("Detect indent style on document opening", tableName: "EditSettings", comment: "verb; checkbox"), isOn: $detectsIndentStyle)
                SettingsRow(Text("Automatically indent while typing", tableName: "EditSettings", comment: "verb; checkbox"), isOn: $autoIndent)
                SettingsRow(Text("Indent selection with Tab key", tableName: "EditSettings", comment: "verb; checkbox"), isOn: $indentWithTabKey)
            }
            
            SettingsSection(Text("Whitespace", tableName: "EditSettings")) {
                SettingsRow(Text("Automatically trim trailing whitespace", tableName: "EditSettings", comment: "verb; checkbox"), isOn: $autoTrimsTrailingWhitespace)
                SettingsRow(Text("Including whitespace-only lines", tableName: "EditSettings", comment: "checkbox; also trim whitespace-only lines"), isOn: $trimsWhitespaceOnlyLines)
                    .disabled(!self.autoTrimsTrailingWhitespace)
            }
            
            SettingsSection(Text("Comment", tableName: "EditSettings")) {
                SettingsRow(Text("Insert comment delimiters after indent", tableName: "EditSettings", comment: "verb; checkbox"), isOn: $insertsCommentDelimitersAfterIndent)
                SettingsRow(Text("Add a space to comment delimiters", tableName: "EditSettings", comment: "verb; checkbox"), isOn: $appendsCommentSpacer)
            }
            
            SettingsSection(Text("Content parse", tableName: "EditSettings")) {
                SettingsRow(Text("Link URLs in document", tableName: "EditSettings", comment: "verb; checkbox"), isOn: $autoLinkDetection)
                SettingsRow(Text("Highlight matching braces", tableName: "EditSettings", comment: "verb; checkbox"), isOn: $highlightBraces)
                SettingsRow(Text("Highlight instances of selected text", tableName: "EditSettings", comment: "verb; checkbox")) {
                    HStack(spacing: 10) {
                        HStack(alignment: .firstTextBaseline) {
                            FlatValueStepper(value: $selectionInstanceHighlightDelay, bounds: 0...10, step: 0.25, format: .number.precision(.fractionLength(2)).numberLocale)
                                .monospacedDigit()
                                .multilineTextAlignment(self.layoutDirection == .rightToLeft ? .leading : .trailing)
                                .accessibilityValue(Duration.seconds(self.selectionInstanceHighlightDelay)
                                    .formatted(.units(allowed: [.seconds], width: .wide, fractionalPart: .show(length: 2))))
                            Text("seconds", tableName: "EditSettings", comment: "init for delay time")
                                .dimmedWhenDisabled()
                                .accessibilityHidden(true)
                        }
                        .disabled(!self.highlightSelectionInstance)
                        SettingsSwitch(isOn: $highlightSelectionInstance)
                    }
                }
            }
            
            HStack {
                Spacer()
                HelpLink(anchor: "settings_edit")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: SettingsPane.width + 28)
    }
}


// MARK: - Preview

#Preview {
    EditSettingsView()
        .scenePadding()
}
