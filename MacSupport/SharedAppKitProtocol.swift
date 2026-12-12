//
//  SharedAppKitProtocol.swift
//  MacSupport
//
//  Created by David Mann on 5/11/21.
//  Copyright © 2021 EP Studios. All rights reserved.
//

import Foundation

@objc(SharedAppKitProtocol)
protocol SharedAppKitProtocol: NSObjectProtocol {
    init()

    func sayHello()  // for testing
    func loadRecentMenu()
    func setupNotifications()
    func showHelp()
    func getDirectory(nsWindow: AnyObject, startingURL: URL?, completion: ((URL)->Void)?)
    func userDocumentsDirectory() -> URL
    func chooseDiagramFolder(startingURL: URL, message: String, prompt: String) -> URL?
    func chooseNewDiagramURL(startingURL: URL, suggestedName: String) -> URL?
    func diagramLocationAlert(title: String, message: String, buttons: [String], warning: Bool) -> Int
    func getDiagram(nsWindow: AnyObject?, startingURL: URL?, completion: ((URL)->Void)?)
}
