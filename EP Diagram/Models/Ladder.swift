//
//  Ladder.swift
//  EP Diagram
//
//  Created by David Mann on 5/8/19.
//  Copyright © 2019 EP Studios. All rights reserved.
//

import UIKit
import os.log

// MARK: - classes

/// A Ladder is a collection of regions containing marks
final class Ladder: NSObject, Codable {
    private(set) var id = UUID()

    // Hard limit on maximum and minimum number of regions in a ladder (for space reasons).
    static let maxRegionCount = 5
    static let minRegionCount = 1

    let template: LadderTemplate
    var name: String
    var longDescription: String = ""
    var leftMargin: CGFloat = 50
    var regions = [Region]()
    var regionCount: Int { regions.count }
    var attachedMark: Mark?  {
        didSet { // cursor is attached to at most 1 mark at a time
            normalizeAllMarks()  // setting attached mark to nil does not delete it, so set its mode to normal.
            if let attachedMark = attachedMark {
                let linkedMarkIDs = attachedMark.linkedMarkIDs
                // Note that the order below is important.  An attached mark can be in its own linkedMarks.  But we always want the attached mark to have an .attached highlight.
                setModeForMarkIDs(mode: .linked, markIDs: linkedMarkIDs)
                attachedMark.mode = .attached
            }
        }
    }
    var connectedMarks = [Mark]() // marks in the process of being connected
    var activeRegion: Region? {  // ladder model enforces at most one region can be active and region.mode == .normal
        didSet {
            regions.forEach { region in region.mode = .normal }
            // All regions are set to normal mode if activeRegion set to nil.
            guard let activeRegion = activeRegion else { return }
            activeRegion.mode = .active
        }
    }
    var defaultMarkStyle: Mark.Style = .solid
    var zone: Zone = Zone() // at most one selection zone
    override var debugDescription: String { "Ladder ID " + id.debugDescription }
    private var registry: [UUID: Mark] = [:] // marks are registered for quick lookup

    var lastRegion: Region? {
        guard regions.count > 0 else { return nil }
        return regions[regions.count - 1]
    }

    var firstRegion: Region? {
        guard regions.count > 0 else { return nil }
        return regions[0]
    }

    init(template: LadderTemplate) {
        print("*****Ladder init*****")
        os_log("init ladder from template", log: .action, type: .info)
        self.template = template
        name = template.name
        longDescription = template.description
        leftMargin = template.leftMargin
        for regionTemplate in template.regionTemplates {
            let region = Region(template: regionTemplate)
            regions.append(region)
        }
    }

    // MARK: - Persistence

    private enum CodingKeys: String, CodingKey {
        case id, template, name, longDescription, leftMargin, regions, defaultMarkStyle, zone
        case activeRegionID, attachedMarkID, connectedMarkIDs
        // Read-only legacy references. The legacy registry is deliberately never decoded.
        case activeRegion, attachedMark, connectedMarks
    }

    private struct LegacyReference: Decodable {
        let id: UUID
    }

    private static func canonicalMaps(_ regions: [Region]) throws
        -> (regions: [UUID: Region], marks: [UUID: Mark]) {
        var regionMap: [UUID: Region] = [:]
        var markMap: [UUID: Mark] = [:]
        for region in regions {
            guard regionMap.updateValue(region, forKey: region.id) == nil else {
                throw PersistenceError.duplicateID
            }
            for mark in region.marks {
                guard markMap.updateValue(mark, forKey: mark.id) == nil else {
                    throw PersistenceError.duplicateID
                }
            }
        }
        return (regionMap, markMap)
    }

    private enum PersistenceError: Error {
        case duplicateID
        case invalidReference
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        template = try container.decode(LadderTemplate.self, forKey: .template)
        name = try container.decode(String.self, forKey: .name)
        longDescription = try container.decode(String.self, forKey: .longDescription)
        leftMargin = try container.decode(CGFloat.self, forKey: .leftMargin)
        regions = try container.decode([Region].self, forKey: .regions)
        defaultMarkStyle = try container.decode(Mark.Style.self, forKey: .defaultMarkStyle)
        zone = try container.decode(Zone.self, forKey: .zone)

