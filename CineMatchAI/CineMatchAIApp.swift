import SwiftUI

@main
struct CineMatchAIApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var styleLibrary = StyleLibraryVM()

    var body: some Scene {
        // 主窗口
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .environmentObject(styleLibrary)
                .frame(minWidth: 900, minHeight: 650)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1200, height: 800)
        .commands {
            // 文件菜单
            CommandGroup(replacing: .newItem) {
                Button("打开图片…") {
                    appState.showFileImporter = true
                }
                .keyboardShortcut("o", modifiers: .command)

                Button("导出…") {
                    appState.showExportSheet = true
                }
                .keyboardShortcut("e", modifiers: .command)
                .disabled(appState.processedImage == nil)

                Divider()

                Button("粘贴图片") {
                    appState.pasteRequested = true
                }
                .keyboardShortcut("v", modifiers: .command)
            }

            // 视图菜单 — 预览模式
            CommandGroup(after: .toolbar) {
                Picker("预览模式", selection: $appState.previewMode) {
                    ForEach(PreviewMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }

                Divider()

                Button("重置缩放") {
                    appState.resetZoomRequested = true
                }
                .keyboardShortcut("0", modifiers: .command)
            }
        }

        // 批量处理窗口
        Window("批量处理", id: "batch") {
            BatchView()
                .environmentObject(appState)
                .environmentObject(styleLibrary)
                .frame(minWidth: 600, minHeight: 400)
        }
        .defaultSize(width: 700, height: 500)

        // 设置
        #if os(macOS)
        Settings {
            SettingsView()
                .environmentObject(appState)
        }
        #endif
    }
}

// MARK: - 设置视图

struct SettingsView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem { Label("通用", systemImage: "gear") }

            ShortcutsSettingsView()
                .tabItem { Label("快捷键", systemImage: "keyboard") }
        }
        .padding()
        .frame(width: 450, height: 300)
    }
}

struct GeneralSettingsView: View {
    @AppStorage("defaultExportFormat") private var defaultFormat = "JPEG"
    @AppStorage("defaultQuality") private var defaultQuality = 0.92
    @AppStorage("includeWatermark") private var includeWatermark = false

    var body: some View {
        Form {
            Section("导出默认设置") {
                Picker("格式", selection: $defaultFormat) {
                    Text("JPEG").tag("JPEG")
                    Text("PNG").tag("PNG")
                    Text("HEIF").tag("HEIF")
                }

                HStack {
                    Text("质量")
                    Slider(value: $defaultQuality, in: 0.1...1.0)
                    Text("\(Int(defaultQuality * 100))%")
                        .monospacedDigit()
                        .frame(width: 40)
                }

                Toggle("默认添加水印", isOn: $includeWatermark)
            }
        }
        .formStyle(.grouped)
    }
}

struct ShortcutsSettingsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("键盘快捷键")
                .font(.headline)

            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 8) {
                shortcutRow("⌘O", "打开图片")
                shortcutRow("⌘E", "导出")
                shortcutRow("⌘V", "粘贴图片")
                shortcutRow("←→", "切换风格")
                shortcutRow("1-9", "快选风格")
                shortcutRow("空格", "按住查看原图（切换模式）")
                shortcutRow("⌘0", "重置缩放")
            }

            Spacer()
        }
        .padding()
    }

    private func shortcutRow(_ key: String, _ action: String) -> some View {
        GridRow {
            Text(key)
                .font(.system(.body, design: .monospaced).bold())
                .frame(width: 60, alignment: .trailing)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(4)

            Text(action)
                .foregroundColor(.secondary)
        }
    }
}
