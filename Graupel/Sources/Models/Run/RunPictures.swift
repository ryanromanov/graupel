//
//  RunPictures.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by ryanromanov on 2027-01-01.
//
//  ---------------------------------------------------------------------------
//
//  © 2027 CotEditor Project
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

/// A picture a program drew: an SVG file in the folder it ran in.
struct RunPicture: Equatable, Identifiable, Sendable {
    
    var url: URL
    
    /// When the file was written, so that a view showing it notices that a later run drew it again.
    var modificationDate: Date
    
    var id: URL  { self.url }
}


/// The pictures of a run, and how the user chose to see them.
struct RunPictures: Equatable, Sendable {
    
    /// The pictures, in the order of their names.
    private(set) var files: [RunPicture] = []
    
    /// The picture the user chose. It's kept while a run doesn't draw it, so that it returns with the next one that does.
    var selectedURL: URL?
    
    /// Whether the user hid the pictures of this file's runs.
    var isHidden = false
    
    /// Whether the picture is in front, if it takes the place of the output.
    var isInFront = true
    
    /// The picture to show.
    var current: RunPicture?  { self.files.first { $0.url == self.selectedURL } ?? self.files.first }
    
    
    /// Takes the pictures of a run that ended.
    ///
    /// - Parameters:
    ///   - files: The pictures the run drew.
    ///   - succeeded: Whether the run ended without an error. If it didn't, its output is in front, so that the
    ///                message isn't behind the picture.
    mutating func update(files: [RunPicture], succeeded: Bool) {
        
        self.files = files
        self.isInFront = succeeded
    }
}


/// The SVG files in a folder at one moment, to find out later which ones a program wrote.
struct RunPictureSnapshot: Sendable {
    
    private struct Stamp: Equatable {
        
        var modificationDate: Date
        var size: Int
    }
    
    
    let directoryURL: URL
    
    private let stamps: [URL: Stamp]
    
    
    /// Notes the SVG files directly in the folder.
    init(directoryURL: URL) {
        
        self.directoryURL = directoryURL
        self.stamps = Self.stamps(in: directoryURL)
    }
    
    
    /// The pictures created or rewritten since, in the order of their names.
    func changedPictures() -> [RunPicture] {
        
        Self.stamps(in: self.directoryURL)
            .filter { $0.value.size > 0 && self.stamps[$0.key] != $0.value }
            .map { RunPicture(url: $0.key, modificationDate: $0.value.modificationDate) }
            .sorted { $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending }
    }
    
    
    private static func stamps(in directoryURL: URL) -> [URL: Stamp] {
        
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: directoryURL, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)) ?? []
        
        return urls
            .filter { $0.pathExtension.lowercased() == "svg" }
            .reduce(into: [:]) { stamps, url in
                guard
                    let values = try? url.resourceValues(forKeys: keys),
                    values.isRegularFile == true,
                    let date = values.contentModificationDate
                else { return }
                
                stamps[url] = Stamp(modificationDate: date, size: values.fileSize ?? 0)
            }
    }
}
