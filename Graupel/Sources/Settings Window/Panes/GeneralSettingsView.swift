//
//  GeneralSettingsView.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2023-01-25.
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

struct GeneralSettingsView: View {
    
    @AppStorage(.quitAlwaysKeepsWindows) private var quitAlwaysKeepsWindows: Bool
    @AppStorage(.noDocumentOnLaunchOption) private var noDocumentOnLaunchOption: NoDocumentOnLaunchOption
    @AppStorage(.enablesAutosaveInPlace) private var enablesAutosaveInPlace: Bool
    @AppStorage(.documentConflictOption) private var documentConflictOption: DocumentConflictOption
    
    @State private var initialEnablesAutosaveInPlace: Bool = false
    
    @State private var isAutosaveChangeConfirmationPresented = false
    @State private var suppressesQuitAlwaysKeepsWindowsChangeConfirmation = false
    @State private var isQuitAlwaysKeepsWindowsChangeConfirmationPresented = false
    @State private var isSettingsExporterPresented = false
    @State private var isWarningsSettingPresented = false
    
    
    // MARK: View
    
    var body: some View {
        
        VStack(alignment: .leading, spacing: 18) {
            SettingsSection(Text("Startup", tableName: "GeneralSettings")) {
                SettingsRow(Text("Reopen windows from last session", tableName: "GeneralSettings", comment: "verb; checkbox"), isOn: $quitAlwaysKeepsWindows)
                    .onChange(of: self.quitAlwaysKeepsWindows) {
                        guard !self.suppressesQuitAlwaysKeepsWindowsChangeConfirmation else { return }
                        
                        self.isQuitAlwaysKeepsWindowsChangeConfirmationPresented = true
                        self.suppressesQuitAlwaysKeepsWindowsChangeConfirmation = true
                    }
                    .confirmationDialog(.init("NextSessionApplicationConfirmation.title", defaultValue: "The change will be applied first on the next launch.", table: "GeneralSettings"), isPresented: $isQuitAlwaysKeepsWindowsChangeConfirmationPresented) {
                    } message: {
                        Text(.init("NextSessionApplicationConfirmation.nextAfterNext.message", defaultValue: "The app’s behavior will change from the next launch after that one.", table: "GeneralSettings"))
                    }
                
                SettingsRow(Text("When nothing else is open", tableName: "GeneralSettings")) {
                    FlatMenu(selection: $noDocumentOnLaunchOption,
                             choices: NoDocumentOnLaunchOption.allCases.map { .item($0, Text($0.label)) })
                }
            }
            
            SettingsSection(Text("Saving", tableName: "GeneralSettings")) {
                SettingsRow(Text("Enable Auto Save with Versions", tableName: "GeneralSettings", comment: "verb; checkbox"),
                            description: Text("A system feature that automatically overwrites your files while editing. Even if turned off, Graupel still keeps a backup in case it unexpectedly quits.", tableName: "GeneralSettings"),
                            isOn: $enablesAutosaveInPlace)
                .onChange(of: self.enablesAutosaveInPlace) { _, newValue in
                    if newValue != self.initialEnablesAutosaveInPlace {
                        self.isAutosaveChangeConfirmationPresented = true
                    }
                }
                .onAppear {
                    self.initialEnablesAutosaveInPlace = self.enablesAutosaveInPlace
                }
                .confirmationDialog(.init("NextSessionApplicationConfirmation.title", defaultValue: "The change will be applied first on the next launch.", table: "GeneralSettings"), isPresented: $isAutosaveChangeConfirmationPresented) {
                    Button(.init("Restart Now", table: "GeneralSettings", comment: "verb; button")) {
                        (NSApp.delegate as? AppDelegate)?.needsRelaunch = true
                        NSApp.terminate(self)
                    }
                    Button(.init("Later", table: "GeneralSettings", comment: "button")) {
                        // do nothing
                    }
                    Button(role: .cancel) {
                        self.enablesAutosaveInPlace.toggle()
                    }
                } message: {
                    Text(.init("NextSessionApplicationConfirmation.message", defaultValue: "Do you want to restart Graupel now?", table: "GeneralSettings"))
                }
                
                SettingsRow(Text("When another app changes the file", tableName: "GeneralSettings")) {
                    FlatMenu(selection: $documentConflictOption,
                             choices: DocumentConflictOption.allCases.map { .item($0, Text($0.label)) })
                }
            }
            
            WindowSettingView()
            
            UpdatesSettingView()
            
            SettingsSection {
                SettingsRow(Text("Settings", tableName: "GeneralSettings")) {
                    HStack {
                        Button(.init("Action.export.ellipsis.label", defaultValue: "Export…")) {
                            self.isSettingsExporterPresented.toggle()
                        }
                        SettingsImportMenu()
                    }
                }
                .sheet(isPresented: $isSettingsExporterPresented) {
                    ExportSettingsView(includedTypes: PortableSettingsDocument.exportableSettings)
                        .scenePadding()
                        .frame(width: 420)
                        .presentationSizing(.fitted)
                        .themedSheet()
                }
                
                SettingsRow(Text("Dialog warnings", tableName: "GeneralSettings")) {
                    Button(.init("Manage Warnings…", table: "GeneralSettings", comment: "verb; button")) {
                        self.isWarningsSettingPresented.toggle()
                    }
                }
                .sheet(isPresented: $isWarningsSettingPresented) {
                    WarningsSettingView()
                        .scenePadding()
                        .themedSheet()
                }
                
                CommandLineToolSettingView()
            }
            
            HStack {
                Spacer()
                HelpLink(anchor: "settings_general")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: SettingsPane.width + 28)  // the width of the other panes with their card
    }
}


private struct SettingsImportMenu: View {
    
