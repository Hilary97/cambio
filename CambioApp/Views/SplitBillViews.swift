import CambioCore
import SwiftUI

/// Who pays, one chip per person. The selected one is the person the cash row and the result talk
/// about; a charged one carries a check and can still be selected to undo its charge.
@MainActor
struct PeopleStripView: View {
    let store: CambioStore

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(0..<store.peopleCount, id: \.self) { index in
                        chip(index)
                    }
                }
                .padding(.horizontal, Metrics.screenPadding)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(store.personUnderEdit, anchor: .center) }
            .onChange(of: store.personUnderEdit) { _, index in
                proxy.scrollTo(index, anchor: .center)
            }
        }
        .padding(.horizontal, -Metrics.screenPadding)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CambioCopy.people)
    }

    private func chip(_ index: Int) -> some View {
        let isSelected = !store.shares.isEmpty && index == store.personUnderEdit
        let isCharged = store.isLocked(index)
        return Button {
            store.selectPerson(index)
        } label: {
            HStack(spacing: 4) {
                if isCharged {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.heavy))
                }
                Text(isSelected ? "Persona \(index + 1)" : "\(index + 1)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
            }
            .foregroundStyle(isSelected ? Theme.onInk : Theme.secondaryText)
            .padding(.horizontal, 12)
            .frame(minWidth: 46, minHeight: Metrics.touchTarget)
            .background(isSelected ? Theme.ink : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.innerRadius)
                    .strokeBorder(isSelected ? Color.clear : Theme.keyBorder)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .disabled(store.shares.isEmpty)
        .id(index)
        .accessibilityLabel(CambioCopy.personAccessibility(index: index, isCharged: isCharged))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// How many people pay, and what that comes to for each. One person means the bill is not split.
@MainActor
struct SplitSheet: View {
    let store: CambioStore

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            SplitSheetContent(store: store) { dismiss() }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Theme.card)
        .presentationDetents([.medium, .large])
        .presentationBackground(Theme.card)
    }
}

@MainActor
struct SplitSheetContent: View {
    let store: CambioStore
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(CambioCopy.splitBill)
                .font(.title3.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            Text(CambioCopy.splitShareSummary(totalCents: store.totalCents, people: store.splitCount))
                .foregroundStyle(Theme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)

            HStack {
                stepperButton("minus", label: CambioCopy.fewerPeople) {
                    store.setSplitCount(store.splitCount - 1)
                }
                .disabled(store.splitCount <= Split.minPeople)
                Spacer(minLength: 8)
                Text("\(store.splitCount)")
                    .font(.system(size: 52, weight: .bold))
                    .monospacedDigit()
                    .accessibilityLabel(CambioCopy.people)
                    .accessibilityValue("\(store.splitCount)")
                Spacer(minLength: 8)
                stepperButton("plus", label: CambioCopy.morePeople) {
                    store.setSplitCount(store.splitCount + 1)
                }
                .disabled(store.splitCount >= Split.maxPeople)
            }
            .padding(.vertical, 22)

            Button(action: done) {
                Text(CambioCopy.done)
                    .font(.headline)
                    .foregroundStyle(Theme.onInk)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Theme.ink)
                    .clipShape(RoundedRectangle(cornerRadius: Metrics.blockRadius - 4))
            }
            .buttonStyle(PressableStyle())
        }
        .padding(20)
        .padding(.top, 8)
        .foregroundStyle(Theme.text)
    }

    private func stepperButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title.weight(.medium))
                .frame(width: 64, height: 64)
                .background(Theme.soft)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.blockRadius - 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}
