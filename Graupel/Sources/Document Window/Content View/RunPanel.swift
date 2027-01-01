//
//  RunPanel.swift
//
//  CotEditor
//  https://coteditor.com
//
//  Created by ryanromanov on 2026-11-08.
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

import SwiftUI
import AppKit
import Defaults

/// The panel below the editor that shows a run's output, takes its input, and stops it.
struct RunPanel: View {
    
    let controller: RunController
    var run: () -> Void
    var hide: () -> Void
    var open: (RunOutputLink) -> Void
    var pictureDidAppear: () -> Void
    
    @State private var input = ""
    @State private var chrome = WindowChrome()
    @AppStorage(.runPictureLayout) private var pictureLayout: RunPictureLayout
    
    
    var body: some View {
        
        let session = self.controller.currentSession
        
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if self.controller.sessions.isEmpty {
                    Text(String(localized: "Run", table: "Run", comment: "title of the Run panel"))
                        .font(.callout.monospaced())
                        .lineLimit(1)
                } else {
                    // a tab for the run of each file
                    ScrollView(.horizontal) {
                        HStack(spacing: 2) {
                            ForEach(self.controller.sessions) { tabSession in
                                RunTab(session: tabSession,
                                       isSelected: tabSession === session && self.controller.notice == nil,
                                       style: self.chrome.style,
                                       select: { self.controller.select(tabSession) },
                                       close: { self.controller.close(tabSession) })
                            }
                        }
                    }
                    .scrollIndicators(.never)
                    .padding(.leading, -6)
                }
                
                Spacer(minLength: 0)
                
                if let session, self.controller.notice == nil, session.pictures.current != nil {
                    if session.pictures.isHidden {
                        Button {
                            session.pictures.isHidden = false
                            session.pictures.isInFront = true
                        } label: {
                            Label(String(localized: "Show Picture", table: "Run", comment: "button"), systemImage: "photo")
                                .labelStyle(.titleAndIcon)
                                .font(.callout)
                                .foregroundStyle(self.chrome.style.map { Color(nsColor: $0.text) } ?? .primary)
                                .padding(.horizontal, 8)
                                .frame(height: 20)
                                .overlay {
                                    RoundedRectangle(cornerRadius: ChromeStyle.Radius.control + 1, style: .continuous)
                                        .strokeBorder(self.chrome.style.map { Color(nsColor: $0.border) } ?? Color(nsColor: .separatorColor))
                                }
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .fixedSize()
                        .help(String(localized: "Show the picture the program drew", table: "Run", comment: "tooltip"))
                    } else if self.pictureLayout == .insteadOfOutput {
                        RunPictureSwitch(isPicture: Bindable(session).pictures.isInFront, style: self.chrome.style)
                    }
                }
                
                if let session {
                    RunStatusView(session: session)
                }
                
                Button(String(localized: "RunPanel.run.button", defaultValue: "Run", table: "Run", comment: "button that runs the document (verb)"), systemImage: "play.fill", action: self.run)
                    .help(String(localized: "Save and run the document (Command-R)", table: "Run", comment: "tooltip"))
                Button(String(localized: "Stop", table: "Run", comment: "button"), systemImage: "stop.fill") {
                    self.controller.stop()
                }
                .help(String(localized: "Stop the program (Command-Period)", table: "Run", comment: "tooltip"))
                .disabled(!self.controller.isRunning)
                Button(String(localized: "Clear", table: "Run", comment: "button"), systemImage: "trash") {
                    self.controller.clear()
                }
                .help(String(localized: "Clear the output", table: "Run", comment: "tooltip"))
                .disabled(session == nil && self.controller.notice == nil)
                Button(String(localized: "Hide", table: "Run", comment: "button"), systemImage: "chevron.down", action: self.hide)
                    .help(String(localized: "Hide the Run panel", table: "Run", comment: "tooltip"))
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            
            Divider()
            
            if let notice = self.controller.notice {
                Text(notice)
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else if let session {
                self.content(of: session)
            } else {
                Text("Press Command-R to save and run the document. Its output appears here.", tableName: "Run")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            
            if let session, session.isRunning {
                Divider()
                TextField(String(localized: "Input", table: "Run", comment: "placeholder"), text: $input)
                    .textFieldStyle(.plain)
                    .font(.body.monospaced())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .onSubmit {
                        session.send(self.input)
                        self.input = ""
                    }
                    .help(String(localized: "Text to send to the program; press Return to send it", table: "Run", comment: "tooltip"))
            }
        }
        .chromeSurface(system: .background)
        .onChange(of: session?.pictures.isHidden == false && session?.pictures.current != nil) { _, isShown in
            if isShown {
                self.pictureDidAppear()
            }
        }
    }
    
    
    /// The output of a run and the picture it drew, if any.
    private func content(of session: RunSession) -> some View {
        
        let picture = session.pictures.isHidden ? nil : session.pictures.current
        let isBeside = (self.pictureLayout == .besideOutput)
        
        return GeometryReader { proxy in
            HStack(spacing: 0) {
                if picture == nil || isBeside || !session.pictures.isInFront {
                    RunOutputView(session: session,
                                  chunkCount: session.droppedChunkCount + session.chunks.count,
                                  clearCount: session.clearCount,
                                  open: self.open)
                    // -> Another run's output starts over in a view of its own.
                    .id(ObjectIdentifier(session))
                }
                
                if let picture, isBeside || session.pictures.isInFront {
                    if isBeside {
                        Divider()
                    }
                    RunPictureView(picture: picture,
                                   pictures: Bindable(session).pictures,
                                   style: self.chrome.style,
                                   height: proxy.size.height,
                                   maxWidth: proxy.size.width * (isBeside ? 0.65 : 1))  // leave room for the output
                    .frame(maxWidth: isBeside ? nil : .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
        }
    }
}


/// The switch between a run's output and its picture, if the picture takes the place of the output.
private struct RunPictureSwitch: View {
    
    @Binding var isPicture: Bool
    let style: ChromeStyle?
    
    
    var body: some View {
        
        HStack(spacing: 0) {
            self.segment(String(localized: "Output", table: "Run", comment: "accessibility label"), isPicture: false)
            self.segment(String(localized: "Picture", table: "Run"), isPicture: true)
        }
        .padding(1)
        .overlay {
            RoundedRectangle(cornerRadius: ChromeStyle.Radius.control + 1, style: .continuous)
                .strokeBorder(self.style.map { Color(nsColor: $0.border) } ?? Color(nsColor: .separatorColor))
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
    }
    
    
    private func segment(_ title: String, isPicture: Bool) -> some View {
        
        let isSelected = (self.isPicture == isPicture)
        let color: Color = isSelected
            ? self.style.map { Color(nsColor: $0.onSelection) } ?? .primary
            : self.style.map { Color(nsColor: $0.secondaryText) } ?? .secondary
        let fill: Color = isSelected
            ? self.style.map { Color(nsColor: $0.selection) } ?? Color(nsColor: .unemphasizedSelectedContentBackgroundColor)
            : .clear
        
        return Button {
            self.isPicture = isPicture
        } label: {
            Text(title)
                .font(.callout)
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .frame(height: 18)
                .background(fill, in: RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}


/// The tab of a run: how it's going, the file's name, and a button to close it.
private struct RunTab: View {
    
    let session: RunSession
    let isSelected: Bool
    let style: ChromeStyle?
    var select: () -> Void
    var close: () -> Void
    
    @State private var isHovered = false
    
    
    var body: some View {
        
        let color: Color = if self.isSelected {
            self.style.map { Color(nsColor: $0.onSelection) } ?? .primary
        } else if self.isHovered {
            self.style.map { Color(nsColor: $0.text) } ?? .primary
        } else {
            self.style.map { Color(nsColor: $0.secondaryText) } ?? .secondary
        }
        let fill: Color = if self.isSelected {
            self.style.map { Color(nsColor: $0.selection) } ?? Color(nsColor: .unemphasizedSelectedContentBackgroundColor)
        } else if self.isHovered {
            self.style.map { Color(nsColor: $0.fill) } ?? Color(nsColor: .quaternaryLabelColor)
        } else {
            .clear
        }
        
        HStack(spacing: 6) {
            RunTabIcon(state: self.session.state, color: color)
                .frame(width: 12)
            Text(self.session.fileURL.lastPathComponent)
                .foregroundStyle(color)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 0)
            Button(String(localized: "Close", table: "Run", comment: "button; closes the tab of a run"), systemImage: "xmark", action: self.close)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .imageScale(.small)
                .foregroundStyle(color)
                .opacity(self.isSelected || self.isHovered ? 1 : 0)
                .help(String(localized: "Close the tab and stop its program", table: "Run", comment: "tooltip"))
        }
        .padding(.leading, 8)
        .padding(.trailing, 4)
        .frame(width: 130, height: 22)
        .background(fill, in: RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: self.select)
        .onHover { self.isHovered = $0 }
        .help(self.session.commandLine)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(self.session.fileURL.lastPathComponent)
        .accessibilityAddTraits(self.isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, self.select)
    }
}


/// How a run is going, as a small symbol in its tab.
private struct RunTabIcon: View {
    
    let state: RunSession.State
    let color: Color
    
    
    var body: some View {
        
        switch self.state {
            case .running:
                ProgressView()
                    .controlSize(.mini)
                    .accessibilityLabel(String(localized: "Running", table: "Run"))
            case .finished(status: 0):
                Image(systemName: "checkmark")
                    .imageScale(.small)
                    .foregroundStyle(self.color)
                    .accessibilityLabel(String(localized: "Finished", table: "Run", comment: "accessibility label; the run ended without an error"))
            case .stopped:
                Image(systemName: "stop.fill")
                    .imageScale(.small)
                    .foregroundStyle(self.color)
                    .accessibilityLabel(String(localized: "Stopped", table: "Run", comment: "accessibility label; the user stopped the run"))
            case .finished, .killed, .failed:
                Image(systemName: "exclamationmark.circle.fill")
                    .imageScale(.small)
                    .foregroundStyle(.red)
                    .accessibilityLabel(String(localized: "Ended with an error", table: "Run", comment: "accessibility label"))
        }
    }
}


/// How the run is going: running, or how it ended and how long it took.
private struct RunStatusView: View {
    
    let session: RunSession
    
    
    var body: some View {
        
        switch self.session.state {
            case .running:
                HStack(spacing: 4) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Running", tableName: "Run")
                        .foregroundStyle(.secondary)
                }
            case .finished(status: 0):
                Text("Finished in \(self.time)", tableName: "Run")
                    .foregroundStyle(.secondary)
            case .finished(let status):
                Text("Ended with status \(status) after \(self.time)", tableName: "Run")
                    .foregroundStyle(.red)
            case .stopped:
                Text("Stopped after \(self.time)", tableName: "Run")
                    .foregroundStyle(.secondary)
            case .killed(let signal):
                Text("Ended by signal \(signal) after \(self.time)", tableName: "Run")
                    .foregroundStyle(.red)
            case .failed(let message):
                Text("Couldn’t start: \(message)", tableName: "Run")
                    .foregroundStyle(.red)
                    .lineLimit(1)
                    .help(message)
        }
    }
    
    
    private var time: String {
        
        let seconds = Double(self.session.duration?.components.seconds ?? 0)
            + Double(self.session.duration?.components.attoseconds ?? 0) / 1e18
        
        return (seconds < 60)
            ? String(localized: "\(seconds.formatted(.number.precision(.fractionLength(2)))) s", table: "Run", comment: "duration in seconds")
            : Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
    }
}


/// The output of a run, in a text view that grows as output arrives.
private struct RunOutputView: NSViewRepresentable {
    
    let session: RunSession
    
    /// The number of chunks the session has produced, so that the view updates when output arrives.
    let chunkCount: Int
    let clearCount: Int
    var open: (RunOutputLink) -> Void
    
    
    final class Coordinator: NSObject, NSTextViewDelegate {
        
        var sessionID: UUID?
        var clearCount = 0
        
        /// The number of the session's chunks that the text view shows, counting the dropped ones.
        var shownChunkCount = 0
        
        /// Where the text that hasn't been checked for links starts; only complete lines are checked.
        var uncheckedLocation = 0
        
        var open: (RunOutputLink) -> Void = { _ in }
        
        
        func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
            
            guard let url = link as? URL, let location = RunOutputLink(url: url) else { return false }
            
            self.open(location)
            return true
        }
    }
    
    
    /// The stream a run of output text came from.
    fileprivate static let streamKey = NSAttributedString.Key("GraupelRunStream")
    
    
    func makeCoordinator() -> Coordinator {
        
        Coordinator()
    }
    
    
    func makeNSView(context: Context) -> NSScrollView {
        
        let scrollView = NSTextView.scrollableTextView()
        let textView = scrollView.documentView as! NSTextView
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.font = .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        textView.textContainerInset = NSSize(width: 6, height: 6)
        textView.setAccessibilityLabel(String(localized: "Output", table: "Run", comment: "accessibility label"))
        // links keep the color of their text, so that a location in an error stays red
        textView.linkTextAttributes = [.underlineStyle: NSUnderlineStyle.single.rawValue, .cursor: NSCursor.pointingHand]
        textView.delegate = context.coordinator
        
        return scrollView
    }
    
    
    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        
        guard let textView = scrollView.documentView as? NSTextView,
              let textStorage = textView.textStorage
        else { return }
        
        let coordinator = context.coordinator
        coordinator.open = self.open
        
        // start over for another run, after Clear, or when output was dropped before it was shown
        if coordinator.sessionID != self.session.id || coordinator.clearCount != self.clearCount
            || coordinator.shownChunkCount < self.session.droppedChunkCount
        {
            textStorage.setAttributedString(NSAttributedString())
            coordinator.sessionID = self.session.id
            coordinator.clearCount = self.clearCount
            coordinator.shownChunkCount = self.session.droppedChunkCount
            coordinator.uncheckedLocation = 0
        }
        
        let newChunks = self.session.chunks.dropFirst(coordinator.shownChunkCount - self.session.droppedChunkCount)
        
        guard !newChunks.isEmpty else { return }
        
        let isAtEnd = scrollView.documentVisibleRect.maxY >= textView.bounds.maxY - 8
        let font = textView.font ?? .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        
        textStorage.beginEditing()
        for chunk in newChunks {
            let color: NSColor = switch chunk.stream {
                case .output: .textColor
                case .error: .systemRed
                case .input: (scrollView.window as? DocumentWindow)?.chrome?.style?.accent ?? .controlAccentColor
            }
            textStorage.append(NSAttributedString(string: chunk.text, attributes: [.font: font, .foregroundColor: color,
                                                                                    Self.streamKey: chunk.stream == .error]))
        }
        // keep about as much as the session does
        let excess = textStorage.length - RunSession.outputLimit
        if excess > 0 {
            textStorage.deleteCharacters(in: NSRange(location: 0, length: excess))
            coordinator.uncheckedLocation = max(coordinator.uncheckedLocation - excess, 0)
        }
        self.addLinks(to: textStorage, coordinator: coordinator)
        textStorage.endEditing()
        
        coordinator.shownChunkCount = self.session.droppedChunkCount + self.session.chunks.count
        
        if isAtEnd {
            textView.scrollToEndOfDocument(nil)
        }
    }
    
    
    /// Makes the file locations in the complete lines that arrived into links.
    private func addLinks(to textStorage: NSTextStorage, coordinator: Coordinator) {
        
        let string = textStorage.string as NSString
        let lastNewline = string.range(of: "\n", options: .backwards)
        
        guard lastNewline.location != NSNotFound, lastNewline.location >= coordinator.uncheckedLocation else { return }
        
        let checkedRange = NSRange(coordinator.uncheckedLocation..<lastNewline.upperBound)
        let directory = self.session.fileURL.deletingLastPathComponent()
        
        string.enumerateSubstrings(in: checkedRange, options: [.byLines, .substringNotRequired]) { _, lineRange, _, _ in
            let line = string.substring(with: lineRange)
            let isError = (textStorage.attribute(Self.streamKey, at: lineRange.location, effectiveRange: nil) as? Bool) ?? false
            
            for (range, link) in RunOutputLink.links(in: line, isError: isError, directory: directory, runFileURL: self.session.fileURL) {
                textStorage.addAttribute(.link, value: link.url, range: NSRange(location: lineRange.location + range.location, length: range.length))
            }
        }
        
        coordinator.uncheckedLocation = lastNewline.upperBound
    }
}
