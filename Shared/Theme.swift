import SwiftUI
import UIKit

/// 화면 테마: 기본은 Google처럼 밝게, 설정에서 어두운 파스텔 선택
enum AppTheme: String, CaseIterable, Identifiable {
    case light, dark, system
    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: String(localized: "밝게")
        case .dark: String(localized: "어둡게 (파스텔)")
        case .system: String(localized: "시스템 설정 따르기")
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .light: .light
        case .dark: .dark
        case .system: nil
        }
    }
}

enum Theme {
    /// 밝게: Google 블루 / 어둡게: 파스텔 블루
    static let accent = dynamic(light: (0.10, 0.45, 0.91), dark: (0.66, 0.78, 1.00))
    /// 화면 바탕: 웜 아이보리 (어둡게: 따뜻한 짙은 회색)
    static let background = dynamic(light: (0.980, 0.969, 0.945), dark: (0.110, 0.102, 0.090))
    /// 홈 상단의 크림색 (어둡게: 짙은 갈색)
    static let headerTint = dynamic(light: (0.973, 0.910, 0.800), dark: (0.180, 0.149, 0.102))
    /// 카드·행 바탕
    static let surface = dynamic(light: (1, 1, 1), dark: (0.169, 0.157, 0.141))

    static func dynamic(light: (Double, Double, Double), dark: (Double, Double, Double)) -> Color {
        Color(UIColor { trait in
            let c = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
}

extension View {
    /// 목록·폼 바탕을 테마 색으로
    func themedBackground() -> some View {
        scrollContentBackground(.hidden).background(Theme.background)
    }
}
