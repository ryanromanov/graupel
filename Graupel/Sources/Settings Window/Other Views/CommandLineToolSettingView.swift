//
//  CommandLineToolSettingView.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2026-10-03.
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
import Defaults

/// The command-line tool row of the General pane (formerly the Integration pane).
struct CommandLineToolSettingView: View {
    
    @State private var commandLineToolStatus: CommandLineToolManager.Status = .none
    @State private var commandLineToolURL: URL?
    
    
    var body: some View {
        
        SettingsRow(Text("Command-line tool", tableName: "IntegrationSettings"),
                    description: Text("With the `graupel` command-line tool, you can launch Graupel and let it open files from the command line.", tableName: "IntegrationSettings"))
        {
            HStack(alignment: .firstTextBaseline) {
                if self.commandLineToolStatus.installed {
                    StatusImage(status: self.commandLineToolStatus.imageStatus)
                        .imageScale(.small)
                        .help(self.commandLineToolStatus.message ?? "")
                }
                Button(.init("Learn More…", table: "IntegrationSettings", comment: "verb; button")) {
                    NSHelpManager.shared.openHelpAnchor("about_command_line_tool", inBook: nil)
                }
            }
        }
        .onAppear {
            let manager = CommandLineToolManager()
            self.commandLineToolStatus = manager.validateSymlink()
            self.commandLineToolURL = manager.linkURL
        }
    }
}


private extension CommandLineToolManager.Status {
    
    var imageStatus: StatusImage.Status {
        
        switch self {
            case .none: .none
            case .validTarget: .available
            case .differentTarget: .partiallyAvailable
            case .invalidTarget: .unavailable
        }
    }
    
    
    var message: String? {
        
        switch self {
            case .none, .validTarget:
                nil
            case .differentTarget:
                String(localized: "CommandLineToolManager.Status.differentTarget.message",
                       defaultValue: "The current `graupel` symbolic link doesn’t target the running Graupel.",
                       table: "IntegrationSettings")
            case .invalidTarget:
                String(localized: "CommandLineToolManager.Status.invalidTarget.message",
                       defaultValue: "The current `graupel` symbolic link may target an invalid path.", table: "IntegrationSettings")
        }
    }
}


// MARK: - Preview

#Preview {
    Grid {
        CommandLineToolSettingView()
    }
    .scenePadding()
}
