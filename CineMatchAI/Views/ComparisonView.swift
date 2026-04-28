import SwiftUI

/// 三种预览对比模式：并排、滑块拖动、切换
struct ComparisonView: View {
    let original: NSImage
    let processed: NSImage
    let mode: PreviewMode

    // 缩放/平移状态
    @State private var scale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastScale: CGFloat = 1.0
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            Group {
                switch mode {
                case .sideBySide:
                    sideBySideView(size: geo.size)
                case .slider:
                    sliderView(size: geo.size)
                case .toggle:
                    toggleView(size: geo.size)
                }
            }
            .clipped()
        }
        .gesture(magnificationGesture)
        .gesture(panGesture)
        .onTapGesture(count: 2) {
            withAnimation(.easeInOut(duration: 0.3)) {
                scale = 1.0
                offset = .zero
                lastScale = 1.0
                lastOffset = .zero
            }
        }
    }

    // MARK: - 并排对比

    private func sideBySideView(size: CGSize) -> some View {
        HStack(spacing: 2) {
            VStack(spacing: 4) {
                Text("原图")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Image(nsImage: original)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .scaleEffect(scale)
                    .offset(offset)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Rectangle()
                .fill(Color.secondary.opacity(0.3))
                .frame(width: 2)

            VStack(spacing: 4) {
                Text("效果")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Image(nsImage: processed)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .scaleEffect(scale)
                    .offset(offset)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - 滑块拖动对比

    @State private var sliderPosition: CGFloat = 0.5

    private func sliderView(size: CGSize) -> some View {
        ZStack {
            // 效果图（底层，完整显示）
            Image(nsImage: processed)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .scaleEffect(scale)
                .offset(offset)

            // 原图（顶层，裁剪到左侧）
            GeometryReader { imageGeo in
                Image(nsImage: original)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: imageGeo.size.width, height: imageGeo.size.height)
                    .scaleEffect(scale)
                    .offset(offset)
                    .clipShape(
                        HorizontalClipShape(splitRatio: sliderPosition)
                    )
            }

            // 分割线 + 拖拽手柄
            GeometryReader { geo in
                let xPos = geo.size.width * sliderPosition

                ZStack {
                    // 竖线
                    Rectangle()
                        .fill(Color.white)
                        .frame(width: 2)
                        .position(x: xPos, y: geo.size.height / 2)
                        .shadow(color: .black.opacity(0.5), radius: 2)

                    // 拖拽手柄
                    Circle()
                        .fill(Color.white)
                        .frame(width: 32, height: 32)
                        .shadow(color: .black.opacity(0.3), radius: 4)
                        .overlay(
                            HStack(spacing: 2) {
                                Image(systemName: "chevron.left")
                                Image(systemName: "chevron.right")
                            }
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.gray)
                        )
                        .position(x: xPos, y: geo.size.height / 2)
                }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            sliderPosition = max(0.01, min(0.99, value.location.x / geo.size.width))
                        }
                )
            }

            // 标签
            VStack {
                HStack {
                    Text("原图")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.ultraThinMaterial)
                        .cornerRadius(4)

                    Spacer()

                    Text("效果")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.ultraThinMaterial)
                        .cornerRadius(4)
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)

                Spacer()
            }
        }
    }

    // MARK: - 切换对比

    @State private var showOriginal: Bool = false

    private func toggleView(size: CGSize) -> some View {
        ZStack {
            Image(nsImage: showOriginal ? original : processed)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .scaleEffect(scale)
                .offset(offset)
                .animation(.easeInOut(duration: 0.25), value: showOriginal)

            // 标签
            VStack {
                HStack {
                    Spacer()
                    Text(showOriginal ? "原图" : "效果")
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial)
                        .cornerRadius(6)
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)

                Spacer()

                Text("按住空格键查看原图")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.bottom, 8)
            }
        }
        .onKeyPress(.space, phases: .down) { _ in
            showOriginal = true
            return .handled
        }
        .onKeyPress(.space, phases: .up) { _ in
            showOriginal = false
            return .handled
        }
        .focusable()
    }

    // MARK: - 手势

    private var magnificationGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let newScale = lastScale * value.magnification
                scale = max(0.5, min(5.0, newScale))
            }
            .onEnded { value in
                lastScale = scale
            }
    }

    private var panGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                lastOffset = offset
            }
    }
}

// MARK: - 水平裁剪形状

/// 用于滑块模式的水平裁剪
struct HorizontalClipShape: Shape {
    var splitRatio: CGFloat

    var animatableData: CGFloat {
        get { splitRatio }
        set { splitRatio = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRect(CGRect(
            x: rect.minX,
            y: rect.minY,
            width: rect.width * splitRatio,
            height: rect.height
        ))
        return path
    }
}
