import SwiftUI

/// 공유 기능 대신 직접 붙여넣어 추가
struct AddView: View {
    @Environment(WikiStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var url = ""
    @State private var note = ""
    @State private var mode = Mode.question
    @State private var questions = ""

    private enum Mode { case question, paste }

    var body: some View {
        NavigationStack {
            Form {
                Picker("추가 방법", selection: $mode) {
                    Text("질문 목록").tag(Mode.question)
                    Text("붙여넣기").tag(Mode.paste)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                if mode == .question {
                    Section {
                        TextEditor(text: $questions).frame(minHeight: 180)
                            .accessibilityLabel("질문 목록")
                    } header: {
                        Text("질문 (한 줄에 하나)")
                    } footer: {
                        Text(store.isOnline ? "저장하면 바로 검색해 사전에 정리합니다."
                             : "오프라인입니다. 저장해 두면 연결될 때 검색해 정리합니다.")
                    }
                } else {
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
            }
            .navigationTitle("추가")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDismissButton()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("추가") {
                        let (m, q, t, u, n) = (mode, questions, text, url, note)
                        dismiss()
                        Task {
                            if m == .question { await store.addQuestions(q) }
                            else { await store.addManually(text: t, url: u, note: n) }
                        }
                    }
                    .disabled((mode == .question ? questions : text).trimmed.isEmpty)
                }
            }
        }
    }
}
