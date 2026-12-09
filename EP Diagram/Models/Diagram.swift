//
//  Diagram.swift
//  EP Diagram
//
//  Created by David Mann on 6/3/20.
//  Copyright © 2020 EP Studios. All rights reserved.
//

import UIKit
import BetterCodable
import os.log

/// A Diagram contains a Ladder and possibly an image.  It is the fundamental document of EP Diagram.
struct Diagram: Codable {
    static let currentFileVersion = 5

    var name: String? // Not used except for samples.  document.name used instead.
    var longDescription: String // Not used except for samples.

    var imageWrapper: ImageWrapper
    var image: UIImage? {
        get { imageWrapper.image }
        set { imageWrapper = ImageWrapper(image: newValue) }
    }
    var imageIsUpscaled: Bool = false
    var ladder: Ladder
    var calibration: Calibration = Calibration()
    var transform: CGAffineTransform
    var leftMargin: CGFloat {
        get { ladder.leftMargin }
        set { ladder.leftMargin = newValue }
    }

    // Implement updates to Diagram using this sort of strategy and BetterCodable wrappers.
    // Note that app versions are backward compatible, i.e. will read all past file versions,
    // but not forward compatible, i.e. an app version designed to read up to file version 2 won't
    // be able to read file version 3.
    // fileVersion 1 was for app versions 1 up to 1.1.0.
    // fileVersion 2 was for app versions 1.1.0 up to 1.2.0.
    // fileVersion 3 for files created with app version of at least 1.2.0
    // fileVersion 4 for files creased with app version of at least 1.5.0
    // fileVersion 5 is crossplatform for Mac and Windows, requires app version of at least 1.7.0
    @DefaultCodable<FileVersion> var fileVersion: Int = FileVersion.defaultValue // 5 for app version 1.7.0 and above

    // Version 5 stores period colors as portable light/dark sRGB components.

    // Version 4 fields
    @DefaultCodable<ImageScale> var imageScale: CGFloat = 1
    @DefaultCodable<ImageContentOffset> var imageContentOffset: CGPoint = .zero

    struct FileVersion: DefaultCodableStrategy {
        typealias DefaultValue = Int
        static var defaultValue: DefaultValue { return currentFileVersion } 
    }

    struct ImageScale: DefaultCodableStrategy {
        typealias DefaultValue = CGFloat
        static var defaultValue: DefaultValue { return 1 } 
    }

    struct ImageContentOffset: DefaultCodableStrategy {
        typealias DefaultValue = CGPoint
        static var defaultValue: DefaultValue { return .zero }
    }

    init(name: String?, description: String, image: UIImage?, ladder: Ladder) {
        self.name = name
        self.longDescription = description
        self.imageWrapper = ImageWrapper(image: image)
        self.ladder = ladder
        self.transform = CGAffineTransform.identity
    }

    static func defaultDiagram(name: String? = nil) -> Diagram {
        return Diagram(name: name, description: "Normal ECG", image: UIImage(named: "SampleECG")!, ladder: Ladder.defaultLadder())
    }

    static func blankDiagram(name: String? = nil) -> Diagram {
        let diagram = Diagram(name: name, description: "Blank diagram", image: nil, ladder: Ladder.defaultLadder())
        return diagram
    }

    static func scrollableBlankDiagram() -> Diagram {
        return Diagram(name: L("Scrollable Blank Diagram"), description: L("Wide scrollable blank image"), image: UIImage.emptyImage(size: CGSize(width: 1, height: 1), color: UIColor.systemTeal), ladder: Ladder.defaultLadder())
    }

    // Consider expanding this list, or adding sample diagrams with real ladders, not the default blank ladder.
    static func sampleDiagrams() -> [Diagram] {
        let sampleDiagrams: [Diagram] = [
            Diagram(name: L("Normal ECG"), description: L("Just a normal ECG"), image: UIImage(named: "SampleECG")!, ladder: Ladder.defaultLadder()),
            Diagram(name: L("AV Block"), description: L("High grade AV block"), image: UIImage(named: "AVBlock")!, ladder: Ladder.defaultLadder()),
            Diagram(name: L("Wenckebach"), description: L("Mobitz I 2nd degree AV block"), image: UIImage(named: "Wenckebach")!, ladder: Ladder.defaultLadder()),
            Diagram(name: L("AVNRT"), description: L("AV nodal reentrant tachycardia"), image: UIImage(named: "AVNRT")!, ladder: Ladder.defaultLadder()),
            Diagram(name: L("DDD Pacemaker"), description: L("Upper rate behavior"), image: UIImage(named: "DDD")!, ladder: Ladder(template: LadderTemplate.defaultTemplate_A_V())),
        ]
        return sampleDiagrams
    }
}
