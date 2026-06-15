import SwiftUI

@main
struct GuitarTunerApp: App {
    @State private var model = TunerModel()

    var body: some Scene {
        WindowGroup {
            TunerView(model: model)
                .preferredColorScheme(.dark)
        }
    }
}
