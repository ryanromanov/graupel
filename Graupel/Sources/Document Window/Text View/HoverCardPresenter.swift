//
//  HoverCardPresenter.swift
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

import AppKit
import SwiftUI
import SyntaxParsers
import ValueRange

/// Shows a hover's content in a flat card in the theme's colors, below the text it's about.
@MainActor final class HoverCardPresenter: HoverPresenter {
    
    private static let maximumSize = NSSize(width: 480, height: 400)
    
    private var panel: HoverPanel?
    private weak var textView: EditorTextView?
    
    
    var isShown: Bool {
        
        guard let panel, panel.isVisible, let textView else { return false }
        
        // the text view can be hidden or removed while the card is shown, such as by switching tabs
        return textView.window != nil && textView.window === panel.parent && !textView.isHiddenOrHasHiddenAncestor
    }
    
    
    var containsPointer: Bool {
        
        guard self.isShown, let panel else { return false }
        
        return panel.frame.contains(NSEvent.mouseLocation)
    }
    
    
    func show(_ content: HoverContent, at rect: NSRect, of textView: EditorTextView) {
        
        guard let window = textView.window, let theme = textView.theme else { return }
        
        let card = HoverCard(content: content, theme: theme)
        var size = NSHostingController(rootView: card).sizeThatFits(in: NSSize(width: Self.maximumSize.width, height: .infinity))
        let isScrollable = size.height > Self.maximumSize.height
        size.height = min(size.height, Self.maximumSize.height)
        
        let anchor = window.convertToScreen(textView.convert(rect, to: nil))
        let screenFrame = (window.screen ?? .main)?.visibleFrame ?? window.frame
        
        let panel = self.panel ?? HoverPanel()
        panel.appearance = NSAppearance(named: theme.isDarkTheme ? .darkAqua : .aqua)
        let view = HoverHostingView(rootView: HoverCardFrame(content: content, theme: theme, isScrollable: isScrollable))
        view.sizingOptions = []  // otherwise the view makes the panel higher, to fit the text at the panel's initial width
        panel.contentView = view
        panel.setFrame(Self.frame(size: size, anchor: anchor, in: screenFrame), display: true)
        
        if panel.parent !== window {
            panel.parent?.removeChildWindow(panel)
            window.addChildWindow(panel, ordered: .above)
        }
        
        self.panel = panel
        self.textView = textView
    }
    
    
    func close() {
        
        guard let panel else { return }
        
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
        self.panel = nil
        self.textView = nil
    }
    
    
    /// Returns where the card goes: below the text, with their left sides aligned, or above if there's no room below.
    ///
    /// - Parameters:
    ///   - size: The size of the card.
    ///   - anchor: The rect of the text, in screen coordinates.
    ///   - screenFrame: The part of the screen to stay in.
    /// - Returns: The frame of the card in screen coordinates.
    static func frame(size: NSSize, anchor: NSRect, in screenFrame: NSRect) -> NSRect {
        
        let spacing: CGFloat = 3
        let below = anchor.minY - spacing - size.height
        let above = anchor.maxY + spacing
        
        let x = max(min(anchor.minX - HoverCard.horizontalPadding, screenFrame.maxX - size.width), screenFrame.minX)
        let y = if below >= screenFrame.minY || above + size.height > screenFrame.maxY {
            max(below, screenFrame.minY)
        } else {
            above
        }
        
        return NSRect(origin: NSPoint(x: x, y: y), size: size)
    }
}


/// The window of the card. It takes the keyboard only when the user selects text in it.
private final class HoverPanel: NSPanel {
    
    init() {
        
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        
        self.isReleasedWhenClosed = false
        self.becomesKeyOnlyIfNeeded = true
        self.hidesOnDeactivate = true
        self.animationBehavior = .none
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = false
    }
    
    
    override var canBecomeKey: Bool {
        
        true
    }
    
    
    override func cancelOperation(_ sender: Any?) {
        
        self.parent?.removeChildWindow(self)
        self.orderOut(sender)
    }
}


private final class HoverHostingView<Content: View>: NSHostingView<Content> {
    
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        
        // so that the first drag selects text
        true
    }
}


/// The card, scrollable if it's too high to be shown as a whole.
private struct HoverCardFrame: View {
    
    var content: HoverContent
    var theme: Theme
    var isScrollable: Bool
    
    
    var body: some View {
        
        let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.panel)
        
