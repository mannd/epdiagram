//
//  ImageWrapper.swift
//  EP Diagram
//
//  Created by David Mann on 11/21/20.
//  Copyright © 2020 EP Studios. All rights reserved.
//

import UIKit

/// Extend Codable to store images
struct ImageWrapper: Codable {
    let image: UIImage?
    private let encodedImageData: Data?

    enum CodingKeys: String, CodingKey {
        case image
        case null
    }

    init(image: UIImage?) {
        self.image = image
        self.encodedImageData = image?.jpegData(compressionQuality: 1.0)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let nullImage = try container.decode(Bool.self, forKey: .null)
        if nullImage {
            self.image = nil
            self.encodedImageData = nil
            return
        }
        let data = try container.decode(Data.self, forKey: CodingKeys.image)
        guard let image = UIImage(data: data) else {
            throw FileIOError.decodingFailed
        }
        self.image = image
        // Keep the original bytes so saving diagram edits does not recompress the image.
        self.encodedImageData = data
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        guard image != nil else {
            try container.encode(true, forKey: .null)
            return
        }
        guard let encodedImageData else {
            throw FileIOError.encodingFailed
        }
        try container.encode(false, forKey: .null)
        try container.encode(encodedImageData, forKey: .image)
    }
}
