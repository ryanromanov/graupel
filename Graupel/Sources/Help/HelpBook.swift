//
//  HelpBook.swift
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

import Foundation

/// Graupel's Help pages, read from the help book in the app bundle.
///
/// Graupel shows the pages in its own Help window instead of the system's Help viewer,
/// so it reads the table of contents, the pages' titles and keywords, and their anchors itself.
struct HelpBook: Sendable {
    
    /// A page of the book.
    struct Page: Identifiable, Hashable, Sendable {
        
        /// The page's location.
        var url: URL
        
        /// The page's title.
        var title: String
        
        /// The search terms the page lists in its `keywords` meta tag.
        var keywords: [String]
        
        /// The page's text, without markup, in lowercase for searching.
        var searchText: String
        
        var id: URL { self.url }
    }
    
    
    /// A group of pages in the table of contents.
    struct Section: Identifiable, Hashable, Sendable {
        
        var title: String
        var pages: [Page]
        
        var id: String { self.title }
    }
    
    
    /// The folder holding the book's pages for the current language, with the shared styles one level up.
    let folder: URL
    
    /// The start page.
    let startPage: Page
    
    /// The groups of the table of contents, in order.
    let sections: [Section]
    
    /// Every page of the book, including those not in the table of contents.
    let pages: [Page]
    
    /// The pages by anchor name, with the anchor as the fragment if it isn't at the top of its page.
    let anchors: [String: URL]
    
    
    /// The book in the app, read the first time it's needed.
    static let main = HelpBook()
    
    
    // MARK: Lifecycle
    
    /// Reads the help book in a bundle.
    ///
    /// - Parameter bundle: The bundle containing `Graupel.help`.
    init?(bundle: Bundle = .main) {
        
        guard
            let bookURL = bundle.url(forResource: "Graupel", withExtension: "help"),
            let book = Bundle(url: bookURL),
            let startURL = book.url(forResource: "Graupel", withExtension: "html")
        else { return nil }
        
        self.init(folder: startURL.deletingLastPathComponent())
    }
    
    
    /// Reads the book in a folder that contains `Graupel.html`, `toc.html` and `pgs`.
    ///
    /// - Parameter folder: The language folder of the book.
    init?(folder: URL) {
        
        let startURL = folder.appending(path: "Graupel.html")
        guard let startPage = Self.page(at: startURL) else { return nil }
        
        let pageFolder = folder.appending(path: "pgs", directoryHint: .isDirectory)
        let pageURLs = (try? FileManager.default.contentsOfDirectory(at: pageFolder, includingPropertiesForKeys: nil)) ?? []
        var pages: [URL: Page] = [startURL.standardizedFileURL: startPage]
        var anchors: [String: URL] = [:]
        for url in pageURLs where url.pathExtension == "html" {
            guard let source = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let url = url.standardizedFileURL
            pages[url] = Self.page(at: url, source: source)
            for (index, name) in Self.anchorNames(in: source).enumerated() {
                // the first anchor names the page; later ones mark sections merged into it
                anchors[name] = (index == 0) ? url : URL(string: "#" + name, relativeTo: url)?.absoluteURL
            }
        }
        
        self.folder = folder
        self.startPage = startPage
        self.pages = pages.values.sorted(using: KeyPathComparator(\.title))
        self.anchors = anchors
        self.sections = Self.sections(in: folder.appending(path: "toc.html"), pages: pages)
    }
    
    
    // MARK: Public Methods
    
    /// The location of the page an anchor names.
    ///
    /// - Parameter anchor: The anchor name the app uses, such as `howto_jump`.
    /// - Returns: The page's location, with a fragment if the anchor marks a section of it.
    func url(anchor: String) -> URL? {
        
        self.anchors[anchor]
    }
    
    
    /// The page at a location, ignoring any fragment.
    func page(at url: URL) -> Page? {
        
        let key = Self.pageKey(url)
        
        return self.pages.first { Self.pageKey($0.url) == key }
    }
    
    
    /// The section of the table of contents that lists a page.
    func section(of page: Page) -> Section? {
        
        self.sections.first { $0.pages.contains { $0.url == page.url } }
    }
    
    
    /// The pages that match a search, best first.
    ///
    /// Every word must appear in the page. A page ranks higher when the words are in its title, then its keywords.
    ///
    /// - Parameter query: The words to search for.
    /// - Returns: The matching pages.
    func search(_ query: String) -> [Page] {
        
        let words = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }
        
        return self.pages
            .compactMap { page -> (Page, Int)? in
                let title = page.title.lowercased()
                let keywords = page.keywords.joined(separator: " ").lowercased()
                var score = 0
                for word in words {
                    if title.contains(word) {
                        score += 100
                    } else if keywords.contains(word) {
                        score += 10
                    } else if page.searchText.contains(word) {
                        score += 1
                    } else {
                        return nil
                    }
                }
                return (page, score)
            }
            .sorted { ($0.1, $1.0.title) > ($1.1, $0.0.title) }
            .map(\.0)
    }
    
    
    // MARK: Private Methods
    
    /// The location of a page without its fragment, for comparing.
    private static func pageKey(_ url: URL) -> String {
        
        url.standardizedFileURL.path(percentEncoded: false)
    }
    
    
    private static func page(at url: URL, source: String? = nil) -> Page? {
        
        guard let source = source ?? (try? String(contentsOf: url, encoding: .utf8)) else { return nil }
        
        let title = source.firstMatch(of: #/<title>([^<]*)</title>/#).map { Self.decode(String($0.1)) } ?? url.deletingPathExtension().lastPathComponent
        let keywords = source.firstMatch(of: #/<meta name="keywords" content="([^"]*)"/#)
            .map { Self.decode(String($0.1)).split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } } ?? []
        let body = source.firstMatch(of: #/(?s)<body[^>]*>(.*)</body>/#).map { String($0.1) } ?? source
        let text = Self.decode(body.replacing(#/<[^>]+>/#, with: " "))
            .replacing(#/\s+/#, with: " ")
            .lowercased()
        
        return Page(url: url.standardizedFileURL, title: title, keywords: keywords, searchText: text)
    }
    
    
    /// The names of the `<a name>` anchors in a page, in order.
    private static func anchorNames(in source: String) -> [String] {
        
        source.matches(of: #/<a name="([^"]+)"/#).map { String($0.1) }
    }
    
    
    /// Reads the groups of the table of contents.
    private static func sections(in tocURL: URL, pages: [URL: Page]) -> [Section] {
        
        guard let source = try? String(contentsOf: tocURL, encoding: .utf8) else { return [] }
        
        let base = tocURL.deletingLastPathComponent()
        
        return source.matches(of: #/(?s)<details>\s*<summary>([^<]*)</summary>(.*?)</details>/#).map { match in
            let links = String(match.2).matches(of: #/<a href="([^"]+)">/#).compactMap { link in
                pages[base.appending(path: String(link.1)).standardizedFileURL]
            }
            return Section(title: Self.decode(String(match.1)), pages: links)
        }
    }
    
    
    /// Replaces the character references the pages use.
    private static func decode(_ string: String) -> String {
        
        string
            .replacing("&lt;", with: "<")
            .replacing("&gt;", with: ">")
            .replacing("&quot;", with: "\"")
            .replacing("&nbsp;", with: " ")
            .replacing("&amp;", with: "&")
    }
}
