//
//  HoverPresenter.swift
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

/// What to show about the text under the pointer.
struct HoverContent: Equatable {
    
    /// The problem marked on the text.
    var problem: DiagnosticMark?
    
    /// What the language server says about the name.
    var information: LanguageServerHover?
}


/// The window that shows a hover's content.
///
/// `TextViewHoverController` decides what to show and when; a presenter only decides how it looks. To replace the
/// popover, for example with a custom panel, write another presenter.
@MainActor protocol HoverPresenter: AnyObject {
    
    /// Whether the content is on screen. It can become `false` by itself, such as when the user clicks elsewhere.
    var isShown: Bool { get }
    
    /// Whether the pointer is in the presenter's window.
    var containsPointer: Bool { get }
    
    /// Shows the content next to a rect, replacing what's already shown.
    ///
    /// - Parameters:
    ///   - content: The content to show.
    ///   - rect: The rect of the text the content is about, in the view's coordinates.
    ///   - view: The view containing the text.
    func show(_ content: HoverContent, at rect: NSRect, of view: NSView)
    
    func close()
}


/// Shows a hover's content in a standard popover.
@MainActor final class PopoverHoverPresenter: HoverPresenter {
    
    private var popover: NSPopover?
    private var hostingController: NSHostingController<HoverView>?
    
    
    var isShown: Bool {
        
        self.popover?.isShown == true
    }
    
    
    var containsPointer: Bool {
        
        guard self.isShown, let window = self.hostingController?.view.window else { return false }
        
        return window.frame.contains(NSEvent.mouseLocation)
    }
    
    
    func show(_ content: HoverContent, at rect: NSRect, of view: NSView) {
        
        guard view.window != nil else { return }
        
        if self.isShown, let popover, let hostingController {
            hostingController.rootView = HoverView(content: content)
            popover.positioningRect = rect
            return
        }
        
        let hostingController = NSHostingController(rootView: HoverView(content: content))
        hostingController.sizingOptions = .preferredContentSize
        
        let popover = NSPopover()
        popover.behavior = .semitransient
        popover.animates = false
        popover.contentViewController = hostingController
        popover.show(relativeTo: rect, of: view, preferredEdge: .maxY)
        
        self.popover = popover
        self.hostingController = hostingController
    }
    
    
    func close() {
        
        self.popover?.close()
        self.popover = nil
        self.hostingController = nil
    }
}


/// A hover's content: the problem, then prose, and code in a monospaced font.
struct HoverView: View {
    
    var content: HoverContent
    
    
    var body: some View {
        
        VStack(alignment: .leading, spacing: 8) {
            if let problem = self.content.problem {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    DiagnosticIcon(severity: problem.severity)
                    Text(problem.message)
                }
                .accessibilityElement(children: .combine)
            }
            
            if self.content.problem != nil, self.content.information != nil {
                Divider()
            }
            
            ForEach(Array((self.content.information?.parts ?? []).enumerated()), id: \.offset) { _, part in
                if part.isCode {
                    Text(part.text)
                        .font(.body.monospaced())
                } else {
                    Text((try? AttributedString(markdown: part.text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
                         ?? AttributedString(part.text))
                }
            }
        }
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 480, alignment: .leading)
        .padding(12)
    }
}