    @State private var importingSettings: PortableSettingsDocument?
    @State private var error: any Error?
    
    @State private var isImporterPresented = false
    
    
    var body: some View {
        
        Button(.init("Action.import.ellipsis.label", defaultValue: "Import…")) {
            self.isImporterPresented.toggle()
        }
        .fileImporter(isPresented: $isImporterPresented, allowedContentTypes: [.cotSettings]) { result in
            switch result {
                case .success(let url):
                    let accessing = url.startAccessingSecurityScopedResource()
                    defer {
                        if accessing { url.stopAccessingSecurityScopedResource() }
                    }
                    
                    do {
                        self.importingSettings = try PortableSettingsDocument(contentsOf: url)
                    } catch {
                        self.error = error
                    }
                case .failure(let error):
                    self.error = error
            }
        }
        .fileDialogMessage(.init("Choose a Graupel settings archive to import.", table: "SettingsPorting"))
        .fileDialogConfirmationLabel(.init("Action.import.label", defaultValue: "Import"))
        .sheet(item: $importingSettings) { document in
            ImportSettingsView(document: document)
                .scenePadding()
                .frame(width: 420)
                .presentationSizing(.fitted)
                .themedSheet()
        }
        .alert(error: $error)
    }
}


private struct UpdatesSettingView: View {
    
    @ObservedObject private var updater = SoftwareUpdater.shared
    
    
    var body: some View {
        
        SettingsSection(Text("Updates", tableName: "GeneralSettings")) {
            SettingsRow(Text(String(localized: "Look for new versions automatically", table: "GeneralSettings", comment: "checkbox")), isOn: $updater.checksAutomatically)
            SettingsRow(Text(String(localized: "Download and install them without asking", table: "GeneralSettings", comment: "checkbox; them refers to new versions of the app")), isOn: $updater.installsAutomatically)
                .disabled(!self.updater.checksAutomatically)
        }
    }
}


/// Where files open and how big new windows are.
private struct WindowSettingView: View {
    
    @Environment(\.layoutDirection) private var layoutDirection
    
