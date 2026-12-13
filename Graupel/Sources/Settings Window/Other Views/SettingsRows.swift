//
//  SettingsRows.swift
//
//  Graupel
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

/// A group of settings rows in an outlined rounded card, with an optional header above it.
struct SettingsSection<Content: View>: View {

    var title: Text?
    @ViewBuilder var content: Content

    @Environment(\.chromeStyle) private var style


    init(_ title: Text? = nil, @ViewBuilder content: () -> Content) {

        self.title = title
        self.content = content()
    }


    var body: some View {

        let shape = RoundedRectangle(cornerRadius: ChromeStyle.Radius.panel, style: .continuous)
        let hairline = self.style.map { Color(nsColor: $0.border) } ?? Color(nsColor: .separatorColor)

        VStack(alignment: .leading, spacing: 6) {
            if let title {
                title
                    .fontWeight(.semibold)
                    .padding(.leading, 12)
                    .accessibilityAddTraits(.isHeader)
            }

            VStack(spacing: 0) {
                Group(subviews: self.content) { subviews in
                    ForEach(subviews.indices, id: \.self) { index in
                        if index > 0 {
                            hairline
                                .frame(height: 1)
                                .padding(.horizontal, 12)
                                .accessibilityHidden(true)
                        }
                        subviews[index]
                    }
                }
            }
            .overlay(shape.strokeBorder(hairline))
        }
    }
}


/// A settings row: the label at the leading edge, an optional description under it, and the control at the trailing edge.
struct SettingsRow<Control: View>: View {

    var title: Text
    var description: Text?
    @ViewBuilder var control: Control


    init(_ title: Text, description: Text? = nil, @ViewBuilder control: () -> Control) {

        self.title = title
        self.description = description
        self.control = control()
    }


    @Environment(\.isEnabled) private var isEnabled


    var body: some View {

        HStack(alignment: .center, spacing: 16) {
            SettingsRowLabel(title: self.title, description: self.description)
                .opacity(self.isEnabled ? 1 : 0.5)
                .accessibilityHidden(true)

            Spacer(minLength: 0)

            self.control
                .accessibilityElement(children: .contain)
                .accessibilityLabel(self.title)
                .accessibilityHint(self.description ?? Text(verbatim: ""))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minHeight: 38)
    }
}


/// A settings row with the label and description above a control that takes the full width, such as a long text field.
struct SettingsStackedRow<Control: View>: View {

    var title: Text
    var description: Text?
    @ViewBuilder var control: Control

    @Environment(\.isEnabled) private var isEnabled


    init(_ title: Text, description: Text? = nil, @ViewBuilder control: () -> Control) {

        self.title = title
        self.description = description
        self.control = control()
    }


    var body: some View {

        VStack(alignment: .leading, spacing: 8) {
            SettingsRowLabel(title: self.title, description: self.description)
                .opacity(self.isEnabled ? 1 : 0.5)
                .accessibilityHidden(true)

            self.control
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(self.title)
                .accessibilityHint(self.description ?? Text(verbatim: ""))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}


/// The title of a settings row with its description under it.
private struct SettingsRowLabel: View {

    var title: Text
    var description: Text?


    var body: some View {

        VStack(alignment: .leading, spacing: 2) {
            self.title
                .fixedSize(horizontal: false, vertical: true)
            if let description {
                description
                    .font(.callout)
                    .foregroundStyle(.primary.opacity(0.65))  // darker than .secondary, for a contrast of at least 3.5
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}


extension SettingsRow where Control == SettingsSwitch {

    /// A row with an on-off switch.
    init(_ title: Text, description: Text? = nil, isOn: Binding<Bool>) {

        self.init(title, description: description) { SettingsSwitch(isOn: isOn) }
    }
}


/// A flat on-off switch in the window theme.
struct SettingsSwitch: View {

    @Binding var isOn: Bool

    @Environment(\.chromeStyle) private var style
    @Environment(\.isEnabled) private var isEnabled


    var body: some View {

        Button {
            withAnimation(.easeOut(duration: 0.15)) {
                self.isOn.toggle()
            }
        } label: {
            ZStack(alignment: self.isOn ? .trailing : .leading) {
                Capsule()
                    .fill(self.isOn ? self.accent : self.fill)
                Capsule()
                    .strokeBorder(self.isOn ? .clear : (self.style.map { Color(nsColor: $0.border) } ?? .clear))
                Circle()
                    .fill(self.isOn ? self.knobOn : self.knobOff)
                    .padding(3)
            }
            .frame(width: 32, height: 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(self.isEnabled ? 1 : 0.4)
        .accessibilityRepresentation {
            Toggle(isOn: $isOn) { EmptyView() }
                .toggleStyle(.switch)
        }
    }


    private var accent: Color { self.style.map { Color(nsColor: $0.accent) } ?? .accentColor }
    private var fill: Color { self.style.map { Color(nsColor: $0.fill) } ?? Color(nsColor: .quaternaryLabelColor) }
    private var knobOn: Color { self.style.map { Color(nsColor: $0.background) } ?? .white }
    private var knobOff: Color { self.style.map { Color(nsColor: $0.secondaryText) } ?? .white }
}


extension View {

    /// Dims plain text, such as the unit after a field, when the view is disabled, as the controls dim themselves.
    func dimmedWhenDisabled() -> some View {

        self.modifier(DimmedWhenDisabled())
    }
}


private struct DimmedWhenDisabled: ViewModifier {

    @Environment(\.isEnabled) private var isEnabled


    func body(content: Content) -> some View {

        content.opacity(self.isEnabled ? 1 : 0.5)
    }
}
