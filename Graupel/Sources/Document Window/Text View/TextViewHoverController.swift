//
//  TextViewHoverController.swift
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
import StringUtils

/// Shows the problem marked on the text under the pointer, and what a language server says about the name there, once
/// the pointer has rested for a moment.
@MainActor final class TextViewHoverController {
    
    /// How long the pointer has to rest on a problem. It's shorter than for names, because a mark is there to be read.
    static let problemDelay: Duration = .milliseconds(250)
    
    /// How long the pointer has to rest on a name.
    static let nameDelay: Duration = .milliseconds(500)
    
    /// How long the content stays after the pointer left the text, so that the pointer can move into it.
    /// It's longer than `problemDelay` so that moving along marked text replaces the content without a gap.
    static let closingDelay: Duration = .milliseconds(350)
    
    
    /// The text under the pointer.
    private struct Target {
        
        var index: Int
        var isName: Bool
        var problem: (mark: DiagnosticMark, range: NSRange)?
    }
    
    
    private weak var textView: EditorTextView?
    private let presenter: any HoverPresenter
    private var trackingArea: NSTrackingArea?
    private var pendingTask: Task<Void, Never>?
    private var watchingTask: Task<Void, Never>?
    
    /// The text the shown content is about; moving the pointer within it keeps the content.
    private var shownRange: NSRange?
    
    /// Whether the pointer is on the text the shown content is about.
    private var isPointerOnShownRange = false
    
