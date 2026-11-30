//
//  DirectoryDocument+Actions.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by 1024jp on 2024-05-07.
//
//  ---------------------------------------------------------------------------
//
//  © 2024-2026 1024jp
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

extension DirectoryDocument {
    
    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        
        switch item.action {
            case #selector(saveAs):
                // prevent file document from being moved out of the folder
                return false
                
            case #selector(navigateBackDocumentHistory):
                return self.documentHistory.canNavigate(forward: false)
                
            case #selector(navigateForwardDocumentHistory):
                return self.documentHistory.canNavigate(forward: true)
                
            default:
                return super.validateUserInterfaceItem(item)
        }
    }
    
    
    // MARK: Directory Document Actions
    
    /// Navigates to the previous document history item.
    @objc func navigateBackDocumentHistory(_ sender: Any?) {
        
        guard let historyItem = self.documentHistory.nextItem(forward: false) else { return }
        
        Task {
            await self.openDocumentHistoryItem(historyItem)
        }
    }
    
    
    /// Navigates to the forward document history item.
    @objc func navigateForwardDocumentHistory(_ sender: Any?) {
        
        guard let historyItem = self.documentHistory.nextItem(forward: true) else { return }
        
        Task {
            await self.openDocumentHistoryItem(historyItem)
        }
    }
    
    
    /// Jumps to a document in the document history.
    @objc func jumpDocumentHistory(_ sender: NSMenuItem) {
        
        guard
            let index = sender.representedObject as? Int,
            let historyItem = self.documentHistory.item(at: index)
        else { return }
        
        Task {
            await self.openDocumentHistoryItem(historyItem)
        }
    }
}
