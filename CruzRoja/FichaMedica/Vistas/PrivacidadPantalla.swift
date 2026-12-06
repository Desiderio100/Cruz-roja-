import SwiftUI

private struct OcultarEnSelector: ViewModifier {
    @Environment(\.scenePhase) private var fase

    func body(content: Content) -> some View {
        content.overlay {
            if fase != .active {
                ZStack {
                    Color(.systemBackground).ignoresSafeArea()
                    Image(systemName: "lock.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

extension View {
    func ocultarEnSelector() -> some View {
        modifier(OcultarEnSelector())
    }
}
