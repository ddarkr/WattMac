import SwiftUI

// Keep one copy of the controls alive as asynchronous sections change the popover height.
struct PopoverViewport: View {
    let content: PopoverView
    let maxHeight: CGFloat
    @State private var contentHeight: CGFloat?

    var body: some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: PopoverView.width, height: min(contentHeight ?? maxHeight, maxHeight))
    }
}
