//
//  PeriodListEditor.swift
//  EP Diagram
//
//  Created by David Mann on 3/1/22.
//  Copyright © 2022 EP Studios. All rights reserved.
//

import SwiftUI
import os.log

struct PeriodListEditor: View {
    let backgroundAlpha = 0.6
    var dismissAction: (([Period], Bool) -> Void)?
    @ObservedObject var periodsModelController: PeriodsModelController
    @State private var editMode = EditMode.inactive
    let onBack: () -> Void
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Arrange periods in desired order")) {
                    List() {
                        ForEach (periodsModelController.periods, id: \.self.id) {
                            period in NavigationLink(destination: PeriodEditor(periodsModelController: periodsModelController, dismissAction: dismissAction, period: self.selectedPeriod(id: period.id))) {
                                VStack(alignment: .leading) {
                                    Text("Name: \(period.name)")
                                    Text("Duration: \(Int(period.duration)) msec")
                                    Text("Resettable: \(period.resettable ? "Yes" : "No")")
                                    Text("Offset: \(period.offset)")
                                }
                                .padding()
                            }.background(Color(period.color.withAlphaComponent(backgroundAlpha)))
                        }
                        .onDelete { indexSet in
                            self.periodsModelController.periods.remove(atOffsets: indexSet)
                        }
                        .onMove { indices, newOffset in
                            self.periodsModelController.periods.move(fromOffsets: indices, toOffset: newOffset)
                        }
                    }
                }
            }
            .navigationTitle("Periods")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    backButton
                }
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    addButton
                }
            }
            .environment(\.editMode, $editMode)
            .onDisappear() {
                if let dismissAction = dismissAction {
                    dismissAction(periodsModelController.periods, false)
                }
            }
        }
    }

    private var backButton: some View {
        Button(action: onBack) {
            Label("Back", systemImage: "chevron.left")
        }
    }

    private var addButton: some View {
        switch editMode {
        case .inactive:
            return AnyView(Button(action: onAdd) { Image(systemName: "plus")})
        default:
            return AnyView(EmptyView())
        }
    }

    private func onAdd() {
        os_log("onAdd() - PeriodListEditor", log: OSLog.action, type: .info)
        let colorName = UserDefaults.standard.string(forKey: Preferences.periodColorNameKey)
        let color = colorName.flatMap { UIColor.convertColorName($0) } ?? Preferences.defaultPeriodColor
        let period = Period(color: color)
        periodsModelController.periods.append(period)
    }

    private func selectedPeriod(id: UUID) -> Binding<Period> {
        guard let index = self.periodsModelController.periods.firstIndex(where: { $0.id == id }) else {
            fatalError("Period doesn't exist.")
        }
        return self.$periodsModelController.periods[index]
    }
}

fileprivate let testPeriods = [Period(name: "LRI", duration: 400, color: .green, resettable: true), Period(name: "AVD", duration: 200, color: .red, resettable: false)]

struct PeriodListEditor_Previews: PreviewProvider {
    static var previews: some View {
        PeriodListEditor(periodsModelController: PeriodsModelController(periods: testPeriods), onBack: {})
    }
}
