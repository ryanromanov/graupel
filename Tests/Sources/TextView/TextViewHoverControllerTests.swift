//
//  TextViewHoverControllerTests.swift
//
//  Tests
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

import AppKit
import LineEnding
import StringUtils
import SyntaxFormat
import Testing
import ValueRange
@testable import Graupel

@MainActor struct TextViewHoverControllerTests {
    
    private let textView: EditorTextView
    private let presenter = TestPresenter()
    private let controller: TextViewHoverController
    
    
    /// Makes a text view of `let foo = (1 +` with an error on the last character and a warning on `foo`.
    init() throws {
        
        let textStorage = NSTextStorage(string: "let foo = (1 +", attributes: [.font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)])
        let lineEndingScanner = LineEndingScanner(textStorage: textStorage, lineEnding: .lf)
        self.textView = EditorTextView(textStorage: textStorage, lineEndingScanner: lineEndingScanner)
        self.textView.frame = NSRect(x: 0, y: 0, width: 600, height: 200)
        self.controller = TextViewHoverController(textView: self.textView, presenter: self.presenter)
        
        textStorage.apply(diagnostics: [
            try #require(LanguageServerDiagnostic(json: Self.diagnostic(13..<14, severity: 1, message: "unfinished"))),
            try #require(LanguageServerDiagnostic(json: Self.diagnostic(4..<7, severity: 2, message: "unused"))),
        ])
    }
    
    
    @Test func problemOnSymbol() async throws {
        
        // no language server to ask
        self.controller.mouseMoved(to: try self.point(at: 13))
        
        #expect(await Task.waitFor { self.presenter.isShown })
        #expect(self.presenter.contents == [HoverContent(problem: DiagnosticMark(severity: .error, message: "unfinished"))])
    }
    
    
    @Test func problemThenInformation() async throws {
        
        let information = LanguageServerHover(text: "let foo", isMarkdown: false, range: NSRange(4..<7))
        var answer: ((LanguageServerHover?) -> Void)?
        self.textView.hoverProvider = { _, handler in
            answer = handler
            return true
        }
        self.controller.mouseMoved(to: try self.point(at: 5))
        
        #expect(await Task.waitFor { answer != nil })
        let problem = DiagnosticMark(severity: .warning, message: "unused")
        #expect(self.presenter.contents == [HoverContent(problem: problem)])
        
        answer?(information)
        #expect(self.presenter.contents.last == HoverContent(problem: problem, information: information))
    }
    
    
    @Test func lateAnswerIsDropped() async throws {
        
        var answer: ((LanguageServerHover?) -> Void)?
        self.textView.hoverProvider = { _, handler in
            answer = handler
            return true
        }
        self.controller.mouseMoved(to: try self.point(at: 0))
        #expect(await Task.waitFor { answer != nil })
        
        self.controller.mouseExited()
        answer?(LanguageServerHover(text: "let", isMarkdown: false))
        #expect(self.presenter.contents.isEmpty)
    }
    
    
    @Test func staysWhilePointerIsInside() async throws {
        
        self.controller.mouseMoved(to: try self.point(at: 13))
        #expect(await Task.waitFor { self.presenter.isShown })
        
        // straight from the text into the content, without an event
        self.presenter.containsPointer = true
        try await Task.sleep(for: .milliseconds(600))
        #expect(self.presenter.isShown)
        
        self.presenter.containsPointer = false
        #expect(await Task.waitFor { !self.presenter.isShown })
    }
    
    
    @Test func closesAfterLeavingText() async throws {
        
        self.controller.mouseMoved(to: try self.point(at: 13))
        #expect(await Task.waitFor { self.presenter.isShown })
        
        try await Task.sleep(for: .milliseconds(600))
        #expect(self.presenter.isShown, "stays while the pointer rests on the text")
        
        self.controller.mouseMoved(to: NSPoint(x: 500, y: 150))
        #expect(self.presenter.isShown, "leaves time to reach the content")
        #expect(await Task.waitFor { !self.presenter.isShown })
    }
    
    
    @Test func marksHaveNoSystemToolTip() throws {
        
        let layoutManager = try #require(self.textView.layoutManager)
        
        #expect(layoutManager.temporaryAttribute(.toolTip, atCharacterIndex: 13, effectiveRange: nil) == nil)
        #expect(layoutManager.diagnosticMark(at: 14)?.message == "unfinished", "right after the mark")
        #expect(layoutManager.diagnosticMark(on: 14) == nil)
        #expect(layoutManager.diagnosticMark(on: 5)?.range == NSRange(4..<7))
    }
    
    
    @Test func cardPlacement() {
        
        let screen = NSRect(x: 0, y: 0, width: 1000, height: 800)
        let size = NSSize(width: 200, height: 50)
        
        // below the text, the card's text aligned with it
        #expect(HoverCardPresenter.frame(size: size, anchor: NSRect(x: 300, y: 400, width: 40, height: 16), in: screen)
                == NSRect(x: 290, y: 347, width: 200, height: 50))
        // above it at the bottom of the screen
        #expect(HoverCardPresenter.frame(size: size, anchor: NSRect(x: 300, y: 20, width: 40, height: 16), in: screen).minY == 39)
        // within the sides
        #expect(HoverCardPresenter.frame(size: size, anchor: NSRect(x: 950, y: 400, width: 40, height: 16), in: screen).maxX == 1000)
        #expect(HoverCardPresenter.frame(size: size, anchor: NSRect(x: 2, y: 400, width: 40, height: 16), in: screen).minX == 0)
    }
    
    
    @Test(arguments: ["Graupel", "Graupel (Dark)"]) func cardFitsItsContent(themeName: String) async throws {
        
        let url = try #require(Bundle.main.url(forResource: themeName, withExtension: "cottheme", subdirectory: "Themes"))
        let window = NSWindow(contentRect: NSRect(x: 200, y: 300, width: 600, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 600, height: 200))
        scrollView.documentView = self.textView
        window.contentView = scrollView
        self.textView.theme = try JSONDecoder().decode(Theme.self, from: Data(contentsOf: url))
        window.orderFront(nil)
        defer { window.close() }
        
        let presenter = HoverCardPresenter()
        let rect = NSRect(x: 40, y: 20, width: 30, height: 16)
        let anchor = window.convertToScreen(self.textView.convert(rect, to: nil))
        let problem = DiagnosticMark(severity: .error, message: "missing operator between '2' and 'x'; to multiply, write '2 * x'")
        let information = LanguageServerHover(text: "```\nint :: x = 3\n```", isMarkdown: true, codeHighlights: [0: [.init(value: .types, range: NSRange(0..<3))]])
        
        for content in [HoverContent(problem: problem), HoverContent(information: information), HoverContent(problem: problem, information: information)] {
            presenter.show(content, at: rect, of: self.textView)
            try await Task.sleep(for: .milliseconds(100))
            
            #expect(presenter.isShown)
            let panel = try #require(window.childWindows?.first)
            let view = try #require(panel.contentView)
            #expect(abs(panel.frame.maxY - (anchor.minY - 3)) < 1, "right below the text")
            #expect(panel.frame.height < 100)
            #expect(view.frame.size == panel.frame.size)
        }
        
        presenter.close()
        #expect(!presenter.isShown)
        #expect(window.childWindows?.isEmpty != false)
    }
    
    
    @Test func messageParts() {
        
        let mark = DiagnosticMark(severity: .error, message: "missing operator between '2' and 'x'; to multiply, write '2 * x'")
        #expect(mark.summaryAndDetail.summary == "missing operator between '2' and 'x'")
        #expect(mark.summaryAndDetail.detail == "to multiply, write '2 * x'")
        
        let plain = DiagnosticMark(severity: .error, message: "unexpected ';' here")
        #expect(plain.summaryAndDetail.summary == "unexpected ';' here")
        #expect(plain.summaryAndDetail.detail == nil)
    }
    
    
    // MARK: Private Methods
    
    /// The center of a character in the text view.
    private func point(at index: Int) throws -> NSPoint {
        
        let layoutManager = try #require(self.textView.layoutManager)
        let container = try #require(self.textView.textContainer)
        let rect = layoutManager.boundingRect(forGlyphRange: NSRange(location: index, length: 1), in: container)
        
        return NSPoint(x: rect.midX + self.textView.textContainerOrigin.x, y: rect.midY + self.textView.textContainerOrigin.y)
    }
    
    
    private static func diagnostic(_ range: Range<Int>, severity: Int, message: String) -> [String: Any] {
        
        [
            "range": ["start": ["line": 0, "character": range.lowerBound], "end": ["line": 0, "character": range.upperBound]],
            "severity": severity,
            "message": message,
        ]
    }
}


/// A presenter that remembers what it was told to show.
@MainActor private final class TestPresenter: HoverPresenter {
    
    private(set) var isShown = false
    private(set) var contents: [HoverContent] = []
    var containsPointer = false
    
    
    func show(_ content: HoverContent, at rect: NSRect, of textView: EditorTextView) {
        
        self.isShown = true
        self.contents.append(content)
    }
    
    
    func close() {
        
        self.isShown = false
    }
}