        let maps: (regions: [UUID: Region], marks: [UUID: Mark])
        do {
            maps = try Self.canonicalMaps(regions)
        } catch {
            throw DecodingError.dataCorruptedError(
                forKey: .regions, in: container, debugDescription: "Duplicate canonical region or mark ID.")
        }
        registry = maps.marks

        // Set references before super.init so observers cannot normalize saved modes.
        if container.contains(.activeRegionID) {
            let reference = try container.decodeIfPresent(UUID.self, forKey: .activeRegionID)
            activeRegion = reference.flatMap { maps.regions[$0] }
            if reference != nil && activeRegion == nil {
                throw DecodingError.dataCorruptedError(
                    forKey: .activeRegionID, in: container, debugDescription: "Unknown region ID.")
            }
        } else {
            let reference = try container.decodeIfPresent(LegacyReference.self, forKey: .activeRegion)
            activeRegion = reference.flatMap { maps.regions[$0.id] }
        }
        if container.contains(.attachedMarkID) {
            let reference = try container.decodeIfPresent(UUID.self, forKey: .attachedMarkID)
            attachedMark = reference.flatMap { maps.marks[$0] }
            if reference != nil && attachedMark == nil {
                throw DecodingError.dataCorruptedError(
                    forKey: .attachedMarkID, in: container, debugDescription: "Unknown attached mark ID.")
            }
        } else {
            let reference = try container.decodeIfPresent(LegacyReference.self, forKey: .attachedMark)
            attachedMark = reference.flatMap { maps.marks[$0.id] }
        }
        if container.contains(.connectedMarkIDs) {
            let references = try container.decode([UUID].self, forKey: .connectedMarkIDs)
            connectedMarks = try references.map {
                guard let mark = maps.marks[$0] else {
                    throw DecodingError.dataCorruptedError(
                        forKey: .connectedMarkIDs, in: container, debugDescription: "Unknown connected mark ID.")
                }
                return mark
            }
        } else {
            let references = try container.decodeIfPresent([LegacyReference].self, forKey: .connectedMarks) ?? []
            connectedMarks = references.compactMap { maps.marks[$0.id] }
        }
        super.init()
    }

