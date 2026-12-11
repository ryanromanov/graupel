//
//  NSMenu.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2024-05-24.
//
//  ---------------------------------------------------------------------------
//
//  © 2024 1024jp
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

extension NSMenu {
    
    /// Recursively updates all submenus.
    final func updateAll() {
        
        self.update()
        for item in self.items {
            item.submenu?.updateAll()
        }
    }
}


extension NSEvent.SpecialKey {
    
    var string: String {
        
        String(self.unicodeScalar)
    }
}


// MARK: - Duplicate checkmarks

extension NSMenu {
    
    /// Keeps SwiftUI's menus from marking the chosen item twice.
    ///
    /// In macOS 27, SwiftUI gives the checked item of a picker or toggle in a menu a checkmark image,
    /// marked to be shown, next to the check that AppKit already draws for the item's state.
    /// This hides the image of checked items when one of SwiftUI's menus opens, so only the standard check is left.
    @MainActor static func hideDuplicateCheckmarksInSwiftUIMenus() {
        
        guard #available(macOS 27, *) else { return }
        
        NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { notification in
            MainActor.assumeIsolated {
                guard
                    let menu = notification.object as? NSMenu,
                    NSStringFromClass(type(of: menu)).hasPrefix("SwiftUI.")
                else { return }
                
                for item in menu.items where item.state == .on && item.image != nil {
                    item.preferredImageVisibility = .hidden
                }
            }
        }
    }
}
