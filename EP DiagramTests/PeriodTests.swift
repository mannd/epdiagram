//
//  PeriodTests.swift
//  EP DiagramTests
//
//  Created by David Mann on 3/24/22.
//  Copyright © 2022 EP Studios. All rights reserved.
//

import XCTest
import Testing
@testable import EP_Diagram

@MainActor
struct PortablePeriodColorTests {
    @Test func documentReopenPreservesPeriodsAndColors() throws {
        let diagram = Diagram.blankDiagram()
        let mark = Mark()
        mark.periods = [
            Period(name: "Dynamic", color: UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(red: 0.8, green: 0.6, blue: 0.4, alpha: 0.5)
                    : UIColor(red: 0.1, green: 0.2, blue: 0.3, alpha: 0.75)
            }),
            Period(name: "Static", color: UIColor(white: 0.4, alpha: 0.25))
        ]
        let region = try #require(diagram.ladder.regions.first)
        region.marks = [mark]
        let document = DiagramDocument(fileURL: URL(fileURLWithPath: "/tmp/period-reopen.diagram"))
        document.diagram = diagram
        let saved = try #require(document.contents(forType: "diagram") as? Data)
        let reopened = DiagramDocument(fileURL: document.fileURL)
        try reopened.load(fromContents: saved, ofType: nil)
        let restoredMark = try #require(reopened.diagram.ladder.regions.first?.marks.first)
        try #require(restoredMark.periods.count == mark.periods.count)
        for (original, restored) in zip(mark.periods, restoredMark.periods) {
            #expect(original.name == restored.name)
            let expected = try DiagramRGBAColor(uiColor: original.color)
            let actual = try DiagramRGBAColor(uiColor: restored.color)
            for (lhs, rhs) in [(expected.light, actual.light), (expected.dark, actual.dark)] {
                #expect(lhs.space == rhs.space)
                #expect(abs(lhs.red - rhs.red) < 0.00001)
                #expect(abs(lhs.green - rhs.green) < 0.00001)
                #expect(abs(lhs.blue - rhs.blue) < 0.00001)
                #expect(abs(lhs.alpha - rhs.alpha) < 0.00001)
            }
        }
    }

    @Test func missingPeriodsRemainsBackwardCompatible() throws {
        let data = try JSONEncoder().encode(Mark())
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "periods")
        let decoded = try JSONDecoder().decode(
            Mark.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(decoded.periods.isEmpty)
    }

    @Test func invalidPeriodsFailDocumentLoad() throws {
        let diagram = Diagram.blankDiagram()
        let mark = Mark()
        mark.periods = [Period(color: .blue), Period(color: .red)]
        let region = try #require(diagram.ladder.regions.first)
        region.marks = [mark]
        let data = try JSONEncoder().encode(diagram)
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var ladder = try #require(object["ladder"] as? [String: Any])
        var regions = try #require(ladder["regions"] as? [[String: Any]])
        var marks = try #require(regions[0]["marks"] as? [[String: Any]])
        var periods = try #require(marks[0]["periods"] as? [[String: Any]])
        var color = try #require(periods[1]["color"] as? [String: Any])
        color.removeValue(forKey: "dark")
        periods[1]["color"] = color

        // Include a valid entry before the bad one to catch whole-array data loss.
        for invalid: Any in [periods, NSNull(), "not an array"] {
            marks[0]["periods"] = invalid
            regions[0]["marks"] = marks
            ladder["regions"] = regions
            object["ladder"] = ladder
            let corrupt = try JSONSerialization.data(withJSONObject: object)
            let document = DiagramDocument(fileURL: URL(fileURLWithPath: "/tmp/invalid-period.diagram"))
            #expect(throws: (any Error).self) {
                try document.load(fromContents: corrupt, ofType: nil)
            }
            #expect(document.loadError != nil)
        }
    }

    @Test func preservesBothAppearances() throws {
        let color = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.8, green: 0.6, blue: 0.4, alpha: 0.5)
                : UIColor(red: 0.1, green: 0.2, blue: 0.3, alpha: 0.75)
        }
        let data = try JSONEncoder().encode(Period(color: color))
        let decoded = try JSONDecoder().decode(Period.self, from: data)
        let restored = try DiagramRGBAColor(uiColor: decoded.color)
        #expect(abs(restored.light.red - 0.1) < 0.00001)
        #expect(abs(restored.light.green - 0.2) < 0.00001)
        #expect(abs(restored.light.blue - 0.3) < 0.00001)
        #expect(abs(restored.light.alpha - 0.75) < 0.00001)
        #expect(abs(restored.dark.red - 0.8) < 0.00001)
        #expect(abs(restored.dark.green - 0.6) < 0.00001)
        #expect(abs(restored.dark.blue - 0.4) < 0.00001)
        #expect(abs(restored.dark.alpha - 0.5) < 0.00001)
    }

    @Test func readsLegacyArchiveAndWritesPortableColor() throws {
        let archive = try NSKeyedArchiver.archivedData(
            withRootObject: UIColor.systemBlue, requiringSecureCoding: false)
        let legacy: [String: Any] = [
            "name": "Legacy", "duration": 500, "resettable": false, "offset": 0,
            "color": archive.base64EncodedString()
        ]
        let period = try JSONDecoder().decode(
            Period.self, from: JSONSerialization.data(withJSONObject: legacy))
        let expected = try DiagramRGBAColor(uiColor: UIColor.systemBlue)
        let actual = try DiagramRGBAColor(uiColor: period.color)
        #expect(actual.light == expected.light)
        #expect(actual.dark == expected.dark)
        let saved = try JSONEncoder().encode(period)
        let object = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        let color = try #require(object["color"] as? [String: Any])
        #expect(color["light"] is [String: Any])
        #expect(color["dark"] is [String: Any])
    }

    @Test func staticGrayscaleHasIdenticalAppearances() throws {
        let original = Period(color: UIColor(white: 0.4, alpha: 0.25))
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Period.self, from: data)
        let color = try DiagramRGBAColor(uiColor: decoded.color)
        #expect(color.light == color.dark)
        #expect(abs(color.light.red - 0.4) < 0.00001)
        #expect(abs(color.light.alpha - 0.25) < 0.00001)
    }

    @Test func rejectsInvalidPortableColor() throws {
        let data = try JSONEncoder().encode(Period(color: .blue))
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var color = try #require(object["color"] as? [String: Any])
        var dark = try #require(color["dark"] as? [String: Any])
        dark["red"] = 2.0
        color["dark"] = dark
        object["color"] = color
        let invalid = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: (any Error).self) {
            try JSONDecoder().decode(Period.self, from: invalid)
        }
        color.removeValue(forKey: "dark")
        object["color"] = color
        let missing = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: (any Error).self) {
            try JSONDecoder().decode(Period.self, from: missing)
        }
    }

    @Test(arguments: [1, 2, 3, 4])
    func savingOlderDocumentUsesVersionFive(version: Int) throws {
        var diagram = Diagram.blankDiagram()
        diagram.fileVersion = version
        let document = DiagramDocument(fileURL: URL(fileURLWithPath: "/tmp/color-migration.diagram"))
        try document.load(fromContents: JSONEncoder().encode(diagram), ofType: nil)
        let saved = try #require(document.contents(forType: "diagram") as? Data)
        let object = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        #expect(object["fileVersion"] as? Int == 5)
    }
}

