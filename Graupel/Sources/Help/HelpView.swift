//
//  HelpView.swift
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

import SwiftUI
import WebKit

/// The content of the Help window.
struct HelpView: View {
    
    let model: HelpModel
    let chrome: WindowChrome
    let webView: WKWebView
    
    
    var body: some View {
        
        HStack(spacing: 0) {
            HelpSidebar(model: self.model, chrome: self.chrome)
            
            VStack(spacing: 0) {
                HelpTopBar(model: self.model, chrome: self.chrome)
                WebView(webView: self.webView)
            }
        }
        .ignoresSafeArea()
    }
}


// MARK: - Sidebar

/// The search field and the table of contents, or the search results while there is a search.
private struct HelpSidebar: View {
    
    static let width: Double = 250
    
    @Bindable var model: HelpModel
    let chrome: WindowChrome
    
    
    var body: some View {
        
        let style = self.chrome.style
        
        VStack(alignment: .leading, spacing: 0) {
            HelpSearchField(query: self.$model.query, style: style)
                .padding(.horizontal, 10)
                .padding(.top, 44)  // below the window buttons
                .padding(.bottom, 8)
            
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    if self.model.query.trimmingCharacters(in: .whitespaces).isEmpty {
                        self.contents(style: style)
                    } else {
                        self.results(style: style)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.automatic)
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .background(style.map { Color(nsColor: $0.sidebar) } ?? Color(nsColor: .underPageBackgroundColor))
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(style.map { Color(nsColor: $0.border) } ?? Color(nsColor: .separatorColor))
                .frame(width: 1)
        }
    }
    
    
    @ViewBuilder private func contents(style: ChromeStyle?) -> some View {
        
        if let book = self.model.book {
            self.row(book.startPage, title: String(localized: "Welcome", table: "HelpWindow", comment: "the start page in the table of contents"), indent: 0, style: style)
            
            ForEach(book.sections) { section in
                let isExpanded = self.model.expandedSections.contains(section.id)
                
                Button {
                    if isExpanded {
                        self.model.expandedSections.remove(section.id)
                    } else {
                        self.model.expandedSections.insert(section.id)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .rotationEffect(.degrees(isExpanded ? 90 : 0))
                            .frame(width: 12)
                            .foregroundStyle(style.map { Color(nsColor: $0.secondaryText) } ?? .secondary)
                        Text(section.title)
                            .fontWeight(isExpanded ? .semibold : .regular)
                    }
                    .rowFrame()
                }
                .buttonStyle(RowStyle(isSelected: false, style: style))
                .accessibilityValue(isExpanded
                                    ? String(localized: "expanded", table: "HelpWindow", comment: "accessibility value of an open section")
                                    : String(localized: "collapsed", table: "HelpWindow", comment: "accessibility value of a closed section"))
                
                if isExpanded {
                    ForEach(section.pages) { page in
                        self.row(page, indent: 16, style: style)
                    }
                }
            }
        }
    }
    
    
    @ViewBuilder private func results(style: ChromeStyle?) -> some View {
        
        let results = self.model.results
        
        if results.isEmpty {
            Text("No Results", tableName: "HelpWindow", comment: "shown when a Help search finds no pages")
                .foregroundStyle(style.map { Color(nsColor: $0.secondaryText) } ?? .secondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 20)
        } else {
            ForEach(results) { page in
                self.row(page, indent: 0, style: style)
            }
        }
    }
    
    
    private func row(_ page: HelpBook.Page, title: String? = nil, indent: Double, style: ChromeStyle?) -> some View {
        
        let isSelected = (page.url == self.model.page?.url)
        
        return Button {
            self.model.open(page.url)
        } label: {
            Text(title ?? page.title)
                .padding(.leading, indent)
                .rowFrame()
        }
        .buttonStyle(RowStyle(isSelected: isSelected, style: style))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}


private extension View {
    
    func rowFrame() -> some View {
        
        self
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
    }
}


/// A row of the sidebar: plain text, the selected one on the theme's selection color.
private struct RowStyle: ButtonStyle {
    
    let isSelected: Bool
    let style: ChromeStyle?
    
    
    func makeBody(configuration: Configuration) -> some View {
        
        configuration.label
            .foregroundStyle(self.style.map { Color(nsColor: self.isSelected ? $0.onSelection : $0.text) } ?? .primary)
            .background(self.isSelected ? self.selection : .clear,
                        in: RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous))
    }
    
    
    private var selection: Color {
        
        self.style.map { Color(nsColor: $0.selection) } ?? Color(nsColor: .selectedContentBackgroundColor)
    }
}


/// The search field at the top of the sidebar.
private struct HelpSearchField: View {
    
    @Binding var query: String
    let style: ChromeStyle?
    
    @FocusState private var isFocused: Bool
    
    
    var body: some View {
        
        HStack(spacing: 5) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(self.secondary)
            TextField(String(localized: "Search Help", table: "HelpWindow", comment: "placeholder of the search field"), text: self.$query)
                .textFieldStyle(.plain)
                .focused(self.$isFocused)
                .onExitCommand { self.query = "" }
            if !self.query.isEmpty {
                Button {
                    self.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(self.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Clear", table: "HelpWindow", comment: "button to clear the search field"))
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(self.style.map { Color(nsColor: $0.fill) } ?? Color(nsColor: .quaternarySystemFill),
                    in: RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous))
        .background {
            // ⌘F puts the cursor in the field
            Button("") { self.isFocused = true }
                .keyboardShortcut("f", modifiers: .command)
                .hidden()
        }
    }
    
    
    private var secondary: Color {
        
        self.style.map { Color(nsColor: $0.secondaryText) } ?? .secondary
    }
}


// MARK: - Top Bar

/// The back and forward buttons and the page's title, in the title bar.
private struct HelpTopBar: View {
    
    let model: HelpModel
    let chrome: WindowChrome
    
    
    var body: some View {
        
        let style = self.chrome.style
        
        HStack(spacing: 4) {
            Button(String(localized: "Back", table: "HelpWindow", comment: "button"), systemImage: "chevron.left", action: self.model.goBack)
                .keyboardShortcut("[", modifiers: .command)
                .disabled(!self.model.canGoBack)
                .opacity(self.model.canGoBack ? 1 : 0.4)
            Button(String(localized: "Forward", table: "HelpWindow", comment: "button"), systemImage: "chevron.right", action: self.model.goForward)
                .keyboardShortcut("]", modifiers: .command)
                .disabled(!self.model.canGoForward)
                .opacity(self.model.canGoForward ? 1 : 0.4)
            
            Text(self.model.page?.title ?? "")
                .fontWeight(.semibold)
                .lineLimit(1)
                .foregroundStyle(style.map { Color(nsColor: $0.text) } ?? .primary)
                .padding(.leading, 10)
            
            Spacer(minLength: 0)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .font(.body)
        .foregroundStyle(style.map { Color(nsColor: $0.secondaryText) } ?? .secondary)
        .padding(.horizontal, 16)
        .frame(height: 46)
        .background(style.map { Color(nsColor: $0.background) } ?? Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(style.map { Color(nsColor: $0.border) } ?? Color(nsColor: .separatorColor))
                .frame(height: 1)
        }
    }
}


// MARK: - Web View

private struct WebView: NSViewRepresentable {
    
    let webView: WKWebView
    
    
    func makeNSView(context: Context) -> WKWebView {
        
        self.webView
    }
    
    
    func updateNSView(_ nsView: WKWebView, context: Context) { }
}
