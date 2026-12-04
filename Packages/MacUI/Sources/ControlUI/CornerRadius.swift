//
//  CornerRadius.swift
//  ControlUI
//
//  Graupel
//  https://github.com/ryanromanov/graupel
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      https://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//

public import CoreGraphics

/// The corner radii of the app’s chrome, so every surface rounds by the same scale.
public enum CornerRadius {
    
    /// Checkboxes and small badges.
    public static let small: CGFloat = 3
    
    /// Fields, segmented controls, buttons, tabs, and rows of a list.
    public static let control: CGFloat = 4
    
    /// Cards, popovers and panels.
    public static let panel: CGFloat = 8
}
