//
//  HelpWindowController.swift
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

import AppKit
import SwiftUI
import WebKit

/// The Help window: the table of contents and search on the left, the page on the right, in the window theme's colors.
///
/// Graupel shows its help book here instead of in the system's Help viewer.
@MainActor final class HelpWindowController: NSWindowController {
    
    static let shared = HelpWindowController()
    
    
    // MARK: Private Properties
    
    private let model: HelpModel
    private let webView: WKWebView
    private let chrome = WindowChrome()
    private var observers: [NSKeyValueObservation] = []
    private lazy var navigationHandler = NavigationHandler(owner: self)
    
    
    // MARK: Lifecycle
    
    private init() {
        
        let book = HelpBook.main
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.setValue(false, forKey: "drawsBackground")  // show the window's color until the page draws
        webView.allowsMagnification = true
        
        self.webView = webView
        self.model = HelpModel(book: book)
        
        let window = HelpWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 680),
                                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                                backing: .buffered, defer: true)
        window.title = String(localized: "Graupel Help", table: "HelpWindow", comment: "window title")
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.contentMinSize = NSSize(width: 640, height: 400)
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.center()
        window.setFrameAutosaveName("HelpWindow")
        
        super.init(window: window)
        
        self.model.open = { [unowned self] url in self.load(url) }
        self.model.goBack = { [unowned self] in self.webView.goBack() }
        self.model.goForward = { [unowned self] in self.webView.goForward() }
        
        let hostingView = NSHostingView(rootView: HelpView(model: self.model, chrome: self.chrome, webView: webView))
        hostingView.safeAreaRegions = []
        window.contentView = hostingView
        
        webView.navigationDelegate = self.navigationHandler
        self.observers = [
            webView.observe(\.url, options: [.initial, .new]) { [weak self] webView, _ in
                MainActor.assumeIsolated { self?.model.didShow(webView.url) }
            },
            webView.observe(\.canGoBack, options: [.initial, .new]) { [weak self] webView, _ in
                MainActor.assumeIsolated { self?.model.canGoBack = webView.canGoBack }
            },
            webView.observe(\.canGoForward, options: [.initial, .new]) { [weak self] webView, _ in
                MainActor.assumeIsolated { self?.model.canGoForward = webView.canGoForward }
            },
        ]
        
        self.updateStyle()
        self.observeChrome()
    }
    
    
    @available(*, unavailable)
    required init?(coder: NSCoder) {
        
        fatalError("init(coder:) has not been implemented")
    }
    
    
    // MARK: Public Methods
    
    /// Shows the page an anchor names, or the start page if no page has it.
    ///
    /// - Parameter anchor: The anchor name, such as `howto_jump`.
    func show(anchor: String) {
        
        if let url = self.model.book?.url(anchor: anchor) {
            self.load(url)
        } else {
            assertionFailure("No Help page has the anchor \(anchor).")
            self.showStartPage()
        }
        self.showWindow(nil)
    }
    
    
    /// Shows the start page, unless the window already shows a page.
    func show() {
        
        if self.webView.url == nil {
            self.showStartPage()
        }
        self.showWindow(nil)
    }
    
    
    /// Shows a page of the book.
    func show(url: URL) {
        
        self.load(url)
        self.showWindow(nil)
    }
    
    
    /// Shows the window with a search.
    ///
    /// - Parameter query: The words to search for.
    func show(search query: String) {
        
        self.model.query = query
        self.show()
    }
    
    
    // MARK: Private Methods
    
    private func showStartPage() {
        
        guard let url = self.model.book?.startPage.url else { return }
        
        self.load(url)
    }
    
    
    private func load(_ url: URL) {
        
        guard let folder = self.model.book?.folder.deletingLastPathComponent() else { return }
        
        if let current = self.webView.url, current.standardizedFileURL == url.standardizedFileURL { return }
        
        self.webView.loadFileURL(url, allowingReadAccessTo: folder)  // the pages use styles in ../Shared
    }
    
    
    private func observeChrome() {
        
        withObservationTracking {
            _ = self.chrome.revision
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.updateStyle()
                self?.observeChrome()
            }
        }
    }
    
    
    /// Draws the window and the pages in the colors of the window theme.
    private func updateStyle() {
        
        let css = self.chrome.style.map(Self.css(for:)) ?? ""
        
        if let window = self.window {
            window.appearance = self.chrome.style.flatMap { NSAppearance(named: $0.isDark ? .darkAqua : .aqua) }
            window.backgroundColor = self.chrome.style?.background ?? .windowBackgroundColor
        }
        
        // apply to pages to come, and to the page shown now
        let controller = self.webView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.addUserScript(WKUserScript(source: Self.styleScript(css), injectionTime: .atDocumentStart, forMainFrameOnly: true))
        self.webView.evaluateJavaScript(Self.styleScript(css))
    }
    
    
    /// A script that puts a style sheet into the page, replacing the one it put there before.
    ///
    /// The style sheet goes in before the page draws, so it doesn't flash in the system colors,
    /// and moves to the end of the page once the page's own style sheets are in, so its rules win over theirs.
    private static func styleScript(_ css: String) -> String {

        let literal = (try? String(data: JSONEncoder().encode(css), encoding: .utf8)) ?? "\"\""

        return """
            (() => {
                let style = document.getElementById("graupel-theme");
                if (!style) {
                    style = document.createElement("style");
                    style.id = "graupel-theme";
                }
                style.textContent = \(literal);
                const place = () => (document.head ?? document.documentElement).appendChild(style);
                place();
                if (document.readyState === "loading") {
                    document.addEventListener("DOMContentLoaded", place, { once: true });
                }
            })();
            """
    }
    
    
    /// The style sheet that draws a page in the colors of a window theme.
    private static func css(for style: ChromeStyle) -> String {
        
        """
        :root { color-scheme: \(style.isDark ? "dark" : "light"); font-size: 15px; }
        html { background: \(style.background.cssValue); color: \(style.text.cssValue); }
        body { margin-block: 1.25rem 3rem; padding-inline: 2.5rem; }
        a:link, a:visited { color: \(style.accent.cssValue); }
        body > section, article { border-block-start-color: \(style.border.cssValue); }
        code { background: \(style.fill.cssValue); padding: 0.05em 0.3em; border-radius: 4px; }
        pre code { background: none; padding: 0; }
        body > h1::before { display: none; }
        body > a.toc, header a.toc { display: none; }
        """
    }
}


