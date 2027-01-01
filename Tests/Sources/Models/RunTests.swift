//
//  RunTests.swift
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

import AppKit
import Foundation
import SwiftUI
import Testing
@testable import Graupel

struct RunCommandTests {
    
    @Test func builtInCommand() {
        
        let command = RunCommand.command(syntaxName: "Boreas", settings: [:], scriptsDirectoryURL: nil)
        
        #expect(command?.name == "boreas")
        #expect(command?.source == .builtIn)
        #expect(command?.arguments(fileURL: URL(filePath: "/tmp/a b.bor")) == ["/tmp/a b.bor"])
        #expect(RunCommand.command(syntaxName: "Python", settings: [:], scriptsDirectoryURL: nil) == nil)
    }
    
    
    @Test func settingsComeBeforeScriptsAndScriptsBeforeBuiltIn() throws {
        
        let directory = FileManager.default.temporaryDirectory.appending(component: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let scripts = directory.appending(component: RunCommand.directoryName)
        try FileManager.default.createDirectory(at: scripts, withIntermediateDirectories: true)
        let script = scripts.appending(component: "Boreas.sh")
        try Data("#!/bin/sh\n".utf8).write(to: script)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        
        let fromScript = RunCommand.command(syntaxName: "Boreas", settings: [:], scriptsDirectoryURL: directory)
        #expect(fromScript?.source == .script)
        #expect(fromScript?.name == script.path)
        
        let fromSettings = RunCommand.command(syntaxName: "Boreas", settings: ["Boreas": "boreas --trace"], scriptsDirectoryURL: directory)
        #expect(fromSettings?.source == .settings)
        #expect(fromSettings?.commandLine == "boreas --trace")
        
        #expect(RunCommand.command(syntaxName: "Boreas", settings: ["Boreas": "  "], scriptsDirectoryURL: nil)?.source == .builtIn)
    }
    
    
    @MainActor @Test func commandLineGetsTheFileAsOneArgument() async throws {
        
        let command = try #require(RunCommand(commandLine: "printf '[%s]'"))
        let fileURL = URL(filePath: "/tmp/with space.txt")
        let session = RunSession(fileURL: fileURL,
                                 executableURL: try #require(command.executableURL(searchPath: [])),
                                 arguments: command.arguments(fileURL: fileURL),
                                 commandLine: command.commandLine)
        session.start()
        await session.waitUntilEnded()
        
        #expect(session.text(.output) == "[/tmp/with space.txt]")
        #expect(session.state == .finished(status: 0))
    }
}


struct IncrementalUTF8DecoderTests {
    
    @Test func characterSplitBetweenPieces() {
        
        var decoder = IncrementalUTF8Decoder()
        let bytes = Array("aé😀b".utf8)  // é is 2 bytes, 😀 is 4
        
        var text = ""
        for byte in bytes {
            text += decoder.decode(Data([byte]))
        }
        text += decoder.finish()
        
        #expect(text == "aé😀b")
    }
    
    
    @Test func incompleteCharacterIsHeldBack() {
        
        var decoder = IncrementalUTF8Decoder()
        let bytes = Array("x😀".utf8)
        
        #expect(decoder.decode(Data(bytes[..<3])) == "x")
        #expect(decoder.decode(Data(bytes[3...])) == "😀")
    }
}


@MainActor struct RunSessionTests {
    
