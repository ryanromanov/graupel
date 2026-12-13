//
//  FlatControls.swift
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

import SwiftUI

// Flat, rounded controls drawn from the window theme, for the Settings window.
//
// They read the chrome from the environment (see `themeTinted()`), and fall back to the system controls
// when the theme can't be read. Corners come from `ChromeStyle.Radius`.

extension View {
    
    /// Draws the toggles and buttons of the view flat, in the window theme.
    func flatControls() -> some View {
        
        self.modifier(FlatControls())
    }
    
    
    /// Draws a row of a list as selected in the window theme's selection color, over the system's highlight.
    func flatRowSelection(_ isSelected: Bool) -> some View {
        
        self.modifier(FlatRowSelection(isSelected: isSelected))
    }
    
    
    /// Frames a list or table with a rounded border of the window theme, in place of the system's frame.
    func flatListFrame() -> some View {
        
        self.modifier(FlatListFrame())
    }
    
    
    /// Draws the selected rows of a table as rounded pills in the window theme's selection color, in place of the system's highlight.
    func flatTableSelection() -> some View {
        
        self.modifier(FlatTableSelection())
    }
    
    
    /// Draws a text field as a rounded field of the window theme.
    func flatTextField() -> some View {
        
        self.modifier(FlatTextField())
    }
    
    
    /// Gives the view a rounded field background of the window theme, without changing its padding.
    func flatFieldBackground() -> some View {
        
        self.modifier(FlatFieldBackground())
    }
    
    
    /// Gives the view the baseline of a line of system text centered in it,
    /// so that a row aligned by baseline centers it on its labels.
    ///
    /// For controls without text, whose baseline would otherwise be their bottom edge or the one of a symbol in them.
    func textBaselineAtCenter() -> some View {
        
        let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let offset = (font.ascender + font.descender) / 2
        
        return self
            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + offset }
            .alignmentGuide(.lastTextBaseline) { $0[VerticalAlignment.center] + offset }
    }
    
    
    /// Draws a table in the window theme: unstriped, in a rounded frame, with rounded selected rows.
    /// Without a theme, the table keeps the system's bordered style.
    ///
    /// - Parameter gridBorder: Whether the system-styled table gets a border in the grid color.
    func flatTable(gridBorder: Bool = true) -> some View {
        
        self.modifier(FlatTable(isList: false, gridBorder: gridBorder))
    }
    
    
    /// Draws a list in the window theme: unstriped, in a rounded frame, with rounded selected rows.
    /// Without a theme, the list keeps the system's bordered style with striped rows.
    func flatList() -> some View {
        
        self.modifier(FlatTable(isList: true, gridBorder: true))
    }
}


private struct FlatTable: ViewModifier {
    
    var isList: Bool
    var gridBorder: Bool
    
    @Environment(\.chromeStyle) private var style
    
    
    func body(content: Content) -> some View {
        
        if self.style != nil {
            content
                .modifier { content in
                    if self.isList {
                        content.listStyle(.inset)
                    } else {
                        content.tableStyle(.inset)
                    }
                }
                .alternatingRowBackgrounds(.disabled)
                .scrollContentBackground(.hidden)
                .flatListFrame()
                .flatTableSelection()
        } else if self.isList {
            content
                .alternatingRowBackgrounds()
                .listStyle(.bordered)
                .border(Color(nsColor: .gridColor))
        } else {
            content
                .tableStyle(.bordered)
                .border(self.gridBorder ? Color(nsColor: .gridColor) : .clear)
        }
    }
}


private struct FlatControls: ViewModifier {
    
    @Environment(\.chromeStyle) private var style
    
    
    func body(content: Content) -> some View {
        
        if let style = self.style {
            content
                .tint(Color(nsColor: style.accent))
                .toggleStyle(CheckboxToggleStyle())
                .buttonStyle(FlatButtonStyle())
                .groupBoxStyle(FlatGroupBoxStyle())
                .scrollContentBackground(.hidden)
                .alternatingRowBackgrounds(.disabled)
        } else {
            content
        }
    }
}


