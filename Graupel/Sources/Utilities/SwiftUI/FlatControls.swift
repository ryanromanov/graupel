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
    
    
    /// Draws a text field as a rounded field of the window theme.
    func flatTextField() -> some View {
        
        self.modifier(FlatTextField())
    }
    
    
    /// Groups the view on a rounded panel of the window theme.
    func flatCard() -> some View {
        
        self.modifier(FlatCard())
    }
}


private struct FlatControls: ViewModifier {
    
    @Environment(\.chromeStyle) private var style
    
    
    func body(content: Content) -> some View {
        
        if self.style != nil {
            content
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


private struct FlatCard: ViewModifier {
    
    @Environment(\.chromeStyle) private var style
    
    
    func body(content: Content) -> some View {
        
        if let style {
            let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.panel, style: .continuous)
            content
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(nsColor: style.sidebar), in: shape)
                .overlay(shape.strokeBorder(Color(nsColor: style.border)))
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


// MARK: - Toggle

struct CheckboxToggleStyle: ToggleStyle {
    
    @Environment(\.chromeStyle) private var style
    @Environment(\.isEnabled) private var isEnabled
    
    
    func makeBody(configuration: Configuration) -> some View {
        
        let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.small, style: .continuous)
        
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 7) {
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
                
                configuration.label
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
