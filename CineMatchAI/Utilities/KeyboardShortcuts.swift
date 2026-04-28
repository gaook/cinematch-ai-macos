import SwiftUI

/// 键盘快捷键修饰符
struct KeyboardNavigationModifier: ViewModifier {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var styleLibrary: StyleLibraryVM
    let processor: ImageProcessorVM

    private static let digitCharacters = CharacterSet(charactersIn: "123456789")

    func body(content: Content) -> some View {
        content
            .onKeyPress(.leftArrow) {
                navigateStyle(direction: -1)
                return .handled
            }
            .onKeyPress(.rightArrow) {
                navigateStyle(direction: 1)
                return .handled
            }
            .onKeyPress(characters: Self.digitCharacters) { keyPress in
                if let digit = keyPress.characters.first?.wholeNumberValue, digit >= 1, digit <= 9 {
                    selectStyleByIndex(digit - 1)
                    return .handled
                }
                return .ignored
            }
    }

    /// 左右方向键切换风格
    private func navigateStyle(direction: Int) {
        let styles = styleLibrary.allStyles
        guard !styles.isEmpty else { return }

        if let current = appState.selectedStyle,
           let currentIndex = styles.firstIndex(of: current) {
            let newIndex = (currentIndex + direction + styles.count) % styles.count
            processor.applyStyle(styles[newIndex], appState: appState)
        } else {
            processor.applyStyle(styles[0], appState: appState)
        }
    }

    /// 数字键快选
    private func selectStyleByIndex(_ index: Int) {
        let list = appState.recommendations.isEmpty
            ? styleLibrary.allStyles
            : appState.recommendations.map { $0.style }

        guard index < list.count else { return }
        processor.applyStyle(list[index], appState: appState)
    }
}

extension View {
    func keyboardStyleNavigation(processor: ImageProcessorVM) -> some View {
        modifier(KeyboardNavigationModifier(processor: processor))
    }
}
