//
//  Task+Wait.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2026-10-12.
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

extension Task where Success == Never, Failure == Never {
    
    /// Waits until the given condition is satisfied.
    ///
    /// The timeout is counted in checks, not clock time, so time in which other work holds the main actor
    /// doesn't use it up. Tests run in parallel, and a busy machine can hold it for longer than the timeout.
    ///
    /// - Parameters:
    ///   - timeout: The time to wait while the main actor is free.
    ///   - interval: The interval between condition checks.
    ///   - condition: The condition to evaluate on the main actor.
    /// - Returns: `true` if the condition was satisfied; otherwise, `false`.
    @MainActor static func waitFor(timeout: Duration = .seconds(10), interval: Duration = .milliseconds(20), _ condition: () -> Bool) async -> Bool {
        
        for _ in 0..<Int(timeout / interval) {
            if condition() { return true }
            try? await Task.sleep(for: interval)
        }
        
        return condition()
    }
}