// MARK: - Navigation

extension HelpWindowController {
    
    /// Keeps the window on the book's own pages and opens other links in their apps.
    private final class NavigationHandler: NSObject, WKNavigationDelegate {
        
        unowned let owner: HelpWindowController
        
        
        init(owner: HelpWindowController) {
            
            self.owner = owner
        }
        
        
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            
            guard let url = navigationAction.request.url else { return .cancel }
            
            if url.isFileURL || url.scheme == "about" {
                return .allow
            }
            
            // web, mail and other links open outside the window
            NSWorkspace.shared.open(url)
            return .cancel
        }
    }
}


// MARK: - Window

private final class HelpWindow: NSWindow {
    
    override func cancelOperation(_ sender: Any?) {
        
        self.close()
    }
}


// MARK: - Model

/// The state the Help window's views share.
@MainActor @Observable final class HelpModel {
    
    let book: HelpBook?
    
    /// The page shown now.
    private(set) var page: HelpBook.Page?
    
    /// The words in the search field.
    var query = ""
    
    /// The sections whose pages are listed.
    var expandedSections: Set<String> = []
    
    var canGoBack = false
    var canGoForward = false
    
    @ObservationIgnored var open: (URL) -> Void = { _ in }
    @ObservationIgnored var goBack: () -> Void = {}
    @ObservationIgnored var goForward: () -> Void = {}
    
    
    init(book: HelpBook?) {
        
        self.book = book
    }
    
    
    /// The pages that match the search.
    var results: [HelpBook.Page] {
        
        self.book?.search(self.query) ?? []
    }
    
    
    /// Notes the page the window shows, and lists the pages of its section.
    func didShow(_ url: URL?) {
        
        self.page = url.flatMap { self.book?.page(at: $0) }
        
        if let page = self.page, let section = self.book?.section(of: page) {
            self.expandedSections.insert(section.id)
        }
    }
}


// MARK: - Color

private extension NSColor {
    
    /// The color as a CSS value.
    var cssValue: String {
        
        guard let color = self.usingColorSpace(.sRGB) else { return "inherit" }
        
        return String(format: "rgb(%d %d %d / %.3f)",
                      Int((color.redComponent * 255).rounded()),
                      Int((color.greenComponent * 255).rounded()),
                      Int((color.blueComponent * 255).rounded()),
                      color.alphaComponent)
    }
}
