import CambioCore
import SwiftUI

/// The app entry point. All the work lives in `RootView`; the store is created there so a
/// fresh operation always starts from a clean state.
@main
struct Cambio: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
