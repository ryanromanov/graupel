//
//  ViewSettingsView.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2014-04-18.
//
//  ---------------------------------------------------------------------------
//
//  © 2014-2026 1024jp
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

struct ViewSettingsView: View {
    
    @Environment(\.layoutDirection) private var layoutDirection
    
    @AppStorage(.showLineNumbers) private var showLineNumbers
    @AppStorage(.showInvisibles) private var showInvisibles
    @AppStorage(.showInvisibleNewLine) private var showInvisibleNewLine
    @AppStorage(.showInvisibleTab) private var showInvisibleTab
    @AppStorage(.showInvisibleSpace) private var showInvisibleSpace
    @AppStorage(.showInvisibleWhitespaces) private var showInvisibleWhitespaces
    @AppStorage(.showInvisibleControl) private var showInvisibleControl
    @AppStorage(.showIndentGuides) private var showIndentGuides
    @AppStorage(.showPageGuide) private var showPageGuide
    @AppStorage(.pageGuideColumn) private var pageGuideColumn
    @AppStorage(.highlightCurrentLine) private var highlightCurrentLine
    
    @AppStorage(.wrapLines) private var wrapLines
    @AppStorage(.enablesHangingIndent) private var enablesHangingIndent
    @AppStorage(.hangingIndentWidth) private var hangingIndentWidth
    @AppStorage(.writingDirection) private var writingDirection
    @AppStorage(.overscrollRate) private var overscrollRate
    
    @AppStorage(.showStatusBarLines) private var showStatusBarLines
    @AppStorage(.showStatusBarChars) private var showStatusBarChars
    @AppStorage(.showStatusBarWords) private var showStatusBarWords
    @AppStorage(.showStatusBarLocation) private var showStatusBarLocation
    @AppStorage(.showStatusBarLine) private var showStatusBarLine
    @AppStorage(.showStatusBarColumn) private var showStatusBarColumn
    
    
    var body: some View {
        
        VStack(alignment: .leading, spacing: 18) {
            SettingsSection(Text("Editor", tableName: "WindowSettings")) {
                SettingsRow(Text("Line numbers", tableName: "WindowSettings", comment: "noun; checkbox"), isOn: $showLineNumbers)
                SettingsRow(Text("Indent guides", tableName: "WindowSettings", comment: "noun; checkbox"), isOn: $showIndentGuides)
                SettingsRow(Text("Page guide at column", tableName: "WindowSettings")) {
                    HStack(spacing: 10) {
                        StepperNumberField(value: $pageGuideColumn, default: UserDefaults.standard[initial: .pageGuideColumn], in: 1...999)
                            .disabled(!self.showPageGuide)
                        SettingsSwitch(isOn: $showPageGuide)
                    }
                }
                SettingsRow(Text("Highlight current line", tableName: "WindowSettings"), isOn: $highlightCurrentLine)
            }
            
            SettingsSection(Text("Invisible characters", tableName: "WindowSettings")) {
                SettingsRow(Text("Show invisible characters", tableName: "WindowSettings"), isOn: $showInvisibles)
                SettingsRow(Text("Characters", tableName: "WindowSettings")) {
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                        GridRow {
                            Toggle(.init("Line ending", table: "WindowSettings", comment: "invisible character type"), isOn: $showInvisibleNewLine)
                            Toggle(.init("Tab", table: "WindowSettings", comment: "invisible character type"), isOn: $showInvisibleTab)
                            Toggle(.init("Space", table: "WindowSettings", comment: "invisible character type"), isOn: $showInvisibleSpace)
                        }
                        GridRow {
                            Toggle(.init("Other whitespace", table: "WindowSettings", comment: "invisible character type"), isOn: $showInvisibleWhitespaces)
                            Toggle(.init("Other control characters", table: "WindowSettings", comment: "invisible character type"), isOn: $showInvisibleControl)
                                .gridCellColumns(2)
                        }
                    }
                    .fixedSize()
                }
            }
            
            SettingsSection(Text("Text", tableName: "WindowSettings")) {
                SettingsRow(Text("Wrap lines to editor width", tableName: "WindowSettings", comment: "Refer to the same expression in Script Editor.app"), isOn: $wrapLines)
                SettingsRow(Text("Indent wrapped lines by", tableName: "WindowSettings", comment: "Refer to the same expression in Script Editor.app")) {
                    HStack(spacing: 10) {
                        HStack(alignment: .firstTextBaseline) {
                            StepperNumberField(value: $hangingIndentWidth, default: UserDefaults.standard[initial: .hangingIndentWidth], in: 0...99)
                            Text("spaces", tableName: "WindowSettings", comment: "unit for indentation; Refer to the same expression in Script Editor.app")
                                .dimmedWhenDisabled()
                        }
                        .disabled(!self.enablesHangingIndent)
                        SettingsSwitch(isOn: $enablesHangingIndent)
                    }
                }
                SettingsRow(Text("Writing direction", tableName: "WindowSettings")) {
                    FlatMenu(selection: $writingDirection,
                             choices: WritingDirection.allCases.map { .item($0, Text($0.label)) })
                }
                SettingsRow(Text("Overscroll", tableName: "WindowSettings"), description: Text("How far you can scroll past the last line.", tableName: "WindowSettings")) {
                    FlatValueStepper(value: $overscrollRate, bounds: 0...1, step: 0.1, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit()
                        .multilineTextAlignment(self.layoutDirection == .rightToLeft ? .leading : .trailing)
                }
            }
            
            SettingsSection(Text("Status bar", tableName: "WindowSettings")) {
                SettingsRow(Text("Show", tableName: "WindowSettings")) {
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                        GridRow {
                            Toggle(.init("Line count", table: "WindowSettings"), isOn: $showStatusBarLines)
                            Toggle(.init("Character count", table: "WindowSettings"), isOn: $showStatusBarChars)
                            Toggle(.init("Word count", table: "WindowSettings"), isOn: $showStatusBarWords)
                        }
                        GridRow {
                            Toggle(.init("Location", table: "WindowSettings"), isOn: $showStatusBarLocation)
                            Toggle(.init("Current line", table: "WindowSettings"), isOn: $showStatusBarLine)
                            Toggle(.init("Current column", table: "WindowSettings"), isOn: $showStatusBarColumn)
                        }
                    }
                    .fixedSize()
                }
            }
            
            HStack {
                Spacer()
                HelpLink(anchor: "settings_view")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: SettingsPane.width + 28)
    }
}


private extension WritingDirection {
    
    var label: LocalizedStringResource {
        
        switch self {
            case .leftToRight:
                .init("WritingDirection.leftToRight.label",
                      defaultValue: "Left to right",
                      table: "WindowSettings",
                      comment: "writing direction option")
            case .rightToLeft:
                .init("WritingDirection.rightToLeft.label",
                      defaultValue: "Right to left",
                      table: "WindowSettings",
                      comment: "writing direction option")
            case .vertical:
                .init("WritingDirection.vertical.label",
                      defaultValue: "Vertical",
                      table: "WindowSettings",
                      comment: "writing direction option")
        }
    }
}


// MARK: - Preview

#Preview {
    ViewSettingsView()
        .scenePadding()
}