    /// Counts the requests, so that an answer arriving after the pointer moved on is dropped.
    private var requestCount = 0
    
    
    init(textView: EditorTextView, presenter: any HoverPresenter = PopoverHoverPresenter()) {
        
        self.textView = textView
        self.presenter = presenter
    }
    
    
    /// Keeps the text view telling about pointer moves; call when it updates its tracking areas.
    func updateTrackingArea() {
        
        guard let textView = self.textView else { return }
        
        if let trackingArea = self.trackingArea {
            textView.removeTrackingArea(trackingArea)
        }
        let trackingArea = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                          owner: textView, userInfo: nil)
        textView.addTrackingArea(trackingArea)
        self.trackingArea = trackingArea
    }
    
    
    /// The pointer moved to a point in the text view.
    func mouseMoved(to point: NSPoint) {
        
        // the text view can be told about moves over the content in front of it
        guard !self.presenter.containsPointer else { return self.cancelRequest() }
        
        let target = self.target(at: point)
        
        if self.presenter.isShown {
            self.isPointerOnShownRange = if let index = target?.index, let shownRange = self.shownRange {
                shownRange.contains(index) || index == shownRange.upperBound
            } else {
                false
            }
            guard !self.isPointerOnShownRange else { return }
        }
        
        self.cancelRequest()
        
        guard let target else { return }
        
        let request = self.requestCount
        let delay = (target.problem == nil) ? Self.nameDelay : Self.problemDelay
        self.pendingTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.showContent(for: target, request: request)
        }
    }
    
    
    /// The pointer left the text view.
    func mouseExited() {
        
        self.cancelRequest()
        self.isPointerOnShownRange = false
    }
    
    
    /// Closes the content and forgets a pending request.
    func close() {
        
        self.cancelRequest()
        self.watchingTask?.cancel()
        self.watchingTask = nil
        self.presenter.close()
        self.shownRange = nil
        self.isPointerOnShownRange = false
    }
    
    
    // MARK: Private Methods
    
    /// Forgets the pending request and any answer still to come.
    private func cancelRequest() {
        
        self.pendingTask?.cancel()
        self.requestCount += 1
    }
    
    
    /// Closes the content once the pointer has been off both the text and the content for a moment.
    ///
    /// This looks at the pointer repeatedly while the content is shown, because the text view isn't told when the
    /// pointer moves from the text straight into the content, nor when it leaves the content.
    private func watchPointer() {
        
        self.watchingTask?.cancel()
        self.watchingTask = Task { [weak self] in
            var leavingTime: ContinuousClock.Instant?
            
            while true {
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled, let self else { return }
                guard self.presenter.isShown else { return self.close() }
                
                if self.presenter.containsPointer {
                    self.isPointerOnShownRange = false
                    leavingTime = nil
                } else if self.isPointerOnShownRange || NSEvent.pressedMouseButtons != 0 {  // can be selecting the content's text
                    leavingTime = nil
                } else if let time = leavingTime {
                    if time.duration(to: .now) >= Self.closingDelay {
                        self.presenter.close()
                        self.shownRange = nil
                        return
                    }
                } else {
                    leavingTime = .now
                }
            }
        }
    }
    
    
    /// Finds the name or the problem under a point.
    ///
    /// - Parameter point: The point in the text view.
    /// - Returns: The target, or `nil` if there's nothing to tell about the point.
    private func target(at point: NSPoint) -> Target? {
        
        guard
            let textView = self.textView,
            let layoutManager = textView.layoutManager,
            let textContainer = textView.textContainer,
            textView.string.isEmpty == false
        else { return nil }
        
        let containerPoint = NSPoint(x: point.x - textView.textContainerOrigin.x, y: point.y - textView.textContainerOrigin.y)
        let glyphIndex = layoutManager.glyphIndex(for: containerPoint, in: textContainer)
        let glyphRect = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyphIndex, length: 1), in: textContainer)
        
        guard glyphRect.contains(containerPoint) else { return nil }
        
        let index = layoutManager.characterIndexForGlyph(at: glyphIndex)
        let string = textView.string as NSString
        
        guard index < string.length else { return nil }
        
        // names consist of letters, digits, and underscores
        let isName = Unicode.Scalar(string.character(at: index))
            .map { CharacterSet.alphanumerics.contains($0) || $0 == "_" } ?? false
        let problem = layoutManager.diagnosticMark(on: index)
        
        guard isName || problem != nil else { return nil }
        
        return Target(index: index, isName: isName, problem: problem)
    }
    
    
    /// Shows the problem at once, and asks the language server about the name.
    private func showContent(for target: Target, request: Int) {
        
        if let problem = target.problem {
            self.show(HoverContent(problem: problem.mark), range: problem.range, at: target.index)
        }
        
        guard target.isName, let hoverProvider = self.textView?.hoverProvider else { return }
        
        _ = hoverProvider(target.index) { [weak self] hover in
            guard let self, request == self.requestCount, let hover, let textView = self.textView else { return }
            
            let range = hover.range.flatMap { $0.contains(target.index) || target.index == $0.upperBound ? $0 : nil }
                ?? textView.selectionRange(forProposedRange: NSRange(location: target.index, length: 0), granularity: .selectByWord)
            self.show(HoverContent(problem: target.problem?.mark, information: hover), range: range, at: target.index)
        }
    }
    
    
    /// Shows the content next to the part of a range that is in the same line as a character.
    private func show(_ content: HoverContent, range: NSRange, at index: Int) {
        
        guard
            let textView = self.textView,
            textView.window?.isKeyWindow != false,
            let layoutManager = textView.layoutManager,
            let textContainer = textView.textContainer
        else { return }
        
        var lineRange = NSRange.notFound
        layoutManager.lineFragmentRect(forGlyphAt: layoutManager.glyphIndexForCharacter(at: index), effectiveRange: &lineRange)
        let glyphRange = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        let rect = layoutManager.boundingRect(forGlyphRange: glyphRange.intersection(lineRange) ?? glyphRange, in: textContainer)
            .offsetBy(dx: textView.textContainerOrigin.x, dy: textView.textContainerOrigin.y)
        
        self.presenter.show(content, at: rect, of: textView)
        self.shownRange = range
        self.isPointerOnShownRange = true
        self.watchPointer()
    }
}
