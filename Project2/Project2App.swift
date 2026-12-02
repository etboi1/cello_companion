//
//  Project2App.swift
//  Project2
//
//  Created by IS 543 on 11/13/26.
//

import SwiftUI

@main
struct Project2App: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(Router())
        }
    }
}
