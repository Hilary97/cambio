import CambioCore
import SwiftUI

/// The app name and the only way into splitting the bill.
@MainActor
struct HeaderView: View {
    let store: CambioStore
    let split: () -> Void

    var body: some View {
        HStack {
            Text(CambioCopy.appTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button(action: split) {
                HStack(spacing: 7) {
                    Image(systemName: "person.2")
                    Text(CambioCopy.splitButton(people: store.splitCount))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
                .frame(minHeight: Metrics.touchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
        }
    }
}

/// `Nueva operación` clears at once —a cashier must not wait for a confirmation— and the way back
/// floats over the screen for five seconds and then forgets itself. Any edit closes it sooner,
/// because undoing after starting the next sale would throw the new numbers away.
@MainActor
struct UndoToast: View {
    let store: CambioStore

    var body: some View {
        HStack(spacing: 8) {
            Text(CambioCopy.operationCleared)
                .font(.subheadline)
            Spacer(minLength: 8)
            Button {
                store.undoReset()
            } label: {
                Text(CambioCopy.undo)
                    .font(.subheadline.weight(.bold))
                    .underline()
                    .padding(.horizontal, 12)
                    .frame(minHeight: Metrics.touchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
        }
        .foregroundStyle(Theme.onInk)
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .frame(minHeight: 48)
        .background(Theme.ink)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.keyRadius))
        .task {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            store.dismissResetUndo()
        }
    }
}
