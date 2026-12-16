import SwiftUI
import WebKit

/// 앱 안에서 구글 검색 → "위키에 저장"
/// 선택한 글이 있으면 그 부분만, 구글 검색 결과면 검색어만, 그 밖의 페이지는 본문을 담는다.
struct BrowserView: View {
    @Environment(WikiStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var model = BrowserModel()
    @State private var address: String
    @State private var savedCount = 0
    @State private var savedURL: URL?     // 저장한 페이지에서는 버튼을 흐리게
    @State private var notice: String?
    @State private var needsSelection = false
    @FocusState private var editing: Bool

    private let photo: Data?

    init(query: String = "", photo: Data? = nil) {
        self.photo = photo
        _address = State(initialValue: query)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                addressField
                if model.isLoading {
                    ProgressView(value: model.progress).accessibilityLabel("페이지 불러오는 중")
                }
                ZStack {
                    WebView(webView: model.webView)
                    if let error = model.loadError {
                        ContentUnavailableView {
                            Label("페이지를 열 수 없습니다", systemImage: "wifi.exclamationmark")
                        } description: {
                            Text(error)
                        } actions: {
                            Button("다시 시도") { model.retry() }.buttonStyle(.borderedProminent)
                        }
                        .background(Theme.background)
                    } else if model.url == nil && !model.isLoading {
                        ContentUnavailableView("검색어를 입력하세요", systemImage: "magnifyingglass",
                                               description: Text("원하는 글을 선택하고 \"위키에 저장\"을 누르면 그 부분만 담습니다."))
                            .background(Theme.background)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { statusArea }
            .navigationTitle("웹 검색")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDismissButton()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기", systemImage: "xmark") { dismiss() }.keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSaved ? "저장됨" : "위키에 저장") { Task { await save() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(isSaved || model.url == nil || model.isLoading || model.loadError != nil)
                        .keyboardShortcut("s", modifiers: .command)
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button("뒤로", systemImage: "chevron.left") { model.webView.goBack() }
                        .disabled(!model.canGoBack)
                        .keyboardShortcut("[", modifiers: .command)
                    Button("앞으로", systemImage: "chevron.right") { model.webView.goForward() }
                        .disabled(!model.canGoForward)
                        .keyboardShortcut("]", modifiers: .command)
                    Spacer()
                    Button("새로고침", systemImage: "arrow.clockwise") { model.retry() }
                        .disabled(model.url == nil)
                        .keyboardShortcut("r", modifiers: .command)
                }
            }
            .sensoryFeedback(.success, trigger: savedCount)
            .alert("담을 글을 선택해 주세요", isPresented: $needsSelection) {
                Button("확인", role: .cancel) {}
            } message: {
                Text("사진 검색 결과에서 원하는 글을 길게 눌러 선택한 뒤 \"위키에 저장\"을 누르세요.")
            }
            .onAppear {
                guard model.url == nil else { return }
                if let photo {
                    model.search(photo: photo)
                } else if address.trimmingCharacters(in: .whitespaces).isEmpty {
                    editing = true
                } else {
                    model.open(address)
                }
            }
            .onChange(of: model.url) { _, url in
                notice = nil
                if !editing, let url {
                    address = Self.isPhotoResult(url) ? "" : GoogleURL.query(from: url.absoluteString) ?? url.absoluteString
                }
            }
        }
    }

    private var isSaved: Bool { savedURL != nil && savedURL == model.url }