    func encode(to encoder: Encoder) throws {
        do {
            let maps = try Self.canonicalMaps(regions)
            if let activeRegion, maps.regions[activeRegion.id] !== activeRegion {
                throw PersistenceError.invalidReference
            }
            if let attachedMark, maps.marks[attachedMark.id] !== attachedMark {
                throw PersistenceError.invalidReference
            }
            for mark in connectedMarks where maps.marks[mark.id] !== mark {
                throw PersistenceError.invalidReference
            }
        } catch {
            throw EncodingError.invalidValue(self, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "Duplicate IDs or noncanonical ladder references.",
                underlyingError: error))
        }

        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(template, forKey: .template)
        try container.encode(name, forKey: .name)
        try container.encode(longDescription, forKey: .longDescription)
        try container.encode(leftMargin, forKey: .leftMargin)
        try container.encode(regions, forKey: .regions)
        try container.encode(defaultMarkStyle, forKey: .defaultMarkStyle)
        try container.encode(zone, forKey: .zone)
        try container.encodeIfPresent(activeRegion?.id, forKey: .activeRegionID)
        try container.encodeIfPresent(attachedMark?.id, forKey: .attachedMarkID)
        try container.encode(connectedMarks.map { $0.id }, forKey: .connectedMarkIDs)
    }

    deinit {
        print("****Ladder deinit*****")
    }

    // MARK: - Mark registration, indexing

    func registerMark(_ mark: Mark) {
        os_log("registerMark(_:) - Ladder", log: OSLog.touches, type: .info)
        registry[mark.id] = mark
    }

    func unregisterMark(_ mark: Mark) {
        registry.removeValue(forKey: mark.id)
    }

    func lookup(id: UUID) -> Mark? {
        return registry[id]
    }

    /// This is a non-registry lookup function, not currently used in app
    ///
    /// It seems the registry method of lookup is faster, especially when we have potentially hundreds of marks when there is a
    /// region of fibrillation
    /// - Parameter id: id of the mark to lookup
    /// - Returns: the `Mark` found, or `nil` if none found
    func altLookup(id: UUID) -> Mark? {
        var foundMarks = [Mark]()
        for region in regions {
            foundMarks = region.marks.filter { mark in mark.id == id }
            if foundMarks.count > 0 {
                break
            }
        }
        if foundMarks.count == 1 { // all ids should be unique
            return foundMarks[0]
        } else {
            return nil
        }
    }

    /// Refresh the registry from canonical marks after replacing the in-memory regions.
    /// Decoding already builds this registry; repeated refreshes are harmless.
    func reregisterAllMarks() {
        os_log("restoreRegistry", log: .deprecated, type: .debug)
        registry.removeAll()
        for region in regions {
            for mark in region.marks {
                registry[mark.id] = mark
            }
        }
    }

    func lookup(ids: MarkIdSet) -> MarkSet {
        var markSet = MarkSet()
        for id in ids {
            if let mark = lookup(id: id) {
                markSet.insert(mark)
            }
        }
        return markSet
    }

    func reindexMarks() {
        for region in regions {
            for mark in region.marks {
                mark.regionIndex = index(ofRegion: region) ?? -1
            }
        }
    }

    // MARK: - Linked marks, mark sets
    
    // Convert a LinkedMarkIDs to LinkedMarks
    func getLinkedMarksFromLinkedMarkIDs(_ linkedMarkIDs: LinkedMarkIDs) -> LinkedMarks {
        var linkedMarks = LinkedMarks()
        linkedMarks.proximal = lookup(ids: linkedMarkIDs.proximal)
        linkedMarks.middle = lookup(ids: linkedMarkIDs.middle)
        linkedMarks.distal = lookup(ids: linkedMarkIDs.distal)
        return linkedMarks
    }

    func getMarkSet(fromMarkIdSet markIdSet: MarkIdSet) -> MarkSet {
        return lookup(ids: markIdSet)
    }

    func unlinkAllMarks() {
        let marks = allMarks()
        for mark in marks {
            mark.linkedMarkIDs = LinkedMarkIDs()
        }
    }

    func hasMarks() -> Bool {
        for region in regions {
            if region.marks.count > 0 {
                return true
            }
        }
        return false
    }

    func moveLinkedMarks(
        forMark mark: Mark,
        applySegment: (Segment, Mark) -> Void = { segment, linkedMark in linkedMark.segment = segment }
    ) {
        for proximalMark in getMarkSet(fromMarkIdSet: mark.linkedMarkIDs.proximal) where proximalMark != mark {
            var segment = proximalMark.segment
            segment.distal.x = mark.segment.proximal.x
            applySegment(segment, proximalMark)
        }
        for distalMark in getMarkSet(fromMarkIdSet: mark.linkedMarkIDs.distal) where distalMark != mark {
            var segment = distalMark.segment
            segment.proximal.x = mark.segment.distal.x
            applySegment(segment, distalMark)
        }
        for middleMark in getMarkSet(fromMarkIdSet: mark.linkedMarkIDs.middle) where middleMark != mark {
            var segment = middleMark.segment
            let distanceToProximal = Geometry.distanceSegmentToPoint(segment: mark.segment, point: segment.proximal)
            let distanceToDistal = Geometry.distanceSegmentToPoint(segment: mark.segment, point: segment.distal)
            if distanceToProximal < distanceToDistal {
                if let x = mark.segment.getX(fromY: segment.proximal.y) {
                    segment.proximal.x = x
                }
            } else if let x = mark.segment.getX(fromY: segment.distal.y) {
                segment.distal.x = x
            }
            applySegment(segment, middleMark)
        }
    }

    // MARK: - Adding marks

    func addMark(at positionX: CGFloat, toRegion region: Region) -> Mark {
        os_log("addMark(at:toRegion:) - Ladder", log: OSLog.touches, type: .info)
        return addMark(Mark(positionX: positionX), toRegion: region)
    }

    @discardableResult func addMark(fromSegment segment: Segment, toRegion region: Region) -> Mark {
        os_log("addMark(fromSegment:toRegion:) - Ladder", log: .action, type: .info)
        let mark = Mark(segment: segment)
        return addMark(mark, toRegion: region)
    }

    /// All roads lead to this addMark function, which ensures mark is appended to a region and registered
    ///
    /// Adding marks without using this function will result in unregistered marks and absolute chaos.
    /// Also, to support undo and redo, marks that have been undoably deleted retain their mark style, as opposed to
    /// truly newly created marks.
    /// - Parameters:
    ///   - mark: mark to be added to the ladder
    ///   - region: region to which mark will be added
    ///   - newMark: new marks inherit region style or get the default region style
    /// - Returns: the added `Mark`
    @discardableResult func addMark(_ mark: Mark, toRegion region: Region, newMark: Bool = true) -> Mark {
        os_log("addMark(_:toRegion:) - Ladder", log: .action, type: .info)
        if newMark {
            mark.style = region.style == .inherited ? defaultMarkStyle : region.style
        }
        region.appendMark(mark)
        registerMark(mark)
        if let index = index(ofRegion: region) {
            mark.regionIndex = index
        }
        return mark
    }

    // MARK: - Deleting marks

    func deleteMark(_ mark: Mark) {
        let markRegion = region(ofMark: mark)
        removeMarkIdReferences(toMarkId: mark.id)
        // Can't remove mark ids here
//        mark.linkedMarkIDs = LinkedMarkIDs()

        normalizeAllMarks()
        unregisterMark(mark)
        if let index = markRegion.marks.firstIndex(where: {$0 === mark}) {
            markRegion.marks.remove(at: index)
        }
    }

    func deleteMarksInRegion(_ region: Region) {
        normalizeAllMarks()
        for mark: Mark in region.marks {
            removeMarkIdReferences(toMarkId: mark.id)
        }
        region.marks.removeAll()
    }

   
    func removeMarkIdReferences(toMarkId id: UUID) {
        for region in regions {
            for mark in region.marks {
                mark.linkedMarkIDs.remove(id: id)
            }
        }
    }

    func clearBlock() {
        for region in regions {
            for mark in region.marks {
                mark.blockSite = .none
            }
        }
    }

    func clearImpulseOrigin() {
        for region in regions {
            for mark in region.marks {
                mark.impulseOriginSite = .none
            }
        }
    }

    func marksAreInDifferentRegions(_ marks: [Mark]) -> Bool {
        if marks.count <= 1 { return false }
        let markRegionIndex = marks[0].regionIndex
        for mark in marks {
            if mark.regionIndex != markRegionIndex {
                return true
            }
        }
        return false
    }

    func marksAreNotContiguous(_ marks: [Mark]) -> Bool {
        if marksAreInDifferentRegions(marks) { return true }
        let markRegionIndex = marks[0].regionIndex
        var entryCounter = 0
        var inMarks = false
        let sortedMarks = region(atIndex: markRegionIndex).marks.sorted()
        for mark in sortedMarks {
            if marks.contains(mark) && !inMarks {
                entryCounter += 1
                inMarks = true
            }
            if !marks.contains(mark) {
                inMarks = false
            }
        }
        return entryCounter != 1
    }

    func marksIntersect(_ marks: [Mark]) -> Bool {
        guard marks.count == 2 else { return false }
        let p1 = marks[0].segment.proximal
        let p2 = marks[0].segment.distal
        let p3 = marks[1].segment.proximal
        let p4 = marks[1].segment.distal
        return Geometry.intersection(ofLineFrom: p1, to: p2, withLineFrom: p3, to: p4) != nil
    }

    func marksAreVertical(_ marks: [Mark]) -> Bool {
        for mark in marks {
            if !markIsVertical(mark) {
                return false
            }
        }
        return true
    }

    func difference(_ m1: Mark, _ m2: Mark) -> CGFloat {
        let proxDiff = abs(m1.segment.proximal.x - m2.segment.proximal.x)
        let distDiff = abs(m1.segment.distal.x - m2.segment.distal.x)
        return min(proxDiff, distDiff)
    }

    func markIsVertical(_ mark: Mark) -> Bool {
        return mark.segment.proximal.x == mark.segment.distal.x
    }

    func marksAreParallel(_ m1: Mark, _ m2: Mark) -> Bool {
        return Geometry.areParallel(m1.segment, m2.segment)
    }

    // find latest point of a group of marks
    func latestPoint(of marks: [Mark]) -> CGPoint {
        return marks.sorted().last?.latestPoint ?? .zero
    }

    // find earliest point of a group of marks
    func earliestPoint(of marks: [Mark]) -> CGPoint {
        return marks.sorted().first?.earliestPoint ?? .zero
    }

    func meanCL(_ marks: [Mark]) -> CGFloat {
        guard marks.count > 1 else { return 0 }
        let sortedMarks = marks.sorted()
        let proximalSortedMarks = sortedMarks.filter { $0.segment.proximal.y <= 0 }
        guard proximalSortedMarks.count > 1 else { return 0 }
        var intervalSum: CGFloat = 0
        for i in 0..<proximalSortedMarks.count {
            if i + 1 < proximalSortedMarks.count {
                intervalSum += proximalSortedMarks[i+1].segment.proximal.x - proximalSortedMarks[i].segment.proximal.x
            }
        }
        return intervalSum / CGFloat(proximalSortedMarks.count - 1)
    }

    // MARK: - Region methods

    static func regionRelationBetweenMarks(mark: Mark, otherMark: Mark) -> RegionRelation {
        var regionRelation: RegionRelation = .distant
        let regionDiff = otherMark.regionIndex - mark.regionIndex
        switch regionDiff {
        case 1:
            regionRelation = .after
        case 0:
            regionRelation = .same
        case -1:
            regionRelation = .before
        default:
            regionRelation = .distant
        }
        return regionRelation
    }

    func index(ofRegion region: Region?) -> Int? {
        guard let region = region else { return nil }
        return regions.firstIndex(of: region)
    }

    func regionIndex(ofMark mark: Mark) -> Int {
        let index = mark.regionIndex
        return index
    }

    func region(atIndex index: Int) -> Region {
        precondition(index < regions.count && index >= 0, "Region index out of range")
        return regions[index]
    }

    func region(ofMark mark: Mark) -> Region {
        return region(atIndex: regionIndex(ofMark: mark))
    }

    func regionBefore(region: Region) -> Region? {
        guard let index = index(ofRegion: region) else { return nil }
        if index > 0 {
            return regions[index - 1]
        }
        else { return nil }
    }

    func regionAfter(region: Region) -> Region? {
        guard let index = index(ofRegion: region) else { return nil}
        if index < regions.count - 1 {
            return regions[index + 1]
        }
        else { return nil }
    }

    func removeRegion(_ region: Region) {
        regions.removeAll(where: { $0 == region })
        reindexMarks()
    }

    func hideZone() {
        zone.start = 0
        zone.end = 0
        zone.isVisible = false
    }

    // MARK: - Setting region and mark mode

    func setModeForMarkIDs(mode: Mark.Mode, markIDs: LinkedMarkIDs) {
        let linkedMarks = getLinkedMarksFromLinkedMarkIDs(markIDs)
        linkedMarks.setMode(mode)
    }

    func setModeForMarks(mode: Mark.Mode, marks: [Mark]) {
        for mark in marks {
            mark.mode = mode
        }
    }

    func normalizeAllMarks() {
        setAllMarksWithMode(.normal)
    }

    func normalizeAllMarksExceptAttachedMark() {
        setAllMarksWithMode(.normal)
        attachedMark?.mode = .attached
    }

    func normalizeRegions() {
        setAllRegionsWithMode(.normal)
    }

    func normalize() {
        normalizeAllMarks()
        normalizeRegions()
    }

    func setAllRegionsWithMode(_ mode: Region.Mode) {
        regions.forEach { $0.mode = mode }
    }

    // Will have ladder store and set mark modes
    func setAllMarksWithMode(_ mode: Mark.Mode) {
        regions.forEach {
            region in region.marks.forEach { mark in mark.mode = mode }
        }
    }

    func clearSelectedLabels() {
        for region in regions {
            if region.mode == .labelSelected {
                region.mode = .normal
            }
        }
    }

    func setMarksWithMode(_ mode: Mark.Mode, inRegion region: Region) {
        region.marks.forEach { mark in mark.mode = mode }
    }

    func setMarksWithMode(_ mode: Mark.Mode, inRegions regions: [Region]) {
        regions.forEach { region in region.marks.forEach { mark in mark.mode = mode }}
    }



    func marksWithMode(_ mode: Mark.Mode, inRegion region: Region) -> [Mark] {
        let marks = region.marks.filter { mark in mark.mode == mode }
        return marks
    }

    func allMarks() -> [Mark] {
        var allMarks = [Mark]()
        regions.forEach { region in region.marks.forEach { mark in allMarks.append(mark) } }
        return allMarks
    }

    func allMarksWithMode(_ mode: Mark.Mode) -> [Mark] {
        var marks = [Mark]()
        for region in regions {
            marks.append(contentsOf: marksWithMode(mode, inRegion: region))
        }
        return marks
    }

    func allRegionsWithMode(_ mode: Region.Mode) -> [Region] {
        return regions.filter { $0.mode == mode }
    }

    // MARK: - Intervals

    func ladderIntervals() -> [Int: [Interval]] {
        var indexedIntervals: [Int: [Interval]] = [:]
        for i in 0..<regions.count {
            indexedIntervals[i] = Interval.createIntervals(region: regions[i])
        }
        return indexedIntervals
    }

    func regionIntervals(region: Region) -> [Interval] {
        return Interval.createIntervals(region: region)
    }

    // MARK: - Anchors

    func availableAnchors(forMark mark: Mark) -> [Anchor] {
        let linkedMarkIDs = mark.linkedMarkIDs
        if linkedMarkIDs.proximal.count == 0 || linkedMarkIDs.distal.count == 0 {
            return defaultAnchors()
        }
        else {
            return [.proximal, .distal]
        }
    }

    func toggleAnchor(mark: Mark?) {
        guard let mark = mark else { return }
        let anchors = availableAnchors(forMark: mark)
        assert(anchors.count == 2 || anchors.count == 3, "Impossible anchor count!")
        let currentAnchor = mark.anchor
        if anchors.contains(currentAnchor) {
            guard let currentAnchorIndex = anchors.firstIndex(of: currentAnchor) else { mark.anchor = anchors [0]; return }
            if currentAnchorIndex == anchors.count - 1 {
                mark.anchor = anchors[0] // last anchor, scroll around
            } else {
                mark.anchor = anchors[currentAnchorIndex + 1]
            }
        }
        else {
            mark.anchor = anchors[0]
        }
    }

    private func defaultAnchors() -> [Anchor] {
        return [.middle, .proximal, .distal] // Middle anchor is default first anchor
    }

    func defaultAnchor(forMark mark: Mark) -> Anchor {
        return availableAnchors(forMark: mark)[0]
    }

    // MARK: Ladder factories

    // Returns a basic ladder (A, AV, V).
    static func defaultLadder() -> Ladder {
        return Ladder(template: LadderTemplate.defaultTemplate())
    }


    static func freshLadder(fromLadder ladder: Ladder) -> Ladder {
        return Ladder(template: ladder.template )
    }

    // MARK: - Periods

    // FIXME: avoid duplicate periods where only ids are different.
    func getUniqueLadderPeriods() -> [Period] {
        var periods: Set<Period> = []
        for mark in allMarks() {
            for period in mark.periods {
                periods.insert(period)
            }
        }
        return Array(periods)
    }

    func getPeriodsFromIDs(periodIDSet: Set<UUID>, periods: [Period]) -> [Period] {
        var foundPeriods: [Period] = []
        for id in periodIDSet {
            if let found = periods.first(where: { $0.id == id }) {
                foundPeriods.append(found)
            }
        }
        return foundPeriods
    }

    // MARK: - Debugging
    
    func debugGetRegistry() -> [UUID: Mark] {
        return registry
    }

    func debugPrintRegistry() {
        guard !registry.isEmpty else { print("Empty registry!!!!"); return }
        let marks = allMarks()
        for mark in marks {
            print("----AllMarks----------------------------------------")
            print("Linked markIDs", mark.linkedMarkIDs)
            let linkedMarks = getLinkedMarksFromLinkedMarkIDs(mark.linkedMarkIDs)
            for lm in linkedMarks.proximal {
                print("proximal linked mark: \(lm.id)")
            }
            for lm in linkedMarks.middle {
                print("middle linked mark: \(lm.id)")
            }
            for lm in linkedMarks.distal {
                print("distal linked mark: \(lm.id)")
            }
            print("--------------------------------------------")
        }
        for item in registry {
            print("----Registry----------------------------------------")
            print("Linked markIDs", item.1.linkedMarkIDs)
            let linkedMarks = getLinkedMarksFromLinkedMarkIDs(item.1.linkedMarkIDs)
            for lm in linkedMarks.proximal {
                print("proximal linked mark: \(lm.id)")
            }
            for lm in linkedMarks.middle {
                print("middle linked mark: \(lm.id)")
            }
            for lm in linkedMarks.distal {
                print("distal linked mark: \(lm.id)")
            }
            print("--------------------------------------------")
        }
    }

    // Pivot points are really fixed points (rename?) that can't move during mark movement.
    // They are only for debugging.
    func pivotPoints(forMark mark: Mark) -> [Anchor] {
        // No pivot points, i.e. full freedom of movement if no linked marks.
        if mark.linkedMarkIDs.count == 0 {
            return []
        }
        if mark.linkedMarkIDs.proximal.count > 0 && mark.linkedMarkIDs.distal.count > 0 {
            return [.proximal, .distal]
        }
        else if mark.linkedMarkIDs.proximal.count > 0 {
            return [.distal]
        }
        else if mark.linkedMarkIDs.distal.count > 0 {
            return [.proximal]
        }
        // else deal with middle marks...
        return []
    }

}

// MARK: - enums

/// Is a mark in the region before, same region, region after, or farther away?
enum RegionRelation {
    case before
    case same
    case after
    case distant
}

/// Before, after, or both before and after a position along the time axis
enum TemporalRelation {
    case before
    case after
    case both
}

/// Determine where periods are shown in region.
enum PeriodPosition: Int, Codable, CustomStringConvertible, CaseIterable, Identifiable {
    case top
    case bottom

    var id: PeriodPosition { self }

    var description: String {
        switch self {
        case .top:
            return L("Top")
        case .bottom:
            return L("Bottom")
        }
    }
}
