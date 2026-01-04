//
//  TipWidgetApp.swift
//  TipWidget
//
//  Created by Nisarg Kolhe on 2026-01-05.
//

import SwiftUI
import CoreData

@main
struct TipWidgetApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