        Group {
            if self.isScrollable {
                ScrollView { self.card }
            } else {
                self.card
            }
        }
        .background(Color(nsColor: self.theme.background.color))
        .clipShape(shape)
        .overlay {
            if let severity = self.content.problem?.severity {
                shape.strokeBorder(Color(nsColor: severity.color).opacity(0.45))
            } else {
                shape.strokeBorder(Color(nsColor: self.theme.text.color).opacity(0.2))
            }
        }
    }
    
    
    private var card: some View {
        
        HoverCard(content: self.content, theme: self.theme)
    }
}


/// The contents of the card: the problem on a tint of its severity's color, then what the language server says.
struct HoverCard: View {
    
    static let horizontalPadding: CGFloat = 10
    
    var content: HoverContent
    var theme: Theme
    
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiatesWithoutColor
    
    
    var body: some View {
        
        CardLayout {
            if let problem = self.content.problem {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if self.differentiatesWithoutColor {
                        DiagnosticIcon(severity: problem.severity)
                    }
                    self.text(of: problem)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(problem.severity.label)
                .accessibilityValue(problem.message)
                .modifier(CardSection())
                .background(Color(nsColor: problem.severity.color).opacity(self.theme.isDarkTheme ? 0.2 : 0.1))
            }
            
            if let information = self.content.information {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(information.parts.enumerated()), id: \.offset) { index, part in
                        if part.isCode {
                            Text(self.code(part.text, highlights: information.codeHighlights[index] ?? []))
                                .font(.system(size: 12, design: .monospaced))
                        } else {
                            Text((try? AttributedString(markdown: part.text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
                                 ?? AttributedString(part.text))
                            .font(.system(size: 12.5))
                        }
                    }
                }
                .modifier(CardSection())
            }
        }
        .foregroundStyle(Color(nsColor: self.theme.text.color))
        .textSelection(.enabled)
    }
    
    
    /// The problem's message, with what follows the main clause on a line of its own.
    private func text(of problem: DiagnosticMark) -> some View {
        
        let (summary, detail) = problem.summaryAndDetail
        var text = AttributedString(summary)
        text.font = .system(size: 12.5)
        
        if let detail {
            var detail = AttributedString("\n" + detail)
            detail.font = .system(size: 11.5)
            detail.foregroundColor = Color(nsColor: self.theme.text.color).opacity(0.75)
            text += detail
        }
        
        return Text(text).lineSpacing(2)
    }
    
    
    private func code(_ string: String, highlights: [Highlight]) -> AttributedString {
        
        let text = NSMutableAttributedString(string: string)
        for highlight in highlights where highlight.range.upperBound <= text.length {
            if let color = self.theme.style(for: highlight.value)?.color {
                text.addAttribute(.foregroundColor, value: color, range: highlight.range)
            }
        }
        
        return (try? AttributedString(text, including: \.appKit)) ?? AttributedString(string)
    }
}


private struct CardSection: ViewModifier {
    
    func body(content: Content) -> some View {
        
        content
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, HoverCard.horizontalPadding)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}


/// Stacks the sections, all as wide as the widest one needs to be, up to the proposed width.
private struct CardLayout: Layout {
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        
        let idealWidth = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let width = min(idealWidth, proposal.width ?? .infinity).rounded(.up)
        let height = subviews.map { $0.sizeThatFits(.init(width: width, height: nil)).height }.reduce(0, +)
        
        return CGSize(width: width, height: height.rounded(.up))
    }
    
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        
        var y = bounds.minY
        for subview in subviews {
            let size = subview.sizeThatFits(.init(width: bounds.width, height: nil))
            subview.place(at: CGPoint(x: bounds.minX, y: y), proposal: .init(width: bounds.width, height: size.height))
            y += size.height
        }
    }
}


private extension LanguageServerDiagnostic.Severity {
    
    var label: String {
        
        switch self {
            case .error: String(localized: "Error", table: "LanguageServer", comment: "severity of a problem")
            case .warning: String(localized: "Warning", table: "LanguageServer", comment: "severity of a problem")
            case .information: String(localized: "Information", table: "LanguageServer", comment: "severity of a problem")
            case .hint: String(localized: "Hint", table: "LanguageServer", comment: "severity of a problem")
        }
    }
}