    private func session(_ script: String) -> RunSession {
        
        RunSession(fileURL: FileManager.default.temporaryDirectory.appending(component: "run.txt"),
                   executableURL: URL(filePath: "/bin/sh"),
                   arguments: ["-c", script],
                   commandLine: "sh")
    }
    
    
    /// Waits until the condition holds, for at most the time given.
    ///
    /// The limit is generous because other tests can keep the main actor, which shows the output, busy for seconds.
    private func wait(atMost limit: Duration = .seconds(15), until condition: () -> Bool) async {
        
        let deadline = ContinuousClock.now + limit
        while !condition(), ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
    }
    
    
    @Test func outputAndErrorsInOrderAndTheExitStatus() async {
        
        let session = self.session("echo one; echo oops >&2; echo two; echo again >&2; exit 3")
        session.start()
        await session.waitUntilEnded()
        
        #expect(session.text(.output) == "one\ntwo\n")
        #expect(session.text(.error) == "oops\nagain\n")
        #expect(session.state == .finished(status: 3))
        #expect(session.duration != nil)
    }
    
    
    @Test func outputArrivesBeforeTheProgramWaitsForInput() async {
        
        let session = self.session("echo 'Name?'; read name; echo \"Hello, $name\"")
        session.start()
        
        await self.wait { session.text(.output) == "Name?\n" }
        #expect(session.text(.output) == "Name?\n")
        #expect(session.isRunning)
        
        session.send("Ryan")
        await session.waitUntilEnded()
        
        #expect(session.text(.output) == "Name?\nHello, Ryan\n")
        #expect(session.text(.input) == "Ryan\n")
        #expect(session.state == .finished(status: 0))
    }
    
    
    @Test func stopInterruptsTheProgram() async {
        
        let session = self.session("while :; do echo looping; done")
        session.start()
        await self.wait { !session.chunks.isEmpty }
        
        let start = ContinuousClock.now
        session.stop()
        await session.waitUntilEnded()
        
        #expect(session.state == .stopped)
        #expect(ContinuousClock.now - start < .seconds(3))
        #expect(session.chunks.reduce(0) { $0 + $1.text.count } <= RunSession.outputLimit + 100_000)
    }
    
    
    @Test func stopForceQuitsAProgramThatIgnoresTheInterrupt() async {
        
        let session = self.session("trap '' INT; exec sleep 60")
        session.start()
        try? await Task.sleep(for: .milliseconds(200))
        
        let start = ContinuousClock.now
        session.stop()
        await session.waitUntilEnded()
        
        // Without the force quit the program would run for 60 seconds. The margin is wide because a busy CI runner
        // once took about 15 seconds to end it.
        #expect(session.state == .stopped)
        #expect(ContinuousClock.now - start < RunSession.stopTimeout + .seconds(25))
    }
    
    
    @Test func programThatCannotStart() async {
        
        let session = RunSession(fileURL: URL(filePath: "/tmp/run.txt"), executableURL: URL(filePath: "/nonexistent/program"),
                                 arguments: [], commandLine: "program")
        session.start()
        await session.waitUntilEnded()
        
        guard case .failed = session.state else {
            Issue.record("expected the run to fail, got \(session.state)")
            return
        }
    }
    
    
    @Test func clearKeepsTheProgramRunning() async {
        
        let session = self.session("echo before; read x; echo after")
        session.start()
        await self.wait { session.text(.output) == "before\n" }
        
        session.clearOutput()
        #expect(session.chunks.isEmpty)
        #expect(session.clearCount == 1)
        
        session.send("")
        await session.waitUntilEnded()
        #expect(session.text(.output) == "after\n")
    }
}


struct RunOutputLinkTests {
    
    private let directory = URL(filePath: "/work")
    private let runFile = URL(filePath: "/work/tour.bor")
    
    
    private func links(_ text: String, isError: Bool = true, existing: Set<String> = ["/work/tour.bor", "/work/lib/util.py", "/abs/main.c"]) -> [String] {
        
        RunOutputLink.links(in: text, isError: isError, directory: self.directory, runFileURL: self.runFile,
                            fileExists: { existing.contains($0.path) })
            .map { range, link in
                (text as NSString).substring(with: range) + " -> " + link.fileURL.path + ":\(link.line)" + (link.column.map { ":\($0)" } ?? "")
            }
    }
    
    
    @Test func pathWithLineAndColumn() {
        
        #expect(self.links("tour.bor:12:5: 'y' is not declared") == ["tour.bor:12:5 -> /work/tour.bor:12:5"])
        #expect(self.links("/abs/main.c:3: warning", isError: false) == ["/abs/main.c:3 -> /abs/main.c:3"])
        #expect(self.links("see lib/util.py:7") == ["lib/util.py:7 -> /work/lib/util.py:7"])
    }
    
    
    @Test func pythonTraceback() {
        
        #expect(self.links(#"  File "lib/util.py", line 40, in helper"#) == [#"File "lib/util.py", line 40 -> /work/lib/util.py:40"#])
    }
    
    
    @Test func lineInAnErrorMeansTheRunFile() {
        
        #expect(self.links("error: line 5: expected an expression (at '/')") == ["line 5 -> /work/tour.bor:5"])
        #expect(self.links("result on line 5", isError: false).isEmpty)
    }
    
    
    @Test func missingFilesAndOtherNumbersAreNotLinks() {
        
        #expect(self.links("gone.bor:3: error").isEmpty)
        #expect(self.links("time 12:30, ratio 1.5:2", isError: false).isEmpty)
        #expect(self.links("http://example.com:8080/a.html:4", isError: false).isEmpty)
    }
    
    
    @Test func urlRoundTrip() throws {
        
        let link = RunOutputLink(fileURL: URL(filePath: "/a b/c.bor"), line: 3, column: 9)
        
        #expect(RunOutputLink(url: link.url) == link)
        #expect(RunOutputLink(url: URL(string: "https://example.com")!) == nil)
    }
}


@MainActor struct RunControllerTests {
    
