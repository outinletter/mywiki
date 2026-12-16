import Foundation
import WebKit

/// ChatGPT·Gemini·Claude의 "대화 공유" 링크를 화면 밖 웹뷰로 열어 글을 읽는다
/// (사용자가 직접 공유한 링크 하나만 연다. 페이지는 JavaScript로 그려져 단순 요청으로는 못 읽는다)
@MainActor
enum ConversationPage {
    /// 주소 또는 본문 속에서 대화 공유 링크를 찾는다. 본문이 길면 이미 내용이 담긴 것으로 본다
    static func link(text: String, url: String?) -> URL? {
        guard text.count < 500 else { return nil }
        let pattern = #"https://(chatgpt\.com/share|chat\.openai\.com/share|gemini\.google\.com/share|g\.co/gemini/share|claude\.ai/share)/[^\s"'<>]+"#
        for s in [url ?? "", text] {
            if let r = s.range(of: pattern, options: .regularExpression) { return URL(string: String(s[r])) }
        }
        return nil
    }

    /// 글이 더 늘지 않을 때까지 기다렸다가 돌려준다 (최대 25초)
    static func read(_ url: URL) async -> String? {
        let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        web.load(URLRequest(url: url))
        var previous = ""
        for _ in 0..<25 {
            try? await Task.sleep(for: .seconds(1))
            let script = "(document.querySelector('main') || document.body)?.innerText ?? ''"
            let text = ((try? await web.evaluateJavaScript(script)) as? String)?.trimmed ?? ""
            if !web.isLoading && text.count > 200 && text == previous { return text }
            previous = text
        }
        return nil
    }
}