    private var addressField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Google 검색 또는 주소 입력", text: $address)
                .focused($editing)
                .keyboardType(.webSearch)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit { model.open(address) }
            if editing && !address.isEmpty {
                Button { address = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("검색어 지우기")
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(Color(.tertiarySystemFill), in: .capsule)
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    @ViewBuilder private var statusArea: some View {
        if store.isWorking || notice != nil || store.errorMessage != nil {
            HStack(spacing: 10) {
                if store.isWorking {
                    ProgressView()
                    Text(store.status.isEmpty ? String(localized: "정리 중…") : store.status)
                } else if let error = store.errorMessage {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(error)
                } else if let notice {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    Text(notice)
                }
                Spacer(minLength: 0)
            }
            .font(.callout)
            .padding(12)
            .background(.regularMaterial, in: .rect(cornerRadius: 14))
            .padding(.horizontal, 12).padding(.bottom, 6)
            .accessibilityElement(children: .combine)
        }
    }

    private static func isPhotoResult(_ url: URL) -> Bool {
        url.host?.contains("google.") == true && url.path == "/search"
            && GoogleURL.query(from: url.absoluteString)?.isEmpty != false
    }

    private func save() async {
        guard let url = model.url?.absoluteString else { return }
        var text = await model.evaluate("window.getSelection().toString()")
        // 구글 검색 결과 화면은 긁어오지 않고 검색어로 정리한다
        if text.isEmpty && GoogleURL.query(from: url) == nil {
            text = await model.evaluate("(document.querySelector('article, main') || document.body).innerText")
        }
        // 사진 검색 결과는 검색어가 없어 선택한 글이 있어야 담을 수 있다
        if text.isEmpty, let current = model.url, Self.isPhotoResult(current) {
            notice = nil
            needsSelection = true
            return
        }
        savedCount += 1
        savedURL = model.url
        store.errorMessage = nil
        notice = store.isOnline ? String(localized: "저장했습니다. 사전에 정리합니다.")
                                : String(localized: "저장했습니다. 연결되면 자동으로 정리합니다.")
        // 시트를 닫아도 정리는 계속된다
        let store = store
        Task { await store.addManually(text: String(text.prefix(12000)), url: url, note: nil) }
    }
}

@MainActor @Observable
final class BrowserModel: NSObject, WKNavigationDelegate, WKUIDelegate {
    @ObservationIgnored let webView = WKWebView()
    var url: URL?
    var isLoading = false
    var progress = 0.0
    var canGoBack = false
    var canGoForward = false
    var loadError: String?
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    @ObservationIgnored private var requested: URLRequest?

    override init() {
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        // 구글은 주소만 바뀌는 이동이 많아 KVO로 상태를 따라간다
        let sync: @Sendable () -> Void = { [weak self] in
            MainActor.assumeIsolated { self?.syncState() }
        }
        observations = [
            webView.observe(\.url) { _, _ in sync() },
            webView.observe(\.isLoading) { _, _ in sync() },
            webView.observe(\.estimatedProgress) { _, _ in sync() },
            webView.observe(\.canGoBack) { _, _ in sync() },
            webView.observe(\.canGoForward) { _, _ in sync() }
        ]
    }

    private func syncState() {
        url = webView.url
        isLoading = webView.isLoading
        progress = webView.estimatedProgress
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }

    func open(_ input: String) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let target: URL?
        if !text.contains(" "), text.contains("."),
           let u = URL(string: text.contains("://") ? text : "https://\(text)"), u.scheme?.hasPrefix("http") == true {
            target = u
        } else {
            var c = URLComponents(string: "https://www.google.com/search")
            // udm=50: 구글 AI 모드를 기본으로
            c?.queryItems = [URLQueryItem(name: "q", value: text), URLQueryItem(name: "udm", value: "50")]
            target = c?.url
        }
        guard let target else { return }
        load(URLRequest(url: target))
    }

    /// 사진을 줄이고(위치 등 메타데이터 제거) 구글 렌즈에 올려 결과를 연다
    func search(photo: Data) {
        guard let image = UIImage(data: photo) else {
            loadError = String(localized: "사진을 읽을 수 없습니다. 다른 사진을 골라 주세요.")
            return
        }
        let scale = min(1, 1200 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let jpeg = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.85) { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        let boundary = "mywiki-\(UUID().uuidString)"
        var body = Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"encoded_image\"; filename=\"photo.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8)
        body.append(jpeg)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        var request = URLRequest(url: URL(string: "https://lens.google.com/v3/upload?ep=ccm&hl=ko&st=\(Int(Date().timeIntervalSince1970 * 1000))")!)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        load(request)
    }

    private func load(_ request: URLRequest) {
        requested = request
        loadError = nil
        webView.load(request)
    }

    func retry() {
        loadError = nil
        if let requested, webView.url == nil { webView.load(requested) } else { webView.reload() }
    }

    func evaluate(_ script: String) async -> String {
        let result = try? await webView.evaluateJavaScript(script)
        return (result as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loadError = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        loadError = error.localizedDescription
    }

    // 새 창 링크는 같은 화면에서 연다
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        webView.load(navigationAction.request)
        return nil
    }
}

/// 시스템 카메라
struct CameraPicker: UIViewControllerRepresentable {
    let onCapture: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let data = (info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9) { parent.onCapture(data) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

private struct WebView: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