    @Test func overlappingRunsLeaveOneProgramRunning() async throws {
        
        let controller = RunController()
        let command = try #require(RunCommand(commandLine: "sleep 30;"))  // `sleep 30; "$1"`: the file is ignored
        let fileURL = FileManager.default.temporaryDirectory.appending(component: "run.txt")
        
        async let first: Void = controller.run(fileURL: fileURL, command: command)
        async let second: Void = controller.run(fileURL: fileURL, command: command)
        _ = await (first, second)
        
        #expect(controller.sessions.count == 1)
        #expect(controller.isRunning)
        
        controller.stopAll()
        await controller.currentSession?.waitUntilEnded()
        #expect(!controller.isRunning)
    }
    
    
    @Test func eachFileKeepsItsOwnRun() async throws {
        
        let controller = RunController()
        let command = try #require(RunCommand(commandLine: "sleep 30;"))
        let first = FileManager.default.temporaryDirectory.appending(component: "first.txt")
        let second = FileManager.default.temporaryDirectory.appending(component: "second.txt")
        
        await controller.run(fileURL: first, command: command)
        await controller.run(fileURL: second, command: command)
        
        // runs of different files go on side by side
        #expect(controller.sessions.map(\.fileURL) == [first, second])
        #expect(controller.sessions.allSatisfy { $0.isRunning })
        #expect(controller.currentSession?.fileURL == second)
        
        // running a file again replaces its run in its tab
        let oldFirst = try #require(controller.session(for: first))
        await controller.run(fileURL: first, command: command)
        #expect(controller.sessions.map(\.fileURL) == [first, second])
        #expect(controller.session(for: first) !== oldFirst)
        #expect(!oldFirst.isRunning)
        #expect(controller.currentSession?.fileURL == first)
        
        // the panel follows the editor to a file's run
        controller.select(fileURL: second)
        #expect(controller.currentSession?.fileURL == second)
        
        // closing a tab stops its program and shows the tab that takes its place
        let secondSession = try #require(controller.session(for: second))
        controller.close(secondSession)
        await secondSession.waitUntilEnded()
        #expect(!secondSession.isRunning)
        #expect(controller.sessions.map(\.fileURL) == [first])
        #expect(controller.currentSession?.fileURL == first)
        
        controller.stopAll()
        await controller.currentSession?.waitUntilEnded()
    }
}


@MainActor struct RunPictureTests {
    
    private static let svg = "<svg xmlns='http://www.w3.org/2000/svg' width='200' height='100'><rect width='200' height='100'/></svg>"
    
