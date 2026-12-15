//
//  HelpBookTests.swift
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
import Testing
@testable import Graupel

struct HelpBookTests {
    
    private let book = HelpBook()
    
    
    @Test func load() throws {
        
        let book = try #require(self.book)
        
        #expect(book.startPage.title == "Graupel User Guide")
        #expect(book.pages.count > 50)
        #expect(book.sections.count == 11)
        #expect(book.sections.allSatisfy { !$0.pages.isEmpty })
        #expect(book.sections.first?.title == "Work with documents")
    }
    
    
    @Test func everyTableOfContentsLinkHasAPage() throws {
        
        let book = try #require(self.book)
        let source = try String(contentsOf: book.folder.appending(path: "toc.html"), encoding: .utf8)
        let links = source.matches(of: #/<a href="pgs/#).count
        
        #expect(book.sections.map(\.pages.count).reduce(0, +) == links)
    }
    
    
    @Test func anchors() throws {
        
        let book = try #require(self.book)
        
        // the first anchor of a page names the page
        let jump = try #require(book.url(anchor: "howto_jump"))
        #expect(jump.lastPathComponent == "howto_jump.html")
        #expect(jump.fragment == nil)
        
        // a later anchor marks a section merged into the page
        let merged = try #require(book.url(anchor: "inconsistent_line_endings"))
        #expect(merged.lastPathComponent == "about_line_endings.html")
        #expect(merged.fragment == "inconsistent_line_endings")
        #expect(book.page(at: merged)?.title == book.page(at: try #require(book.url(anchor: "about_line_endings")))?.title)
        
        #expect(book.url(anchor: "no_such_anchor") == nil)
    }
    
    
    @Test func section() throws {
        
        let book = try #require(self.book)
        let page = try #require(book.url(anchor: "howto_jump").flatMap(book.page(at:)))
        
        #expect(book.section(of: page)?.title == "View document details")
        #expect(book.section(of: book.startPage) == nil)
    }
    
    
    @Test func search() throws {
        
        let book = try #require(self.book)
        
        #expect(book.search("regular expression").first?.title == "Regular expressions")
        #expect(book.search("  ").isEmpty)
        #expect(book.search("zzqqxx").isEmpty)
        
        // every word must be on the page
        let both = book.search("boreas outline")
        #expect(!both.isEmpty)
        #expect(both.allSatisfy { page in
            let text = ([page.title, page.searchText] + page.keywords).joined(separator: " ").lowercased()
            return text.contains("boreas") && text.contains("outline")
        })
        
        // case doesn't matter
        #expect(book.search("REGULAR").map(\.url) == book.search("regular").map(\.url))
    }
}
