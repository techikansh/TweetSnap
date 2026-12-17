import SwiftUI

@MainActor
final class PillStatus: ObservableObject {
    enum State: Equatable {
        case working, copied, copiedPartly
        case failed(String)
    }

    @Published var state = State.working
}

struct PillView: View {
    @ObservedObject var status: PillStatus

    var body: some View {
        HStack(spacing: 10) {
            icon.frame(width: 20, height: 20)
            Text(message).font(.system(size: 16, weight: .semibold)).multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .foregroundStyle(.white)
        .background(Color(white: 0.16), in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(0.14)))
        .animation(.snappy(duration: 0.2), value: status.state)
        // Fills the screen so the pill can grow when its message changes.
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder
    private var icon: some View {
        switch status.state {
        case .working: ProgressView().tint(.white)
        case .copied, .copiedPartly: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
        }
    }

    private var message: String {
        switch status.state {
        case .working: "Copying…"
        case .copied: "Copied"
        case .copiedPartly: "Copied, but this long post is cut off"
        case .failed(let reason): reason
        }
    }
}
