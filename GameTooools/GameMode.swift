import SwiftUI

/// 顶部游戏选择：自定义（可编辑物价）或内置游戏的只读目录。
enum GameMode: String, CaseIterable, Identifiable {
    case custom
    case simcity

    var id: String { rawValue }

    var title: String {
        switch self {
        case .custom: return "自定义物价"
        case .simcity: return "SimCity BuildIt"
        }
    }

    var icon: String {
        switch self {
        case .custom: return "square.and.pencil"
        case .simcity: return "building.2"
        }
    }
}

/// 左上角的游戏切换菜单（iOS 原生 Menu）。
struct GameSwitchMenu: View {
    let current: GameMode
    let onSelect: (GameMode) -> Void

    var body: some View {
        Menu {
            ForEach(GameMode.allCases) { mode in
                Button {
                    if mode != current { onSelect(mode) }
                } label: {
                    Label(mode.title, systemImage: mode.icon)
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "gamecontroller")
                    .font(.system(size: 15, weight: .semibold))
                Text(current == .simcity ? "SimCity BuildIt" : "自定义")
                    .font(.headline)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(.primary)
            .contentShape(Rectangle())
        }
    }
}
