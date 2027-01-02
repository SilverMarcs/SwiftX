import SwiftUI

struct WelcomeView: View {
    @State private var showingSignIn = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    appIcon
                        .resizable()
                        .frame(width: 96, height: 96)
                        #if os(iOS)
                        .clipShape(.rect(cornerRadius: 22, style: .continuous))
                        #endif
                        .accessibilityHidden(true)

                    Text("Birdie")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 16)

                    Text("Sign in to see posts from the people you follow on X.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: 270)
                        .padding(.top, 8)
                }
                .multilineTextAlignment(.center)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(UnitPoint(x: 0.5, y: 0.4), for: .alignment)
            .scrollBounceBehavior(.basedOnSize)

            Button {
                showingSignIn = true
            } label: {
                Text("Sign in with X")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.extraLarge)
            .tint(.accentColor)
            .frame(maxWidth: 360)
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        #if os(macOS)
        .frame(minWidth: 360, minHeight: 420)
        #endif
        .sheet(isPresented: $showingSignIn) { SignInView() }
    }

    private var appIcon: Image {
        #if os(macOS)
        Image(nsImage: NSApp.applicationIconImage)
        #else
        let icons = Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any]
        let primary = icons?["CFBundlePrimaryIcon"] as? [String: Any]
        let files = primary?["CFBundleIconFiles"] as? [String]
        if let name = files?.last, let image = UIImage(named: name) {
            return Image(uiImage: image)
        }
        return Image(systemName: "bird.fill")
        #endif
    }
}

#Preview {
    WelcomeView()
}
