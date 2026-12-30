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

/// What to show about the text under the pointer.
struct HoverContent: Equatable {
    
    /// The problem marked on the text.
    var problem: DiagnosticMark?
    
    /// What the language server says about the name.
    var information: LanguageServerHover?
}


/// The window that shows a hover's content.
///
/// `TextViewHoverController` decides what to show and when; a presenter only decides how it looks.
@MainActor protocol HoverPresenter: AnyObject {
    
    /// Whether the content is on screen. It can become `false` by itself, such as when the user clicks elsewhere.
    var isShown: Bool { get }
    
    /// Whether the pointer is in the presenter's window.
    var containsPointer: Bool { get }
    
    /// Shows the content next to a rect, replacing what's already shown.
    ///
    /// - Parameters:
    ///   - content: The content to show.
    ///   - rect: The rect of the text the content is about, in the text view's coordinates.
    ///   - textView: The view containing the text.
    func show(_ content: HoverContent, at rect: NSRect, of textView: EditorTextView)
    
    func close()
}
