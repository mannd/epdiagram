//
//  DiagramTests.swift
//  EP DiagramTests
//
//  Created by David Mann on 7/19/20.
//  Copyright © 2020 EP Studios. All rights reserved.
//

import Testing
import XCTest
@testable import EP_Diagram

class DiagramTests: XCTestCase {

    func testIsSaved() {
        let diagram = Diagram(name: nil, description: "", image: UIImage(named: "SampleECG")!, ladder: Ladder.defaultLadder())
        XCTAssertEqual(nil, diagram.name)
    }

}

@MainActor
struct DiagramImagePersistenceTests {
    @Test func preservesEmbeddedJPEGAfterAddingMark() throws {
        let document = makeDocument()
        let image = try #require(UIImage(named: "SampleECG"))
        let originalJPEG = try #require(image.jpegData(compressionQuality: 0.5))
        let blankContents = try #require(document.contents(forType: "") as? Data)
        var json = try #require(JSONSerialization.jsonObject(with: blankContents) as? [String: Any])
        json["imageWrapper"] = ["null": false, "image": originalJPEG.base64EncodedString()]

        try document.load(fromContents: JSONSerialization.data(withJSONObject: json), ofType: nil)
        let region = try #require(document.diagram.ladder.regions.first)
        _ = document.diagram.ladder.addMark(at: 100, toRegion: region)

        #expect(try savedJPEG(in: document) == originalJPEG)
    }

    @Test func savesReplacementJPEGOnSubsequentSaves() throws {
        let document = makeDocument()
        let image = try #require(UIImage(named: "SampleECG"))
        document.diagram.image = image
        let contents = try #require(document.contents(forType: "") as? Data)
        let originalJPEG = try savedJPEG(in: document)
        try document.load(fromContents: contents, ofType: nil)

        let replacement = try #require(UIImage(named: "AVBlock"))
        let replacementJPEG = try #require(replacement.jpegData(compressionQuality: 1.0))
        document.diagram.image = replacement

        #expect(replacementJPEG != originalJPEG)
        #expect(try savedJPEG(in: document) == replacementJPEG)
        #expect(try savedJPEG(in: document) == replacementJPEG)
    }

    private func makeDocument() -> DiagramDocument {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ImagePersistence.diagram")
        return DiagramDocument(fileURL: url)
    }

    private func savedJPEG(in document: DiagramDocument) throws -> Data {
        struct Payload: Decodable {
            struct ImageWrapper: Decodable {
                let image: Data
            }

            let imageWrapper: ImageWrapper
        }

        let data = try #require(document.contents(forType: "") as? Data)
        return try JSONDecoder().decode(Payload.self, from: data).imageWrapper.image
    }
}
