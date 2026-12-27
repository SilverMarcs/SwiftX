//
//  ContentView.swift
//  Birdie
//
//  Created by Zabir Raihan on 13/07/2025.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            Tab("Feed", systemImage: "bird") {
                TabNavigationStack {
                    HomeView()
                }
            }

            Tab("Saved", systemImage: "bookmark") {
                SavedTab()
            }

            if DeviceLayout.usesSidebar {
                Tab("Settings", systemImage: "gear") {
                    NavigationStack {
                        SettingsView()
                    }
                }
            }

            Tab("Search", systemImage: "magnifyingglass", role: .search) {
                TabNavigationStack {
                    SearchView()
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        #if os(iOS)
        .tabBarMinimizeBehavior(.onScrollDown)
        #endif
        .tabViewSearchActivation(.searchTabSelection)
        .environment(\.openURL, OpenURLAction { url in
            if isYouTubeURL(url) {
                return .systemAction(prefersInApp: false) // Open in YouTube app
            }
            return .systemAction(prefersInApp: true) // Other URLs open in-app
        })

    }
    private func isYouTubeURL(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased() else { return false }
        return host == "youtube.com" || host.hasSuffix(".youtube.com") || host == "youtu.be"
    }
}

#Preview {
    ContentView()
}
