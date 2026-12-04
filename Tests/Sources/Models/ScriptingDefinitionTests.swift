//
//  ScriptingDefinitionTests.swift
//  Tests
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

import Foundation
import Testing
@testable import Graupel

struct ScriptingDefinitionTests {
    
    /// Every class the scripting dictionary names must exist in the app, or its commands and properties silently fail.
    @Test func classesExist() throws {
        
        let url = try #require(Bundle(for: TextDocument.self).url(forResource: "Graupel", withExtension: "sdef"))
        let sdef = try String(contentsOf: url, encoding: .utf8)
        let names = sdef.matches(of: /<cocoa class="([^"]+)"/).map { String($0.output.1) }
        
        #expect(names.contains("Graupel.TextDocument"))
        for name in names {
            #expect(NSClassFromString(name) != nil, "\(name) is not a class")
        }
    }
}