private struct FlatRowSelection: ViewModifier {
    
    var isSelected: Bool
    
    @Environment(\.chromeStyle) private var style
    
    
    func body(content: Content) -> some View {
        
        if let style, self.isSelected {
            content
                .foregroundStyle(Color(nsColor: style.onSelection))
                .listRowBackground(RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous)
                    .fill(Color(nsColor: style.selection))
                    .padding(.horizontal, 6))
        } else {
            content
        }
    }
}


private struct FlatListFrame: ViewModifier {
    
    @Environment(\.chromeStyle) private var style
    
    
    func body(content: Content) -> some View {
        
        let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous)
        
        content
            .clipShape(shape)
            .overlay(shape.strokeBorder(self.style.map { Color(nsColor: $0.border) } ?? Color(nsColor: .separatorColor)))
    }
}


private struct FlatTextField: ViewModifier {
    
    @Environment(\.chromeStyle) private var style
    
    
    func body(content: Content) -> some View {
        
        if let style {
            let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous)
            content
                .textFieldStyle(.plain)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(nsColor: style.fill), in: shape)
                .overlay(shape.strokeBorder(Color(nsColor: style.border)))
        } else {
            content
        }
    }
}


private struct FlatFieldBackground: ViewModifier {
    
    @Environment(\.chromeStyle) private var style
    
    
    func body(content: Content) -> some View {
        
        if let style {
            let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous)
            content
                .padding(.horizontal, 8)
                .background(Color(nsColor: style.fill), in: shape)
                .overlay(shape.strokeBorder(Color(nsColor: style.border)))
        } else {
            content
        }
    }
}


// MARK: - Toggle

struct CheckboxToggleStyle: ToggleStyle {
    
