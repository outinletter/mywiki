import SwiftUI

/// 공유 기능 대신 직접 붙여넣어 추가
struct AddView: View {
    @Environment(WikiStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var url = ""
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $text).frame(minHeight: 180)
                    Button {
                        text = UIPasteboard.general.string ?? text
                    } label: { Label("클립보드에서 붙여넣기", systemImage: "doc.on.clipboard") }
                } header: {
                    Text("내용")
                } footer: {
                    Text("Google AI 개요나 챗봇 답변을 복사해 넣으세요. 화면 잔여 문구는 자동으로 정리됩니다.")
                }
                Section("선택 사항") {
                    TextField("출처 주소 (예: Google 검색 주소)", text: $url)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("메모 (예: 궁금했던 점)", text: $note)
                }
            }
            .navigationTitle("붙여넣어 추가")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDismissButton()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("추가") {
                        let (t, u, n) = (text, url, note)
                        dismiss()
                        Task { await store.addManually(text: t, url: u, note: n) }
                    }
                    .disabled(text.trimmed.isEmpty)
                }
            }
        }
    }
}
