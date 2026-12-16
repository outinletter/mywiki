import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 공유 시트에서 "MyWiki"을 누르면 바로 대기열에 넣고 그 자리에서 분류·정리한다.
/// 실패하면 대기열에 남아 앱을 열 때 다시 시도된다.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        Task { @MainActor in
            let (text, url) = await extractShared()
            let close: () -> Void = { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) }
            let cancel: () -> Void = { [weak self] in self?.extensionContext?.cancelRequest(withError: CocoaError(.userCancelled)) }

            let root: AnyView
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && url == nil {
                // 가져온 것이 없으면 붙여넣기 화면
                root = AnyView(PasteView(onSave: { pasted in
                    SharedStore.appendToInbox(InboxItem(text: pasted))
                }, onClose: close, onCancel: cancel))
            } else {
                SharedStore.appendToInbox(InboxItem(text: text, url: url?.absoluteString))
                // 담기 화면 없이 바로 앱을 열어 앱에서 처리. 열기에 실패하면 여기서 처리한다.
                if openContainingApp(URL(string: "mywiki://process")!) {
                    close()
                    return
                }
                root = AnyView(ClassifyingView(onClose: close))
            }
            let host = UIHostingController(rootView: root)
            addChild(host)
            host.view.frame = view.bounds
            host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(host.view)
            host.didMove(toParent: self)
        }
    }

    /// 공유 확장에서 본 앱 열기. 확장에서는 UIApplication.open을 직접 부를 수 없어
    /// 응답자 체인에서 UIApplication을 찾아 open(_:options:completionHandler:)을 호출한다.
    private func openContainingApp(_ url: URL) -> Bool {
        let selector = NSSelectorFromString("openURL:options:completionHandler:")
        var responder: UIResponder? = self
        while let r = responder {
            if r.isKind(of: NSClassFromString("UIApplication")!), r.responds(to: selector) {
                typealias OpenFn = @convention(c) (NSObject, Selector, NSURL, NSDictionary, ((Bool) -> Void)?) -> Void
                let fn = unsafeBitCast(r.method(for: selector), to: OpenFn.self)
                fn(r, selector, url as NSURL, NSDictionary(), nil)
                return true
            }
            responder = r.next
        }
        return false
    }

    private func extractShared() async -> (String, URL?) {
        var texts: [String] = []
        var url: URL?
        for item in (extensionContext?.inputItems as? [NSExtensionItem]) ?? [] {
            for provider in item.attachments ?? [] {
                if url == nil, provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
                   let u = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL, !u.isFileURL {
                    url = u
                } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                          let s = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
                    texts.append(s)
                }
            }
            if texts.isEmpty, let s = item.attributedContentText?.string, !s.isEmpty { texts.append(s) }
        }
        // 텍스트가 링크 하나뿐이면 링크로 취급
        if url == nil, texts.count == 1, let u = URL(string: texts[0].trimmingCharacters(in: .whitespacesAndNewlines)),
           u.scheme?.hasPrefix("http") == true {
            return ("", u)
        }
        return (texts.joined(separator: "\n"), url)
    }
}

/// 공유 즉시 분류 진행 → 결과 표시 → 자동으로 닫힘
struct ClassifyingView: View {
    let onClose: () -> Void
    @State private var store = WikiStore()
    @State private var done = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Spacer()
                if !done {
                    ProgressView().controlSize(.large)
                    Text(store.status.isEmpty ? "MyWiki로 분류하는 중…" : store.status)
                        .font(.headline).multilineTextAlignment(.center)
                } else if let error = store.errorMessage {
                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 48)).foregroundStyle(.orange)
                    Text(error).multilineTextAlignment(.center)
                    if store.pendingCount > 0 {
                        Text("저장해 두었으니 MyWiki 앱을 열면 다시 정리합니다.")
                            .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                } else {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundStyle(.green)
                    Text("MyWiki에 담았습니다").font(.title3.bold())
                    if let result = store.lastResult {
                        Text(result).font(.body).multilineTextAlignment(.center).foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .navigationTitle("MyWiki")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(done ? "완료" : "닫기", action: onClose)
                }
            }
            .sensoryFeedback(.success, trigger: done && store.errorMessage == nil)
            .sensoryFeedback(.error, trigger: done && store.errorMessage != nil)
        }
        .task {
            await store.processInbox(autoTidy: false)
            done = true
            if store.errorMessage == nil {
                try? await Task.sleep(for: .seconds(1.8))
                onClose()
            }
        }
    }
}

/// 본문도 링크도 없을 때: 직접 붙여넣기
struct PasteView: View {
    let onSave: (String) -> Void
    let onClose: () -> Void
    let onCancel: () -> Void
    @State private var text = ""
    @State private var submitted = false

    var body: some View {
        if submitted {
            ClassifyingView(onClose: onClose)
        } else {
            NavigationStack {
                Form {
                    Section {
                        Label("공유된 내용이 없습니다. 답변 텍스트를 붙여넣으세요.", systemImage: "exclamationmark.triangle")
                            .font(.callout)
                    }
                    Section("내용") { TextEditor(text: $text).frame(minHeight: 200) }
                }
                .navigationTitle("MyWiki에 담기")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("취소", action: onCancel) }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("담기") { onSave(text); submitted = true }
                            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
    }
}
