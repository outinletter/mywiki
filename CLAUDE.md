# MyWiki (지식사전)

## 개요·기술 스택
- 공유 시트로 담은 질문·답변(Google AI 개요 등)을 Gemini로 분류·병합해 개인 위키(큰분류 › 세분류 › 제목)로 쌓고, 피드백으로 다시 정리하는 앱
- iOS/iPadOS 18+, SwiftUI, Observation(`WikiStore`), Swift 5 모드 + async/await
- 저장: App Group `group.com.addvalue.mywiki` 컨테이너의 JSON(`wiki.json`, `inbox.json`). API 키는 Keychain
- AI: `LLMClient` 프로토콜 — Groq(OpenAI 호환, 기본 `openai/gpt-oss-120b`) / Gemini REST. 설정은 App Group UserDefaults
- Xcode 프로젝트는 손으로 작성한 pbxproj + 폴더 동기화 그룹(파일만 만들면 자동 포함)

## 폴더 구조
```
MyWiki/          앱: MyWikiApp, Views/
Shared/          앱+확장 공용: WikiStore(정리 로직), GeminiService, Keychain, WikiModels, SharedStore
ShareExtension/  공유 확장: ShareViewController (공유 즉시 분류 화면)
Config/          entitlements, ShareExtension-Info.plist
```

## 규칙
- 공유 확장도 공유 즉시 Gemini로 정리한다(Shared/의 WikiStore 사용). 실패분은 inbox에 남겨 앱이 재시도
- API 키 Keychain 접근 그룹 = App Group (앱·확장 공용)
- Gemini 응답에 마크다운 기호 쓰지 않게 프롬프트 유지 (Text로 그대로 표시)
- Team `A7QB8PT33N`, Bundle `com.addvalue.mywiki` / `.share`

## 명령어
- 스킴: `MyWiki` (타깃 MyWiki, MyWikiShare)
```bash
xcodebuild -project MyWiki.xcodeproj -scheme MyWiki -destination 'generic/platform=iOS Simulator' -quiet CODE_SIGNING_ALLOWED=NO build
```
- 기기 빌드: `-destination 'generic/platform=iOS' -allowProvisioningUpdates`