    private let directory: URL
    
    
    init() throws {
        
        self.directory = FileManager.default.temporaryDirectory.appending(component: UUID().uuidString)
        try FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
    }
    
    
    private func write(_ name: String, _ text: String = Self.svg) throws {
        
        try Data(text.utf8).write(to: self.directory.appending(component: name))
    }
    
    
    /// Runs a shell script in the folder, as the same file each time.
    private func run(_ script: String, in controller: RunController) async throws -> RunSession {
        
        try self.write("draw.txt", script)
        let command = try #require(RunCommand(commandLine: "/bin/sh"))
        await controller.run(fileURL: self.directory.appending(component: "draw.txt"), command: command)
        let session = try #require(controller.currentSession)
        await session.waitUntilEnded()
        
        return session
    }
    
    
    @Test func onlyWrittenPicturesCount() throws {
        
        defer { try? FileManager.default.removeItem(at: self.directory) }
        try self.write("old.svg")
        try self.write("again.svg")
        
        let snapshot = RunPictureSnapshot(directoryURL: self.directory)
        #expect(snapshot.changedPictures().isEmpty)
        
        try self.write("again.svg", Self.svg + "<!-- new -->")
        try self.write("map 10.svg")
        try self.write("map 2.SVG")
        try self.write("empty.svg", "")
        try self.write("notes.txt")
        
        #expect(snapshot.changedPictures().map(\.url.lastPathComponent) == ["again.svg", "map 2.SVG", "map 10.svg"])
    }
    
    
    @Test func sameContentWrittenAgainCounts() throws {
        
        defer { try? FileManager.default.removeItem(at: self.directory) }
        try self.write("graph.svg")
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -60)],
                                              ofItemAtPath: self.directory.appending(component: "graph.svg").path)
        
        let snapshot = RunPictureSnapshot(directoryURL: self.directory)
        try self.write("graph.svg")
        
        #expect(snapshot.changedPictures().count == 1)
    }
    
    
    @Test func runFindsItsPicturesAndKeepsTheChoice() async throws {
        
        defer { try? FileManager.default.removeItem(at: self.directory) }
        let controller = RunController()
        
        let first = try await self.run("echo '<svg/>' > a.svg; echo '<svg/>' > b.svg", in: controller)
        #expect(first.pictures.files.map(\.url.lastPathComponent) == ["a.svg", "b.svg"])
        #expect(first.pictures.current?.url.lastPathComponent == "a.svg")
        #expect(first.pictures.isInFront)
        
        first.pictures.selectedURL = first.pictures.files.last?.url
        first.pictures.isHidden = true
        
        // a run that fails without drawing shows its message, not the old picture
        let second = try await self.run("echo oops >&2; exit 1", in: controller)
        #expect(second !== first)
        #expect(second.pictures.current == nil)
        #expect(!second.pictures.isInFront)
        
        let third = try await self.run("echo '<svg />' > a.svg; echo '<svg />' > b.svg", in: controller)
        #expect(third.pictures.current?.url.lastPathComponent == "b.svg")
        #expect(third.pictures.isHidden)
        #expect(third.pictures.isInFront)
    }
    
    
    @Test func pictureStaysWhileTheProgramRunsAgain() async throws {
        
        defer { try? FileManager.default.removeItem(at: self.directory) }
        let controller = RunController()
        _ = try await self.run("echo '<svg/>' > a.svg", in: controller)
        
        let command = try #require(RunCommand(commandLine: "sleep 30;"))
        await controller.run(fileURL: self.directory.appending(component: "draw.txt"), command: command)
        #expect(controller.currentSession?.isRunning == true)
        #expect(controller.currentSession?.pictures.current?.url.lastPathComponent == "a.svg")
        
        controller.stopAll()
        await controller.currentSession?.waitUntilEnded()
        #expect(controller.currentSession?.pictures.current == nil)
    }
    
    
    /// Shows a file in the web view and returns the aspect ratio it finds, or `nil` if it can't show the file.
    private func shownAspectRatio(of name: String) async throws -> Double? {
        
        var aspectRatio = 0.0
        var failure: String?
        let picture = RunPicture(url: self.directory.appending(component: name), modificationDate: .now)
        let view = RunPictureWebView(picture: picture,
                                     aspectRatio: Binding(get: { aspectRatio }, set: { aspectRatio = $0 }),
                                     failure: Binding(get: { failure }, set: { failure = $0 }),
                                     open: {})
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view)
        window.layoutIfNeeded()
        defer { window.close() }
        
        let deadline = ContinuousClock.now + .seconds(30)
        while aspectRatio == 0, failure == nil, ContinuousClock.now < deadline {
            window.contentView?.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
        }
        
        return (failure == nil && aspectRatio > 0) ? aspectRatio : nil
    }
    
    
    @Test func webViewFitsThePictureWithoutRunningItsScripts() async throws {
        
        defer { try? FileManager.default.removeItem(at: self.directory) }
        
        // the picture's size is its view box
        try self.write("sized.svg")
        #expect(try await self.shownAspectRatio(of: "sized.svg") == 2)
        
        // the script would change the ratio to 1
        try self.write("script.svg", """
            <svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 300 100'><script>document.documentElement.setAttribute('viewBox', '0 0 1 1')</script></svg>
            """)
        #expect(try await self.shownAspectRatio(of: "script.svg") == 3)
        
        try self.write("broken.svg", "not a picture")
        #expect(try await self.shownAspectRatio(of: "broken.svg") == nil)
    }
}


private extension RunSession {
    
    /// All text of one stream that's kept.
    func text(_ stream: Stream) -> String {
        
        self.chunks.filter { $0.stream == stream }.map(\.text).joined()
    }
}


@MainActor struct RunOutputLimitTests {
    
    @Test func trimDropsWholeChunksFirst() {
        
        let limit = RunSession.outputLimit
        var chunks = [RunSession.Chunk(stream: .output, text: String(repeating: "a", count: 10)),
                      RunSession.Chunk(stream: .error, text: String(repeating: "b", count: limit))]
        var count = limit + 10
        
        #expect(RunSession.trim(&chunks, characterCount: &count) == 1)
        #expect(chunks.map(\.stream) == [.error])
        #expect(count == limit)
    }
    
    
    @Test func trimShortensALastChunkThatIsTooLong() {
        
        // a program that prints without pause adds to one chunk
        let limit = RunSession.outputLimit
        var chunks = [RunSession.Chunk(stream: .output, text: String(repeating: "a", count: 5) + String(repeating: "b", count: limit))]
        var count = limit + 5
        
        #expect(RunSession.trim(&chunks, characterCount: &count) == 0)
        #expect(count == limit)
        #expect(chunks.count == 1)
        #expect(chunks[0].text.count == limit)
        #expect(!chunks[0].text.contains("a"))
    }
    
    
    @Test func bufferStaysBoundedWhenOneStreamKeepsPrinting() {
        
        let buffer = RunOutputBuffer()
        let piece = String(repeating: "looping\n", count: 1_000)
        for _ in 0..<1_000 {  // 8 million characters, all joining one chunk
            buffer.append(piece, as: .output)
        }
        
        let chunks = buffer.take()
        
        #expect(chunks.count == 1)
        #expect(chunks[0].text.count <= 2 * RunSession.outputLimit)
        #expect(chunks[0].text.hasSuffix(piece))
    }
}
