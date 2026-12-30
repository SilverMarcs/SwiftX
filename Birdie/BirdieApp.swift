//
//  BirdieApp.swift
//  Birdie
//
//  Created by Zabir Raihan on 13/07/2025.
//

import SwiftUI
import AVKit
import SwiftMediaViewer

@main
struct BirdieApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }

    init() {
        TipStore.start()
        #if !os(macOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        #endif
        // X's streams can carry captions that show even with the system's
        // caption setting off.
        SMVCaptions.mode = .off
    }
}
