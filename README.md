# GameTooools-iOS

**GameTooools** 的 iOS 版本，采用 **iOS 18 原生扁平** 视觉：系统级字体与层级、半透明材质的胶囊底栏、原生的 `List` / `searchable` / `contextMenu` 交互，不做仿制皮肤。

当前只接入「物价统计器」一个工具，底部胶囊栏预留扩展位。

## 已实现：物价统计器

- **添加 / 编辑物品**：物品名称、最低价、最高价、类型（类型从列表中选择）。
- **列表**：名称 + 价格区间 + 类型胶囊标签，按更新时间倒序。
- **长按卡片**（`contextMenu`）：编辑 / 详细信息 / 删除；删除前二次确认。也支持左滑删除。
- **详细信息**：名称、最低价、最高价、价差、类型、创建时间、更新时间。
- **搜索**：顶部原生 `searchable`，按名称实时过滤（忽略大小写）。
- **类型筛选**：横向胶囊筛选条，选项**只来自搜索结果中出现过的类型**；搜索把已选类型排除后自动回到「全部」。
- **类型管理**：主界面右上角进入。新增、点一下重命名（物品一起改名）、左滑删除（该类型物品归入「未分类」，不删数据）。
- **存储**：JSON 写在 App 沙盒 `Application Support/pricelist.json`，数据只在本机。

## 底部栏怎么加新工具

1. 新建一个 SwiftUI 页面（如 `CalculatorView`）。
2. 在 `RootView.swift` 的 `tabs` 数组里加一条 `ToolTab(id:title:systemImage:)`。
3. 在 `RootView` 里按 `selection` 切换对应页面即可，胶囊栏会自动多一项。

## 构建

需要 macOS + Xcode 16（iOS 18 SDK）。工程用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 生成，仓库里不放 `.xcodeproj`：

```bash
brew install xcodegen
xcodegen generate
open GameTooools.xcodeproj
```

- Bundle ID：`com.gametoolbox.gametooools`
- 部署目标：iOS 17.0+
- 显示名：GameTools（产品全名 GameTooools）

## 无签名 IPA

`.github/workflows/build-ipa.yml` 在 macOS runner 上执行 `xcodebuild`（关闭签名）后打包成 `GameTooools-unsigned.ipa`，作为构建产物上传，也会挂到 Release 上。

无签名包需要自行签名安装（Sideloadly / AltStore / 自签工具），或在 Xcode 里换成自己的 Team 直接跑真机。

- 包名：`com.gametoolbox.gametooools`
- 最低系统：iOS 17.0（要求 arm64 真机，M 系列 Mac 也能直接跑）
- 首次安装后需在「设置 → 通用 → VPN与设备管理」里信任描述文件（自签场景）
