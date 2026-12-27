import SwiftUI

struct SavedPostsSettingsView: View {
    #if os(iOS)
    @AppStorage("savedVideoOrder") private var useSavedOrder = false
    #endif
    private var model: SavedPostsStore { XBookmarkStore.shared.savedPosts }

    var body: some View {
        if XSessionStore.shared.isAuthenticated {
            Section("Saved Posts") {
                LabeledContent("Indexed Posts", value: model.ids.count.formatted())
                if model.isBuilding {
                    Button("Pause Indexing", systemImage: "pause.circle", action: model.pause)
                } else {
                    if !model.complete {
                        Button(model.started ? "Resume Indexing" : "Build Saved Index",
                               systemImage: "tray.and.arrow.down", action: model.build)
                            .disabled(model.isLoading)
                    }
                    if model.started {
                        Button("Check for New Saves", systemImage: "arrow.clockwise") {
                            Task { await model.refresh() }
                        }
                        .disabled(model.isLoading)
                    }
                }
                if let error = model.errorMessage {
                    Text(error).foregroundStyle(.secondary)
                }
                #if os(iOS)
                Toggle(isOn: $useSavedOrder) {
                    Label("Swipe Through Saved Videos", systemImage: "rectangle.stack")
                }
                #endif
            }
        }
    }
}
