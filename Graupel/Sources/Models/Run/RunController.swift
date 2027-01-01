//
//  RunController.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by ryanromanov on 2026-11-08.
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

/// The runs of a document window: one for each file, each in its own tab of the Run panel.
///
/// Running a file again replaces its run, stopping the old one first; runs of different files go on side by side.
@MainActor @Observable final class RunController {
    
    /// The runs, in the order of their tabs.
    private(set) var sessions: [RunSession] = []
    
    /// A message to show in place of output, such as why nothing could run.
    private(set) var notice: String?
    
    /// The run the Run panel shows.
    var currentSession: RunSession?  { self.selection ?? self.sessions.last }
    
    var isRunning: Bool  { self.currentSession?.isRunning == true }
    
    /// The run of the tab the user chose.
    private var selection: RunSession?
    
    /// Counts the run requests for each file, so that only the latest of several overlapping ones starts a program.
    @ObservationIgnored private var requestCounts: [URL: Int] = [:]
    
    
    /// The run of a file, if it has one.
    func session(for fileURL: URL) -> RunSession? {
        
        self.sessions.first { $0.fileURL == fileURL }
    }
    
    
    /// Runs a saved file, after stopping its current run.
    ///
    /// - Parameters:
    ///   - fileURL: The file to run.
    ///   - command: The command that runs it.
    func run(fileURL: URL, command: RunCommand) async {
        
        // Command-R pressed twice quickly asks twice; the newer request wins
        let request = self.requestCounts[fileURL, default: 0] + 1
        self.requestCounts[fileURL] = request
        
        if let session = self.session(for: fileURL), session.isRunning {
            session.stop()
            await session.waitUntilEnded()
        }
        
        let searchPath = await ShellSearchPath.directories()
        let pictureSnapshot = await Task.detached { RunPictureSnapshot(directoryURL: fileURL.deletingLastPathComponent()) }.value
        
        guard request == self.requestCounts[fileURL] else { return }
        
        guard let executableURL = command.executableURL(searchPath: searchPath) else {
            self.notice = String(localized: "Graupel can’t find “\(command.name)”. Install it, or set the command to run this language in Settings > Language Servers.", table: "Run")
            return
        }
        
        let session = RunSession(fileURL: fileURL,
                                 executableURL: executableURL,
                                 arguments: command.arguments(fileURL: fileURL),
                                 commandLine: command.commandLine + " " + fileURL.lastPathComponent,
                                 pictures: self.session(for: fileURL)?.pictures ?? RunPictures(),
                                 pictureSnapshot: pictureSnapshot)
        self.notice = nil
        
        // the file's run keeps its tab
        if let index = self.sessions.firstIndex(where: { $0.fileURL == fileURL }) {
            self.sessions[index].stop()  // never leave a run that can't be reached
            self.sessions[index] = session
        } else {
            self.sessions.append(session)
        }
        self.selection = session
        session.start(searchPath: searchPath)
    }
    
    
    /// Shows a message in place of output, such as that the language has no run command.
    ///
    /// - Parameter notice: The message.
    func show(notice: String) {
        
        self.notice = notice
    }
    
    
    /// Shows the tab of a run.
    func select(_ session: RunSession) {
        
        guard self.sessions.contains(where: { $0 === session }) else { return }
        
        self.notice = nil
        self.selection = session
    }
    
    
    /// Shows the tab of the run of a file, if it has one; the Run panel follows the editor this way.
    func select(fileURL: URL) {
        
        guard let session = self.session(for: fileURL) else { return }
        
        self.select(session)
    }
    
    
    /// Stops the current run.
    func stop() {
        
        self.currentSession?.stop()
    }
    
    
    /// Stops every run, such as when the window closes.
    func stopAll() {
        
        self.sessions.forEach { $0.stop() }
    }
    
    
    /// Closes the tab of a run, stopping the program if it's still going.
    func close(_ session: RunSession) {
        
        guard let index = self.sessions.firstIndex(where: { $0 === session }) else { return }
        
        session.stop()
        self.sessions.remove(at: index)
        if self.selection === session {
            // the tab that takes its place, or the one before it at the end
            self.selection = self.sessions.isEmpty ? nil : self.sessions[min(index, self.sessions.count - 1)]
        }
    }
    
    
    /// Clears the output: a running program keeps running, and the tab of a finished run is closed.
    func clear() {
        
        self.notice = nil
        
        guard let session = self.currentSession else { return }
        
        if session.isRunning {
            session.clearOutput()
        } else {
            self.close(session)
        }
    }
}
