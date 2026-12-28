//
//  UnixScriptTests.swift
//  Tests
//
//  CotEditor
//  https://coteditor.com
//
//  Created by ryanromanov on 2026-12-28.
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

import Foundation
import Testing
@testable import Graupel

struct UnixScriptTests {
    
    @Test(.timeLimit(.minutes(1))) func failingScriptReportsItsMessage() async throws {
        
        let error = try #require(await Self.error(running: "echo 'line 3: x is not declared' >&2; exit 1"))
        
        #expect(error is ScriptError)
        #expect(error.localizedDescription == "line 3: x is not declared\n")
    }
    
    
    @Test(.timeLimit(.minutes(1))) func succeedingScriptReportsItsMessage() async throws {
        
        let error = try #require(await Self.error(running: "echo 'no errors' >&2"))
        
        #expect(error is ScriptError)
        #expect(error.localizedDescription == "no errors\n")
    }
    
    
    @Test(.timeLimit(.minutes(1))) func failingScriptWithoutMessageReportsFailure() async throws {
        
        let error = try #require(await Self.error(running: "echo >&2; exit 1"))
        
        #expect(!(error is ScriptError))
    }
    
    
    @Test(.timeLimit(.minutes(1))) func quietScriptReportsNothing() async throws {
        
        #expect(try await Self.error(running: "exit 0") == nil)
    }
    
    
    // MARK: Private Methods
    
    /// Runs a shell script and returns the error that it's reported with.
    private static func error(running body: String) async throws -> (any Error)? {
        
        let url = URL.temporaryDirectory.appending(path: "UnixScriptTests-\(UUID().uuidString).sh")
        try "#!/bin/sh\n\(body)\n".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        
        do {
            try await UnixScript(url: url, name: "Test", shortcut: nil).run()
            return nil
        } catch {
            return error
        }
    }
}