    @AppStorage(.opensFilesInNewWindows) private var opensFilesInNewWindows
    @AppStorage(.windowWidth) private var windowWidth
    @AppStorage(.windowHeight) private var windowHeight
    
    
    var body: some View {
        
        SettingsSection(Text("Windows", tableName: "WindowSettings")) {
            SettingsRow(Text("Open files in", tableName: "WindowSettings")) {
                FlatMenu(selection: $opensFilesInNewWindows, choices: [
                    .item(false, Text("Tabs", tableName: "WindowSettings", comment: "menu item; where files open")),
                    .item(true, Text("New windows", tableName: "WindowSettings", comment: "menu item; where files open")),
                ])
            }
            
            SettingsRow(Text("New window size", tableName: "WindowSettings"), description: Text("Leave empty to use the size of the last window.", tableName: "WindowSettings")) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    self.field($windowWidth, label: Text("Width", tableName: "WindowSettings"))
                    Text(verbatim: "×").foregroundStyle(.secondary).accessibilityHidden(true)
                    self.field($windowHeight, label: Text("Height", tableName: "WindowSettings"))
                    Text("px", tableName: "WindowSettings", comment: "length unit following an input field")
                        .accessibilityLabel(.init("pixels", table: "WindowSettings", comment: "accessibility label for “px”"))
                }
            }
        }
    }
    
    
    private func field(_ value: Binding<Double?>, label: Text) -> some View {
        
        TextField(value: value, format: .number, prompt: Text("Auto", tableName: "WindowSettings", comment: "placeholder for window size field"), label: { label })
            .labelsHidden()
            .monospacedDigit()
            .multilineTextAlignment(self.layoutDirection == .rightToLeft ? .leading : .trailing)
            .flatTextField()
            .frame(width: 64)
    }
}


private struct WarningsSettingView: View {
    
    @Environment(\.dismiss) private var dismiss
    
    @AppStorage(.suppressesInconsistentLineEndingAlert) private var suppressesInconsistentLineEndingAlert: Bool
    
    
    var body: some View {
        
        VStack {
            Form {
                Text("Suppress the following warnings:", tableName: "GeneralSettings")
                Toggle(.init("Inconsistent line endings", table: "GeneralSettings", comment: "checkbox"), isOn: $suppressesInconsistentLineEndingAlert)
            }
            
            HStack {
                HelpLink(anchor: "howto_manage_warnings")
                Spacer()
                Button(.done) {
                    self.dismiss()
                }.keyboardShortcut(.defaultAction)
            }.padding(.top)
        }
        .fixedSize()
    }
}


private extension NoDocumentOnLaunchOption {
    
    var label: LocalizedStringResource {
        
        switch self {
            case .untitledDocument:
                .init("NoDocumentOnLaunchOption.untitledDocument.label",
                      defaultValue: "Create New Document",
                      table: "GeneralSettings",
                      comment: "verb; menu item")
            case .openPanel:
                .init("NoDocumentOnLaunchOption.openPanel.label",
                      defaultValue: "Show Open Dialog",
                      table: "GeneralSettings",
                      comment: "verb; menu item")
            case .none:
                .init("NoDocumentOnLaunchOption.none.label",
                      defaultValue: "Do Nothing",
                      table: "GeneralSettings",
                      comment: "verb; menu item")
        }
    }
}


private extension DocumentConflictOption {
    
    var label: LocalizedStringResource {
        
        switch self {
            case .ignore:
                .init("DocumentConflictOption.ignore.label",
                      defaultValue: "Keep Graupel’s version",
                      table: "GeneralSettings",
                      comment: "verb; button; version refers to the document’s contents")
            case .notify:
                .init("DocumentConflictOption.notify.label",
                      defaultValue: "Ask how to resolve",
                      table: "GeneralSettings",
                      comment: "verb; button")
            case .revert:
                .init("DocumentConflictOption.revert.label",
                      defaultValue: "Update to modified version",
                      table: "GeneralSettings",
                      comment: "verb; button; version refers to the document’s contents")
        }
    }
}


// MARK: - Preview

#Preview {
    GeneralSettingsView()
        .scenePadding()
}

#Preview("Warnings Setting") {
    WarningsSettingView()
        .scenePadding()
}
