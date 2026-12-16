import SwiftUI

struct SettingsView: View {
    @Environment(WikiStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var showsDone = true
    @State private var models: [String] = []
    @State private var connection: ConnectionState = .idle
    @State private var keyDraft = ""
    @State private var confirmDeleteAll = false

    enum ConnectionState: Equatable { case idle, checking, ok, failed(String) }

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            Form {
                // 1. 제공사
                Section {
                    Picker("AI 제공사", selection: $store.provider) {
                        ForEach(LLMProvider.allCases) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("AI 제공사")
                }

                // 2. API 키 + 연결 상태
                Section {
                    HStack {
                        SecureField("API 키 붙여넣기", text: $keyDraft)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onSubmit { Task { await saveKeyAndConnect() } }
                        if !keyDraft.isEmpty && keyDraft != store.apiKey {
                            Button("확인") { Task { await saveKeyAndConnect() } }
                                .buttonStyle(.borderedProminent)
                        }
                    }
                    connectionRow
                    Link(destination: store.provider.keyURL) {
                        Label("API 키 발급받기", systemImage: "key")
                    }
                } header: {
                    Text("API 키")
                } footer: {
                    Text(store.provider == .openai || store.provider == .claude
                         ? "API는 사용량만큼 요금이 청구됩니다(ChatGPT Plus·Claude Pro 구독과 별개). 정리할 내용은 선택한 제공사로 전송되며, 키는 이 기기의 키체인에만 저장됩니다."
                         : "정리할 내용은 선택한 제공사로 전송됩니다. 키는 이 기기의 키체인에만 저장되며, 제공사별로 따로 보관됩니다.")
                }

                // 3. 모델 (연결되면 실제 사용 가능한 목록에서 고름)
                Section {
                    if models.isEmpty {
                        LabeledContent("모델", value: store.model)
                    } else {
                        Picker("모델", selection: $store.model) {
                            ForEach(models, id: \.self) { Text($0).tag($0) }
                        }
                        .pickerStyle(.navigationLink)
                    }
                } header: {
                    Text("모델")
                } footer: {
                    switch store.provider {
                    case .groq: Text("키를 확인하면 사용 가능한 모델 중 가장 알맞은 것을 자동으로 고릅니다. (추천: gpt-oss-120b)")
                    case .gemini: Text("키를 확인하면 flash-lite 모델을 자동으로 고릅니다. 혼잡하면 다른 flash 모델로 전환합니다.")
                    case .openai: Text("키를 확인하면 사용 가능한 모델 중 가벼운(mini) 모델을 먼저 고릅니다.")
                    case .claude: Text("기본은 Claude Opus 5.5입니다. 비용을 줄이려면 Sonnet이나 Haiku를 고르세요.")
                    }
                }

                // 4. 정리 스타일
                Section {
                    TextField("예: 초등학생도 이해하게 쉽게 / 핵심 3줄 요약을 맨 앞에",
                              text: $store.styleGuide, axis: .vertical)
                        .lineLimit(2...5)
                } header: {
                    Text("정리 스타일")
                } footer: {
                    Text("모든 항목을 정리할 때 항상 따릅니다.")
                }

                // 5. 화면
                Section("화면") {
                    Picker("테마", selection: $store.theme) {
                        ForEach(AppTheme.allCases) { Text($0.title).tag($0) }
                    }
                }

                // 6. 데이터
                Section("데이터") {
                    LabeledContent("항목 수", value: "\(store.topics.count)")
                    ShareLink(item: ExportFile(data: SharedStore.exportData(store.topics)),
                              preview: SharePreview("MyWiki.json")) {
                        Label("MyWiki 내보내기 (JSON)", systemImage: "square.and.arrow.up")
                    }
                    Button(role: .destructive) { confirmDeleteAll = true } label: {
                        Label("MyWiki 전체 삭제", systemImage: "trash")
                    }
                    .disabled(store.topics.isEmpty)
                }
            }
            .themedBackground()
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDismissButton()
            .toolbar {
                if showsDone {
                    ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } }
                }
            }
            .confirmationDialog("MyWiki 전체를 삭제할까요?", isPresented: $confirmDeleteAll, titleVisibility: .visible) {
                Button("전체 삭제", role: .destructive) { store.deleteAll() }
            } message: {
                Text("항목 \(store.topics.count)개가 모두 지워지며 되돌릴 수 없습니다.")
            }
            .task(id: store.provider) {
                keyDraft = store.apiKey
                models = []
                connection = .idle
                if !store.apiKey.isEmpty { await connect() }
            }
            .sensoryFeedback(.success, trigger: connection == .ok)
        }
    }

    @ViewBuilder private var connectionRow: some View {
        switch connection {
        case .idle:
            EmptyView()
        case .checking:
            HStack { ProgressView(); Text("연결 확인 중…").foregroundStyle(.secondary) }
        case .ok:
            Label("연결됨 · 사용 가능한 모델 \(models.count)개", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 6) {
                Label("연결 실패", systemImage: "xmark.octagon.fill").foregroundStyle(.red)
                Text(message).font(.footnote).foregroundStyle(.secondary)
                Button("다시 시도") { Task { await connect() } }
            }
        }
    }

    private func saveKeyAndConnect() async {
        store.apiKey = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        keyDraft = store.apiKey
        await connect()
    }

    /// 키로 모델 목록을 불러와 연결을 확인하고, 현재 모델이 목록에 없으면 알맞은 모델로 바꾼다
    private func connect() async {
        guard !store.apiKey.isEmpty else { return }
        connection = .checking
        do {
            let list = try await store.provider.client(apiKey: store.apiKey, model: store.model).listModels()
            models = list
            if !list.contains(store.model), let best = store.provider.preferredModel(from: list) {
                store.model = best
            }
            connection = .ok
        } catch {
            models = []
            connection = .failed(error.localizedDescription)
        }
    }
}

struct ExportFile: Transferable {
    let data: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { $0.data }
            .suggestedFileName("MyWiki.json")
    }
}