class PeriodTests: XCTestCase {
    private var ladderView: LadderView!
    private var cursorView: CursorView!

    override func setUp() {
        super.setUp()
        ladderView = LadderView(frame: CGRect(origin: CGPoint(x: 0, y: 0), size: CGSize(width: 100, height: 100)))
        cursorView = CursorView()
        ladderView.cursorViewDelegate = cursorView
        cursorView.ladderViewDelegate = ladderView
    }

    override func tearDown() {
        ladderView = nil
        cursorView = nil
        super.tearDown()
    }

    func testIsSimilar() {
        let period1 = Period()
        let period2 = Period()
        XCTAssert(period1 != period2)
        XCTAssert(period1.isSimilarTo(period: period2))
        XCTAssert(period2.isSimilarTo(period: period1))
        var period3 = Period()
        XCTAssert(period3.isSimilarTo(period: period1))
        period3.name = "new name"
        XCTAssertFalse(period3.isSimilarTo(period: period1))
        XCTAssertFalse(period1.isSimilarTo(period: period3))
    }

    func testPeriodsAreSimilar() {
        let periods1 = [Period(), Period(), Period()]
        let periods2 = [Period(), Period(), Period()]
        let periods3 = [Period(), Period()]
        let periods4: [Period] = []
        XCTAssert(Period.periodsAreSimilar(periods1, periods2))
        XCTAssertFalse(Period.periodsAreSimilar(periods2, periods3))
        XCTAssertFalse(Period.periodsAreSimilar(periods3, periods4))
        let periods5 = [Period(name: "test"), Period(), Period()]
        XCTAssertFalse(Period.periodsAreSimilar(periods2, periods5))
        let periods6 = [Period(duration: 0), Period()]
        XCTAssertFalse(Period.periodsAreSimilar(periods3, periods6))
        let periods7 = [Period(), Period(duration: 0)]
        XCTAssertFalse(Period.periodsAreSimilar(periods6, periods7))
        let periods8 = [Period(color: UIColor.blue), Period()]
        XCTAssertFalse(Period.periodsAreSimilar(periods3, periods8))
        let periods9 = [Period(color: UIColor.blue), Period()]
        XCTAssert(Period.periodsAreSimilar(periods8, periods9))
        let periods10 = periods9
        XCTAssert(Period.periodsAreSimilar(periods10, periods9))
        let periods11 = periods4
        XCTAssert(Period.periodsAreSimilar(periods11, periods4))
        // empty arrays no longer considered similar
        XCTAssertFalse(Period.periodsAreSimilar(periods1, periods4))
    }

    func testDeletePeriods() {
        let mark1 = Mark()
        mark1.periods = [Period(), Period()]
        XCTAssert(mark1.periods.count == 2)
        ladderView.deletePeriods(ofMarks: [mark1])
        XCTAssert(mark1.periods.count == 0)
    }

}
