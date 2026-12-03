//
//  Project2App.swift
//  Project2
//
//  Created by IS 543 on 11/13/26.
//

import SwiftUI

@main
struct Project2App: App {
    @State private var accounts: AccountService
    @State private var audio: AudioCoordinator = {
        let output = AudioOutputEngine()
        return AudioCoordinator(pitchInput: MicrophonePitchInput(),
                                droneOutput: DronePlayer(output: output),
                                metronomeOutput: ClickPlayer(output: output),
                                recorder: SystemRecorder())
    }()

    init() {
        #if os(iOS)
        ThemeAppearance.apply()
        #endif
        FirebaseSetup.configure()
        _accounts = State(initialValue: AccountService())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(Router())
                .environment(accounts)
                .environment(audio)
        }
    }
}
