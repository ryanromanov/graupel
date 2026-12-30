//
//  DiagnosticIcon.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by ryanromanov on 2026-12-30.
//
//  ---------------------------------------------------------------------------
//
//  © 2026 CotEditor Project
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

/// The icon telling how serious a diagnostic is.
struct DiagnosticIcon: View {
    
    var severity: LanguageServerDiagnostic.Severity
    
    
    var body: some View {
        
        Image(systemName: self.symbolName)
            .foregroundStyle(self.color)
    }
    
    
    private var symbolName: String {
        
        switch self.severity {
            case .error: "xmark.octagon.fill"
            case .warning: "exclamationmark.triangle.fill"
            case .information: "info.circle.fill"
            case .hint: "lightbulb.fill"
        }
    }
    
    
    private var color: Color {
        
        switch self.severity {
            case .error: .red
            case .warning: .orange
            case .information: .blue
            case .hint: .secondary
        }
    }
}
