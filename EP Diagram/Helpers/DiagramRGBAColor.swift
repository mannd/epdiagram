//
//  DiagramRGBAColor.swift
//  EP Diagram
//
//  Created by David Mann on 12/1/26.
//  Copyright © 2026 EP Studios. All rights reserved.
//


import CoreGraphics
import UIKit

/// A fixed, non-premultiplied sRGB color for the .diagram file format.
struct DiagramRGBAColor: Codable {
    enum ColorSpace: String, Codable {
        case sRGB = "srgb"
    }

    let space: ColorSpace
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double

    enum ConversionError: Error {
        case unsupportedUIColor
        case invalidComponents
    }

    init(uiColor: UIColor) throws {
        // Resolve dynamic colors consistently regardless of the active appearance.
        let traits = UITraitCollection(userInterfaceStyle: .light)
        let resolvedColor = uiColor.resolvedColor(with: traits)

        guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
              let convertedColor = resolvedColor.cgColor.converted(
                to: sRGB,
                intent: .relativeColorimetric,
                options: nil
              ),
              let components = convertedColor.components,
              components.count == 4,
              components.allSatisfy({ $0.isFinite }) else {
            throw ConversionError.unsupportedUIColor
        }

        space = .sRGB
        red = Self.clampToUnitInterval(components[0])
        green = Self.clampToUnitInterval(components[1])
        blue = Self.clampToUnitInterval(components[2])
        alpha = Self.clampToUnitInterval(components[3])
    }

    func makeUIColor() throws -> UIColor {
        let components = [red, green, blue, alpha]
        guard components.allSatisfy({ $0.isFinite && (0.0...1.0).contains($0) }),
              let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
              let color = CGColor(
                colorSpace: sRGB,
                components: components.map { CGFloat($0) }
              ) else {
            throw ConversionError.invalidComponents
        }

        return UIColor(cgColor: color)
    }

    private static func clampToUnitInterval(_ component: CGFloat) -> Double {
        min(1.0, max(0.0, Double(component)))
    }
}