    @Environment(\.chromeStyle) private var style
    @Environment(\.isEnabled) private var isEnabled
    
    
    func makeBody(configuration: Configuration) -> some View {
        
        let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.small, style: .continuous)
        
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                ZStack {
                    if configuration.isOn, let style {
                        shape.fill(Color(nsColor: style.accent))
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Color(nsColor: style.background))
                    } else if let style {
                        shape.fill(Color(nsColor: style.fill))
                        shape.strokeBorder(Color(nsColor: style.border))
                    }
                }
                .frame(width: 14, height: 14)
                // centered on the first line, as it was when the box was centered on a one-line label
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4.4 }

                // a title and a description, as the system checkbox shows them: the description below, smaller
                VStack(alignment: .leading, spacing: 2) {
                    Group(subviews: configuration.label) { subviews in
                        ForEach(subviews.indices, id: \.self) { index in
                            if index == 0 {
                                subviews[index]
                            } else {
                                subviews[index]
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(self.isEnabled ? 1 : 0.4)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}


// MARK: - Group box

struct FlatGroupBoxStyle: GroupBoxStyle {
    
    @Environment(\.chromeStyle) private var style
    
    
    func makeBody(configuration: Configuration) -> some View {
        
        let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.panel, style: .continuous)
        
        VStack(alignment: .leading, spacing: 6) {
            configuration.label
                .font(.headline)
            configuration.content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(self.style.map { Color(nsColor: $0.background) } ?? .clear, in: shape)
        .overlay(shape.strokeBorder(self.style.map { Color(nsColor: $0.border) } ?? .clear))
    }
}


// MARK: - Button

struct FlatButtonStyle: ButtonStyle {
    
    @Environment(\.chromeStyle) private var style
    @Environment(\.isEnabled) private var isEnabled
    
    
    func makeBody(configuration: Configuration) -> some View {
        
        let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous)
        
        configuration.label
            .foregroundStyle(self.style.map { Color(nsColor: $0.text) } ?? .primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(self.style.map { Color(nsColor: $0.fill) } ?? .clear, in: shape)
            .overlay(shape.strokeBorder(self.style.map { Color(nsColor: $0.border) } ?? .clear))
            .opacity(self.isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
    }
}


// MARK: - Menu and segmented pickers

/// One choice of a flat picker.
enum FlatChoice<Value: Hashable> {
    
    case item(Value, Text)
    case divider
}


/// A menu to choose a value, drawn as a rounded field.
struct FlatMenu<Value: Hashable>: View {
    
    var title: LocalizedStringResource?
    @Binding var selection: Value
    var choices: [FlatChoice<Value>]
    
    @Environment(\.chromeStyle) private var style
    @Environment(\.isEnabled) private var isEnabled
    
    
    init(_ title: LocalizedStringResource? = nil, selection: Binding<Value>, choices: [FlatChoice<Value>]) {
        
        self.title = title
        self._selection = selection
        self.choices = choices
    }
    
    
    var body: some View {
        
        let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous)
        
        Menu {
            Picker(selection: $selection) {
                ForEach(self.choices.indices, id: \.self) { index in
                    switch self.choices[index] {
                        case .item(let value, let label): label.tag(value)
                        case .divider: Divider()
                    }
                }
            } label: {
                if let title { Text(title) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack(spacing: 8) {
                self.currentLabel
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(self.style.map { Color(nsColor: $0.secondaryText) } ?? .secondary)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(self.style.map { Color(nsColor: $0.fill) } ?? .clear, in: shape)
            .overlay(shape.strokeBorder(self.style.map { Color(nsColor: $0.border) } ?? .clear))
            .contentShape(shape)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .foregroundStyle(self.style.map { Color(nsColor: $0.text) } ?? .primary)
        .opacity(self.isEnabled ? 1 : 0.4)
        .fixedSize()
        .accessibilityLabel(self.title.map { Text($0) } ?? Text(verbatim: ""))
    }
    
    
    private var currentLabel: Text {
        
        for case .item(let value, let label) in self.choices where value == self.selection {
            return label
        }
        return Text(verbatim: "")
    }
}


/// A row of options to choose one from, drawn as a rounded group.
struct FlatSegmented<Value: Hashable>: View {
    
    var title: LocalizedStringResource
    @Binding var selection: Value
    var options: [(Value, Text)]
    
    @Environment(\.chromeStyle) private var style
    
    
    init(_ title: LocalizedStringResource, selection: Binding<Value>, options: [(Value, Text)]) {
        
        self.title = title
        self._selection = selection
        self.options = options
    }
    
    
    var body: some View {
        
        let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous)
        
        HStack(spacing: 0) {
            ForEach(self.options.indices, id: \.self) { index in
                let (value, label) = self.options[index]
                let isSelected = (value == self.selection)
                
                Button {
                    self.selection = value
                } label: {
                    label
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .foregroundStyle(self.color(isSelected: isSelected))
                        .background(isSelected ? self.selectionColor : .clear)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(self.style.map { Color(nsColor: $0.border) } ?? .clear))
        .fixedSize()
        .accessibilityRepresentation {
            Picker(selection: $selection) {
                ForEach(self.options.indices, id: \.self) { index in
                    self.options[index].1.tag(self.options[index].0)
                }
            } label: {
                Text(self.title)
            }
            .pickerStyle(.segmented)
        }
    }
    
    
    private var selectionColor: Color {
        
        self.style.map { Color(nsColor: $0.selection) } ?? Color(nsColor: .selectedContentBackgroundColor)
    }
    
    
    private func color(isSelected: Bool) -> Color {
        
        guard let style else { return isSelected ? .primary : .secondary }
        
        return Color(nsColor: isSelected ? style.onSelection : style.secondaryText)
    }
}


// MARK: - Stepper

/// A pair of small arrow buttons to step a value, drawn as one rounded control.
struct FlatStepper<Value: Strideable & Comparable>: View where Value.Stride: SignedNumeric & Comparable {
    
    @Binding var value: Value
    var bounds: ClosedRange<Value>
    var step: Value.Stride
    
    @Environment(\.chromeStyle) private var style
    
    
    init(value: Binding<Value>, in bounds: ClosedRange<Value>, step: Value.Stride) {
        
        self._value = value
        self.bounds = bounds
        self.step = step
    }
    
    
    var body: some View {
        
        if let style {
            let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.control, style: .continuous)
            
            VStack(spacing: 0) {
                self.arrow("chevron.up", enabled: self.value < self.bounds.upperBound, by: self.step)
                Rectangle().fill(Color(nsColor: style.border)).frame(height: 1)
                self.arrow("chevron.down", enabled: self.value > self.bounds.lowerBound, by: -self.step)
            }
            .frame(width: 20, height: 24)
            .background(Color(nsColor: style.fill), in: shape)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color(nsColor: style.border)))
            // the arrow symbols have a text baseline near the top, which would drop the stepper and its field
            // below the label of a row aligned by baseline
            .textBaselineAtCenter()
            .accessibilityRepresentation {
                Stepper(value: $value, in: self.bounds, step: self.step) { EmptyView() }
            }
        } else {
            Stepper(value: $value, in: self.bounds, step: self.step) { EmptyView() }
        }
    }
    
    
    private func arrow(_ name: String, enabled: Bool, by delta: Value.Stride) -> some View {
        
        Button {
            self.value = min(max(self.value.advanced(by: delta), self.bounds.lowerBound), self.bounds.upperBound)
        } label: {
            Image(systemName: name)
                .font(.system(size: 7, weight: .bold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color(nsColor: self.style?.secondaryText ?? .secondaryLabelColor))
        .opacity(enabled ? 1 : 0.35)
        .disabled(!enabled)
    }
}


/// A text field for a number with a flat stepper next to it.
struct FlatValueStepper<F: ParseableFormatStyle>: View where F.FormatInput == Double, F.FormatOutput == String {
    
    @Binding var value: Double
    var bounds: ClosedRange<Double>
    var step: Double
    var format: F
    
    @Environment(\.layoutDirection) private var layoutDirection
    
    
    var body: some View {
        
        HStack(spacing: 4) {
            TextField(value: $value, format: self.format, label: EmptyView.init)
                .monospacedDigit()
                .multilineTextAlignment(self.layoutDirection == .rightToLeft ? .leading : .trailing)
                .flatTextField()
                .frame(width: 64)
            FlatStepper(value: $value, in: self.bounds, step: self.step)
        }
        .fixedSize()
    }
}



// MARK: - Radio Group

/// A group of radio buttons, drawn in the window theme.
struct FlatRadioGroup<Value: Hashable>: View {
    
    var title: LocalizedStringResource
    @Binding var selection: Value
    var options: [(Value, Text)]
    var isHorizontal = false
    
    @Environment(\.chromeStyle) private var style
    
    
    init(_ title: LocalizedStringResource, selection: Binding<Value>, options: [(Value, Text)], isHorizontal: Bool = false) {
        
        self.title = title
        self._selection = selection
        self.options = options
        self.isHorizontal = isHorizontal
    }
    
    
    var body: some View {
        
        if let style {
            let layout = self.isHorizontal ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 16))
                                           : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            
            layout {
                ForEach(self.options.indices, id: \.self) { index in
                    let (value, label) = self.options[index]
                    let isSelected = (value == self.selection)
                    
                    Button {
                        self.selection = value
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(isSelected ? Color(nsColor: style.accent) : Color(nsColor: style.fill))
                                .overlay(Circle().strokeBorder(Color(nsColor: style.border)))
                                .overlay {
                                    if isSelected {
                                        Circle().fill(.white).frame(width: 6, height: 6)
                                    }
                                }
                                .frame(width: 16, height: 16)
                            label
                                .foregroundStyle(Color(nsColor: style.text))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .accessibilityRepresentation { self.picker.pickerStyle(.radioGroup) }
        } else if self.isHorizontal {
            self.picker.pickerStyle(.radioGroup).horizontalRadioGroupLayout()
        } else {
            self.picker.pickerStyle(.radioGroup)
        }
    }
    
    
    private var picker: some View {
        
        Picker(selection: $selection) {
            ForEach(self.options.indices, id: \.self) { index in
                self.options[index].1.tag(self.options[index].0)
            }
        } label: {
            Text(self.title)
        }
        .labelsHidden()
    }
}


// MARK: - Slider

/// A slider with a thin track and a light knob, drawn in the window theme.
struct FlatSlider: View {
    
    @Binding var value: Double
    var bounds: ClosedRange<Double>
    
    @Environment(\.chromeStyle) private var style
    
    private static let knobSize: CGFloat = 16
    
    
    init(value: Binding<Double>, in bounds: ClosedRange<Double>) {
        
        self._value = value
        self.bounds = bounds
    }
    
    
    var body: some View {
        
        if let style {
            GeometryReader { geometry in
                let travel = max(geometry.size.width - Self.knobSize, 1)
                let span = self.bounds.upperBound - self.bounds.lowerBound
                let fraction = ((self.value - self.bounds.lowerBound) / span).clamped(to: 0...1)
                
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(nsColor: style.border))
                        .frame(height: 4)
                    Capsule()
                        .fill(Color(nsColor: style.accent))
                        .frame(width: travel * fraction + Self.knobSize / 2, height: 4)
                    Circle()
                        .fill(Color(white: 0.97))
                        .overlay(Circle().strokeBorder(Color(nsColor: style.secondaryText).opacity(0.6)))
                        .shadow(color: Color(nsColor: style.text).opacity(0.25), radius: 1.5, y: 1)
                        .frame(width: Self.knobSize, height: Self.knobSize)
                        .offset(x: travel * fraction)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    let position = ((drag.location.x - Self.knobSize / 2) / travel).clamped(to: 0...1)
                    self.value = self.bounds.lowerBound + position * span
                })
            }
            .frame(height: 20)
            .accessibilityRepresentation { Slider(value: $value, in: self.bounds) }
        } else {
            Slider(value: $value, in: self.bounds)
        }
    }
}



// MARK: - Table Selection

private struct FlatTableSelection: ViewModifier {
    
    @Environment(\.chromeStyle) private var style
    
    
    func body(content: Content) -> some View {
        
        if let style {
            content.background(TableSelectionHook(style: style))
        } else {
            content
        }
    }
}


/// Finds the table view that a SwiftUI `Table` is built on, and draws its selection itself, because `Table` ignores `listRowBackground`.
private struct TableSelectionHook: NSViewRepresentable {
    
    var style: ChromeStyle
    
    
    func makeNSView(context: Context) -> HookView {
        
        let view = HookView()
        view.style = self.style
        return view
    }
    
    
    func updateNSView(_ view: HookView, context: Context) {
        
        view.style = self.style
        view.scheduleRefresh()
    }
    
    
    final class HookView: NSView {
        
        var style: ChromeStyle?
        
        private weak var table: NSTableView?
        private var observers: [any NSObjectProtocol] = []
        private var monitor: Any?
        private var responderObservation: NSKeyValueObservation?
        private var drawObserver: CFRunLoopObserver?
        private weak var editingField: NSTextField?
        private var isRefreshScheduled = false
        private var editorObservations: [ObjectIdentifier: [NSKeyValueObservation]] = [:]

        deinit {

            self.observers.forEach(NotificationCenter.default.removeObserver)
            self.monitor.map(NSEvent.removeMonitor)
            self.drawObserver.map { CFRunLoopObserverInvalidate($0) }
        }
        
        
        override func viewDidMoveToWindow() {
            
            super.viewDidMoveToWindow()
            
            // wait for SwiftUI to add the table next to this view
            DispatchQueue.main.async { [weak self] in
                self?.attach()
            }
        }
        
        
        private func attach() {
            
            guard self.table == nil, self.window != nil else { return }
            
            var ancestor = self.superview
            while let view = ancestor {
                if let table = view.firstDescendant(ofType: NSTableView.self) {
                    self.table = table
                    break
                }
                ancestor = view.superview
            }
            
            guard let table else { return }
            
            table.postsFrameChangedNotifications = true
            for name in [NSTableView.selectionDidChangeNotification, NSView.frameDidChangeNotification] {
                self.observers.append(NotificationCenter.default.addObserver(forName: name, object: table, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.scheduleRefresh() }
                })
            }
            if let clipView = table.enclosingScrollView?.contentView {
                clipView.postsBoundsChangedNotifications = true
                self.observers.append(NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: clipView, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.scheduleRefresh() }
                })
            }
            // style the field editor as soon as it takes focus, before it is drawn
            self.responderObservation = self.window?.observe(\.firstResponder, options: [.new]) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.styleEditor() }
            }

            // the table resets the editor to the system's dark text background when the editing row changes,
            // after the responder change, so style it again right before each pass draws the window
            let drawObserver = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, 0) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.styleEditor() }
            }
            CFRunLoopAddObserver(CFRunLoopGetMain(), drawObserver, .commonModes)
            self.drawObserver = drawObserver
            
            // SwiftUI's table doesn't post the selection notification for clicks, so refresh after the events that change it
            // (only for the events of its own window, as every table of the app has its own monitor)
            self.monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp, .keyDown, .keyUp]) { [weak self] event in
                MainActor.assumeIsolated {
                    guard let self, event.window === self.window else { return }
                    self.scheduleRefresh()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.scheduleRefresh() }
                }
                return event
            }
            self.refresh()
            
            // the rows may not exist yet
            for delay in [0.2, 0.6, 1.5] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.refresh() }
            }
        }
        
        
        /// Sets the background of the editable fields in advance, because the field editor takes its background from the field and would flash the system's dark box.
        private func prepareFields(in rowViews: [NSTableRowView]) {
            
            guard let style = self.style else { return }
            
            var queue: [NSView] = rowViews
            while !queue.isEmpty {
                let view = queue.removeFirst()
                if let field = view as? NSTextField, field.isEditable {
                    field.backgroundColor = style.fill
                    // the rounded editing box marks the focus in place of the system's ring
                    field.focusRingType = .none

                    // create the window's shared field editor now, or its first use shows the system's dark box
                    if let editor = field.window?.fieldEditor(true, for: field) as? NSTextView {
                        self.style(editor)
                    }
                } else {
                    queue.append(contentsOf: view.subviews)
                }
            }
        }
        
        
        /// Colors the field editor of a cell of the table while it is being edited,
        /// and puts a rounded box behind its field in place of the system's square dark box.
        private func styleEditor() {

            guard let style = self.style,
                  let table = self.table,
                  let editor = table.window?.firstResponder as? NSTextView,
                  editor.isFieldEditor,
                  editor.isDescendant(of: table)  // SwiftUI's editor has its own delegate, not the field
            else { return self.setEditingField(nil) }

            self.style(editor)

            var ancestor = editor.superview
            while let view = ancestor, !(view is NSTextField) {
                ancestor = view.superview
            }
            self.setEditingField(ancestor as? NSTextField)

            if let layer = self.editingField?.layer, layer.backgroundColor != style.fill.cgColor {
                layer.backgroundColor = style.fill.cgColor
                layer.cornerRadius = ChromeStyle.Radius.control
                layer.cornerCurve = .continuous
            }
        }


        /// Keeps the editor from drawing a box of its own: its box would be square, so the field's layer draws a rounded one.
        /// The color is cleared too, as editing turns the background on again and the table resets the color to the system's dark one.
        private static func clearBackground(of editor: NSTextView) {

            // set only what differs, as setting fires the observations again
            if editor.drawsBackground { editor.drawsBackground = false }
            if editor.backgroundColor != .clear { editor.backgroundColor = .clear }
        }


        /// Moves the rounded editing box to the given field.
        private func setEditingField(_ field: NSTextField?) {

            guard field !== self.editingField else { return }

            self.editingField?.layer?.backgroundColor = nil
            self.editingField = field
            field?.wantsLayer = true
        }


        private func style(_ editor: NSTextView) {

            guard let style = self.style else { return }

            // the table and the editing setup change the background in the middle of a click, sometimes right before a draw,
            // so put it back the moment it changes
            if self.editorObservations[ObjectIdentifier(editor)] == nil {
                self.editorObservations[ObjectIdentifier(editor)] = [
                    editor.observe(\.backgroundColor) { editor, _ in MainActor.assumeIsolated { Self.clearBackground(of: editor) } },
                    editor.observe(\.drawsBackground) { editor, _ in MainActor.assumeIsolated { Self.clearBackground(of: editor) } },
                ]
            }

            // set only what differs, as this also runs before every draw while editing
            Self.clearBackground(of: editor)
            if editor.textColor != style.text { editor.textColor = style.text }
            // the shortcut field hides the caret on purpose while it waits for keys
            if editor.insertionPointColor.alphaComponent > 0, editor.insertionPointColor != style.accent {
                editor.insertionPointColor = style.accent
            }
            // tint the selected text with the accent, as the selection color is the one of the selected row behind the field
            let highlight = style.accent.withAlphaComponent(0.4)
            if editor.selectedTextAttributes[.backgroundColor] as? NSColor != highlight {
                editor.selectedTextAttributes = [.backgroundColor: highlight, .foregroundColor: style.text]
            }
        }
        
        
        /// Refreshes once on the next pass of the run loop, however many times it's asked until then.
        func scheduleRefresh() {
            
            guard !self.isRefreshScheduled else { return }
            
            self.isRefreshScheduled = true
            DispatchQueue.main.async { [weak self] in
                self?.isRefreshScheduled = false
                self?.refresh()
            }
        }
        
        
        func refresh() {
            
            guard let table else { return }
            
            table.selectionHighlightStyle = .none
            
            // only the rows on screen: the others have no row views, or ones the table will reuse and refresh on scroll
            let visibleRows = table.rows(in: table.visibleRect)
            let rows = (visibleRows.location..<(visibleRows.location + visibleRows.length))
                .compactMap { row in table.rowView(atRow: row, makeIfNecessary: false).map { (row, $0) } }
            
            self.prepareFields(in: rows.map(\.1))
            self.styleEditor()
            
            let radius = ChromeStyle.Radius.control
            
            for (row, rowView) in rows {
                
                let pill = rowView.subviews.lazy.compactMap { $0 as? PillView }.first ?? {
                    let pill = PillView()
                    rowView.addSubview(pill, positioned: .below, relativeTo: nil)
                    return pill
                }()
                
                pill.frame = rowView.bounds.insetBy(dx: 4, dy: 1)
                pill.layer?.cornerRadius = radius
                pill.layer?.backgroundColor = self.style?.selection.cgColor
                pill.isHidden = !table.selectedRowIndexes.contains(row)
            }
        }
    }
    
    
    /// The rounded fill behind a selected row.
    private final class PillView: NSView {
        
        override init(frame frameRect: NSRect) {
            
            super.init(frame: frameRect)
            self.wantsLayer = true
            self.layer?.cornerCurve = .continuous
        }
        
        
        required init?(coder: NSCoder) {
            
            fatalError("init(coder:) has not been implemented")
        }
        
        
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}


private extension NSView {
    
    /// Returns the first view of the type in the view's subtree, breadth first.
    func firstDescendant<T: NSView>(ofType type: T.Type) -> T? {
        
        var queue = self.subviews
        while !queue.isEmpty {
            let view = queue.removeFirst()
            if let match = view as? T { return match }
            queue.append(contentsOf: view.subviews)
        }
        return nil
    }
}
