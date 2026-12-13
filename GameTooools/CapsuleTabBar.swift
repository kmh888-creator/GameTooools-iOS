import SwiftUI

/// iOS 18 风格的扁平胶囊底栏：整体是一条半透明胶囊，选中项是内部一枚淡色胶囊。
struct CapsuleTabBar: View {
    let tabs: [ToolTab]
    @Binding var selection: String

    @Namespace private var pill

    var body: some View {
        HStack(spacing: 4) {
            ForEach(tabs) { tab in
                tabItem(tab)
            }
        }
        .padding(6)
        .background(.regularMaterial, in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.10), radius: 14, x: 0, y: 6)
        .padding(.horizontal, 28)
        .padding(.top, 6)
        .padding(.bottom, 6)
    }

    @ViewBuilder
    private func tabItem(_ tab: ToolTab) -> some View {
        let isSelected = tab.id == selection

        Button {
            guard !isSelected else { return }
            withAnimation(.snappy(duration: 0.24)) {
                selection = tab.id
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 15, weight: .semibold))
                Text(tab.title)
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
            .padding(.horizontal, 16)
            .frame(height: 40)
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(Color.accentColor.opacity(0.14))
                        .matchedGeometryEffect(id: "pill", in: pill)
                }
            }
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
