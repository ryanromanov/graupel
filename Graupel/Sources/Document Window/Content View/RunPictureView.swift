//
//  RunPictureView.swift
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

import SwiftUI
import AppKit
import Defaults
import WebKit

/// A picture a program drew, as large as fits, with its buttons to the right.
struct RunPictureView: View {
    
    /// The space around and between the parts.
    private static let spacing: Double = 8
    private static let buttonSize: Double = 18
    
    let picture: RunPicture
    @Binding var pictures: RunPictures
    let style: ChromeStyle?
    
    /// The height of the view, and the most width it may take, including its buttons.
    let height: Double
    let maxWidth: Double
    
    @AppStorage(.runPictureLayout) private var layout: RunPictureLayout
    
    @State private var aspectRatio = 1.6
    @State private var failure: String?
    
    
    var body: some View {
        
        let size = self.pictureSize
        
        HStack(alignment: .top, spacing: Self.spacing) {
            Group {
                if let failure {
                    Text(failure)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    RunPictureWebView(picture: self.picture, aspectRatio: $aspectRatio, failure: $failure, open: self.openInBrowser)
                        .clipShape(RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous)
                                .strokeBorder(self.style.map { Color(nsColor: $0.border) } ?? Color(nsColor: .separatorColor))
                        }
                }
            }
            .frame(width: size.width, height: size.height)
            
            self.buttons
        }
        .padding(Self.spacing)
        .onChange(of: self.picture) { self.failure = nil }
    }
    
    
    /// The buttons in a column, or all in one menu if the panel is too low for that.
    private var buttons: some View {
        
        ViewThatFits(in: .vertical) {
            VStack(spacing: 6) {
                if self.pictures.files.count > 1 {
                    Menu {
                        self.picturePicker
                    } label: {
                        Label(String(localized: "Choose Picture", table: "Run", comment: "menu button; the program drew several pictures"), systemImage: "photo.on.rectangle")
                    }
                    .help(String(localized: "Choose which picture to show", table: "Run", comment: "tooltip"))
                }
                
                Menu {
                    self.layoutPicker
                } label: {
                    Label(String(localized: "Picture Position", table: "Run", comment: "menu button"),
                          systemImage: (self.layout == .besideOutput) ? "rectangle.split.2x1" : "rectangle")
                }
                .help(String(localized: "Show the picture beside the output or instead of it", table: "Run", comment: "tooltip"))
                
                self.openButton
                    .help(String(localized: "Open the picture in your web browser", table: "Run", comment: "tooltip"))
                self.hideButton
                    .help(String(localized: "Hide the picture", table: "Run", comment: "tooltip"))
            }
            .labelStyle(.iconOnly)
            
            Menu {
                if self.pictures.files.count > 1 {
                    self.picturePicker
                }
                self.layoutPicker
                Divider()
                self.openButton
                self.hideButton
            } label: {
                Label(String(localized: "Picture", table: "Run"), systemImage: "ellipsis.circle")
                    .labelStyle(.iconOnly)
            }
        }
        .menuStyle(.button)
        .buttonStyle(.plain)  // a borderless menu would be darker than a borderless button
        .menuIndicator(.hidden)
        .foregroundStyle(.secondary)
        .frame(width: Self.buttonSize)
        .frame(maxHeight: max(self.height - 2 * Self.spacing, 1), alignment: .top)
    }
    
    
    private var picturePicker: some View {
        
        Picker(String(localized: "Picture", table: "Run"), selection: self.selection) {
            ForEach(self.pictures.files) { file in
                Text(file.url.lastPathComponent).tag(file.url)
            }
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }
    
    
    private var layoutPicker: some View {
        
        Picker(String(localized: "Picture Position", table: "Run", comment: "menu button"), selection: $layout) {
            Text("Beside Output", tableName: "Run", comment: "position of the picture").tag(RunPictureLayout.besideOutput)
            Text("Instead of Output", tableName: "Run", comment: "position of the picture").tag(RunPictureLayout.insteadOfOutput)
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }
    
    
    private var openButton: some View {
        
        Button(String(localized: "Open in Browser", table: "Run", comment: "button"), systemImage: "arrow.up.forward.square", action: self.openInBrowser)
    }
    
    
    private var hideButton: some View {
        
        Button(String(localized: "Hide Picture", table: "Run", comment: "button"), systemImage: "xmark") {
            self.pictures.isHidden = true
        }
    }
    
    
    private var selection: Binding<URL> {
        
        Binding {
            self.picture.url
        } set: {
            self.pictures.selectedURL = $0
        }
    }
    
    
    /// The size of the picture: as high as the panel, unless it would be too wide.
    private var pictureSize: CGSize {
        
        let maxHeight = max(self.height - 2 * Self.spacing, 1)
        let maxWidth = max(self.maxWidth - 3 * Self.spacing - Self.buttonSize, 1)
        let width = min(maxHeight * self.aspectRatio, maxWidth)
        
        return CGSize(width: width, height: width / self.aspectRatio)
    }
    
    
    private func openInBrowser() {
        
        // not the app for SVG files, which may be an editor, such as Graupel
        guard
            let webURL = URL(string: "https://example.com"),
            let browserURL = NSWorkspace.shared.urlForApplication(toOpen: webURL)
        else {
            NSWorkspace.shared.open(self.picture.url)
            return
        }
        
        NSWorkspace.shared.open([self.picture.url], withApplicationAt: browserURL, configuration: NSWorkspace.OpenConfiguration())
    }
}


/// The picture itself.
///
/// It's a web view rather than an image view, because that shows the titles of a picture's parts, such as the value of
/// a point, when the pointer rests on them. A picture can come from any program, so its scripts don't run and it can't
/// load anything from the network or from other files.
struct RunPictureWebView: NSViewRepresentable {
    
    let picture: RunPicture
    @Binding var aspectRatio: Double
    @Binding var failure: String?
    var open: () -> Void
    
    
    /// Makes the picture fill the view. Without a view box, it would keep its own size.
    ///
    /// This is the app's own script, in a world of its own; the scripts of the picture don't run.
    static let fitScript = """
        (() => {
            const svg = document.documentElement;
            if (!(svg instanceof SVGSVGElement)) { return; }
            if (!svg.hasAttribute('viewBox')) {
                let width = svg.width.baseVal, height = svg.height.baseVal;
                const isRelative = length => length.unitType === SVGLength.SVG_LENGTHTYPE_PERCENTAGE;
                if (isRelative(width) || isRelative(height)) {
                    const box = svg.getBBox();
                    svg.setAttribute('viewBox', [box.x, box.y, box.width, box.height].join(' '));
                } else {
                    svg.setAttribute('viewBox', [0, 0, width.value, height.value].join(' '));
                }
            }
            svg.style.setProperty('width', '100%', 'important');
            svg.style.setProperty('height', '100%', 'important');
        })();
        """
    
    /// The ratio of the picture's width to its height, or 0 if the file isn't a picture.
    static let aspectRatioScript = """
        (() => {
            const box = document.documentElement.viewBox?.baseVal;
            return (box && box.width > 0 && box.height > 0) ? box.width / box.height : 0;
        })();
        """
    
    /// Blocks everything but the picture's own file and the images inside it.
    static let blockingRules = """
        [
            { "trigger": { "url-filter": ".*" }, "action": { "type": "block" } },
            { "trigger": { "url-filter": "^file:" }, "action": { "type": "ignore-previous-rules" } },
            { "trigger": { "url-filter": "^data:" }, "action": { "type": "ignore-previous-rules" } }
        ]
        """
    
    
    func makeCoordinator() -> Coordinator {
        
        Coordinator()
    }
    
    
    func makeNSView(context: Context) -> PictureWebView {
        
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.userContentController.addUserScript(WKUserScript(source: Self.fitScript, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient))
        
        let webView = PictureWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        
        return webView
    }
    
    
    func updateNSView(_ webView: PictureWebView, context: Context) {
        
        webView.open = self.open
        webView.setAccessibilityLabel(self.picture.url.lastPathComponent)
        
        let coordinator = context.coordinator
        coordinator.didLoad = { aspectRatio in
            if aspectRatio > 0 {
                self.aspectRatio = min(max(aspectRatio, 0.1), 10)
            } else {
                self.failure = String(localized: "Graupel can’t show “\(self.picture.url.lastPathComponent)”.", table: "Run")
            }
        }
        coordinator.load(self.picture, in: webView)
    }
    
    
    static func dismantleNSView(_ webView: PictureWebView, coordinator: Coordinator) {
        
        coordinator.cancel()
        webView.stopLoading()
    }
    
    
    // MARK: -
    
    @MainActor final class Coordinator: NSObject, WKNavigationDelegate {
        
        /// Called with the picture's aspect ratio, or 0 if it can't be shown.
        var didLoad: (Double) -> Void = { _ in }
        
        private var picture: RunPicture?
        private var loadTask: Task<Void, Never>?
        private var hasRules = false
        
        
        /// Loads the picture, unless it's shown already.
        func load(_ picture: RunPicture, in webView: WKWebView) {
            
            guard picture != self.picture else { return }
            
            self.picture = picture
            self.loadTask?.cancel()
            self.loadTask = Task { [weak self, weak webView] in
                if self?.hasRules == false {
                    // never load a picture that could reach the network
                    guard let rules = try? await WKContentRuleListStore.default().compileContentRuleList(
                        forIdentifier: "RunPicture", encodedContentRuleList: RunPictureWebView.blockingRules)
                    else {
                        self?.didLoad(0)
                        return
                    }
                    guard let self, self.hasRules == false else { return }
                    webView?.configuration.userContentController.add(rules)
                    self.hasRules = true
                }
                
                guard !Task.isCancelled else { return }
                
                webView?.loadFileURL(picture.url, allowingReadAccessTo: picture.url)
            }
        }
        
        
        func cancel() {
            
            self.loadTask?.cancel()
        }
        
        
        // MARK: Navigation Delegate
        
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            
            // only the picture itself: not its links, nor files dropped on it
            (navigationAction.navigationType == .other || navigationAction.navigationType == .reload)
                && navigationAction.request.url?.standardizedFileURL == self.picture?.url.standardizedFileURL ? .allow : .cancel
        }
        
        
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            
            Task {
                let value = try? await webView.evaluateJavaScript(RunPictureWebView.aspectRatioScript, in: nil, contentWorld: .defaultClient)
                self.didLoad(value as? Double ?? 0)
            }
        }
        
        
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            
            self.didFail(error)
        }
        
        
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            
            self.didFail(error)
        }
        
        
        private func didFail(_ error: any Error) {
            
            // a newer picture took the place of this one
            guard (error as? URLError)?.code != .cancelled else { return }
            
            self.didLoad(0)
        }
    }
}


/// A web view that opens its picture elsewhere with a double click.
final class PictureWebView: WKWebView {
    
    var open: () -> Void = { }
    
    
    override func mouseDown(with event: NSEvent) {
        
        if event.clickCount == 2 {
            self.open()
        } else {
            super.mouseDown(with: event)
        }
    }
}
