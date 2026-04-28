import SwiftUI
import UniformTypeIdentifiers

/// 主视图 — 整合上传、风格浏览、预览三个区域
struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var styleLibrary: StyleLibraryVM
    @StateObject private var processor = ImageProcessorVM()

    var body: some View {
        VStack(spacing: 0) {
            // MARK: - 顶部标题栏
            headerBar

            Divider()

            if appState.originalImage == nil {
                // MARK: - 空状态：上传区
                uploadZone
            } else {
                // MARK: - 已加载图片：风格 + 预览
                VStack(spacing: 0) {
                    // 风格浏览器
                    styleBrowser
                        .frame(height: 165)

                    Divider()

                    // 图片预览区
                    imagePreview
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    Divider()

                    // 底部工具栏
                    bottomToolbar
                        .frame(height: 50)
                }
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .fileImporter(
            isPresented: $appState.showFileImporter,
            allowedContentTypes: Constants.supportedImageTypes,
            allowsMultipleSelection: false
        ) { result in
            handleFileImport(result)
        }
        .onDrop(of: [.image, .fileURL], isTargeted: nil) { providers in
            handleDrop(providers)
            return true
        }
    }

    // MARK: - 顶部栏

    private var headerBar: some View {
        HStack {
            Image(systemName: "film")
                .font(.title2)
                .foregroundColor(.accentColor)
            Text("CineMatch AI")
                .font(.title2.bold())
            Text("电影色彩风格")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Spacer()

            if appState.originalImage != nil {
                Button(action: { appState.showFileImporter = true }) {
                    Label("打开其他图片", systemImage: "photo.badge.plus")
                }

                Button(action: { appState.reset() }) {
                    Label("清除", systemImage: "xmark.circle")
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
    }

    // MARK: - 上传区

    private var uploadZone: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 64))
                .foregroundColor(.secondary)

            Text("拖拽图片到此处")
                .font(.title2)
                .foregroundColor(.primary)

            Text("或点击下方按钮选择文件")
                .font(.subheadline)
                .foregroundColor(.secondary)

            HStack(spacing: 16) {
                Button(action: { appState.showFileImporter = true }) {
                    Label("选择图片", systemImage: "folder")
                        .frame(minWidth: 120)
                }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)

                Button(action: pasteFromClipboard) {
                    Label("粘贴 ⌘V", systemImage: "doc.on.clipboard")
                        .frame(minWidth: 120)
                }
                .controlSize(.large)
                .buttonStyle(.bordered)
            }

            Text("支持 JPG、PNG、WEBP、HEIC 格式，最大 30MB")
                .font(.caption)
                .foregroundColor(.secondary)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            appState.showFileImporter = true
        }
    }

    // MARK: - 风格浏览器

    @Namespace private var styleScrollSpace

    private var styleBrowser: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("电影风格")
                    .font(.headline)

                if appState.isAnalyzing {
                    ProgressView()
                        .scaleEffect(0.7)
                    Text("分析中…")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                // 分类过滤
                Picker("分类", selection: $styleLibrary.selectedCategory) {
                    Text("全部").tag(nil as StyleCategory?)
                    ForEach(StyleCategory.allCases, id: \.self) { cat in
                        Text(cat.displayName).tag(cat as StyleCategory?)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 120)

                Text("\(displayedStyles.count) 种风格")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal)
            .padding(.top, 8)

            // 带左右导航箭头的滚动区
            HStack(spacing: 0) {
                // 左箭头
                Button(action: { scrollToAdjacentStyle(direction: -1) }) {
                    Image(systemName: "chevron.left")
                        .font(.title3)
                        .frame(width: 28, height: 100)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)

                // 横向滚动
                ScrollViewReader { scrollProxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 12) {
                            ForEach(displayedStyles) { style in
                                StyleCardView(
                                    style: style,
                                    isSelected: appState.selectedStyle == style,
                                    score: scoreForStyle(style)
                                ) {
                                    processor.applyStyle(style, appState: appState)
                                }
                                .id(style.id)
                            }
                        }
                        .padding(.horizontal, 4)
                        .padding(.bottom, 8)
                    }
                    .onChange(of: appState.selectedStyle) { _, newStyle in
                        if let id = newStyle?.id {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                scrollProxy.scrollTo(id, anchor: .center)
                            }
                        }
                    }
                }

                // 右箭头
                Button(action: { scrollToAdjacentStyle(direction: 1) }) {
                    Image(systemName: "chevron.right")
                        .font(.title3)
                        .frame(width: 28, height: 100)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
            }
        }
    }

    /// 当前展示的风格列表（应用分类过滤）
    private var displayedStyles: [MovieStyle] {
        // 推荐的排在前面
        let base = styleLibrary.filteredStyles
        guard !appState.recommendations.isEmpty else { return base }

        let recIds = Set(appState.recommendations.map { $0.style.id })
        let recommended = appState.recommendations.map { $0.style }.filter { base.contains($0) }
        let others = base.filter { !recIds.contains($0.id) }
        return recommended + others
    }

    /// 左右导航到相邻风格
    private func scrollToAdjacentStyle(direction: Int) {
        let styles = displayedStyles
        guard !styles.isEmpty else { return }

        if let current = appState.selectedStyle,
           let idx = styles.firstIndex(of: current) {
            let newIdx = max(0, min(styles.count - 1, idx + direction))
            processor.applyStyle(styles[newIdx], appState: appState)
        } else {
            processor.applyStyle(styles[direction > 0 ? 0 : styles.count - 1], appState: appState)
        }
    }

    // MARK: - 图片预览区

    private var imagePreview: some View {
        Group {
            if appState.isProcessing {
                VStack {
                    ProgressView("应用风格中…")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let original = appState.originalImage,
                      let processed = appState.processedImage {
                VStack(spacing: 0) {
                    // 分析面板
                    if let analysis = appState.analysis {
                        AnalysisPanelView(analysis: analysis)
                            .padding(.horizontal, 8)
                            .padding(.top, 4)
                    }

                    // 对比预览
                    ComparisonView(
                        original: original,
                        processed: processed,
                        mode: appState.previewMode
                    )
                }
            } else if let original = appState.originalImage {
                VStack {
                    // 分析面板
                    if let analysis = appState.analysis {
                        AnalysisPanelView(analysis: analysis)
                            .padding(.horizontal, 8)
                            .padding(.top, 4)
                    }

                    Spacer()

                    Text("选择一种风格开始")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Image(nsImage: original)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .padding()

                    Spacer()
                }
            }
        }
    }

    // MARK: - 底部工具栏

    private var bottomToolbar: some View {
        HStack(spacing: 16) {
            // 强度滑块
            if appState.selectedStyle != nil {
                IntensitySliderView(
                    intensity: $appState.intensity,
                    onChanged: { newValue in
                        processor.updateIntensity(newValue, appState: appState)
                    }
                )
            }

            Spacer()

            // 预览模式切换
            Picker("", selection: $appState.previewMode) {
                ForEach(PreviewMode.allCases) { mode in
                    Image(systemName: mode.iconName)
                        .tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 120)

            // 导出按钮
            Button(action: { appState.showExportSheet = true }) {
                Label("导出", systemImage: "square.and.arrow.up")
            }
            .disabled(appState.processedCIImage == nil)
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal)
        .sheet(isPresented: $appState.showExportSheet) {
            ExportSheet()
                .environmentObject(appState)
        }
    }

    // MARK: - 辅助方法

    private func scoreForStyle(_ style: MovieStyle) -> Double? {
        appState.recommendations.first(where: { $0.style.id == style.id })?.score
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }

        if let nsImage = NSImage(contentsOf: url) {
            processor.loadImage(nsImage, appState: appState, styleLibrary: styleLibrary)
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) {
        guard let provider = providers.first else { return }

        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                if let data = data, let nsImage = NSImage(data: data) {
                    Task { @MainActor in
                        processor.loadImage(nsImage, appState: appState, styleLibrary: styleLibrary)
                    }
                }
            }
        }
    }

    private func pasteFromClipboard() {
        let pasteboard = NSPasteboard.general
        guard let data = pasteboard.data(forType: .tiff) ?? pasteboard.data(forType: .png),
              let nsImage = NSImage(data: data) else {
            appState.errorMessage = "剪贴板中没有图片"
            return
        }
        processor.loadImage(nsImage, appState: appState, styleLibrary: styleLibrary)
    }
}
