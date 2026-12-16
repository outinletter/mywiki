# PROGRESS

> 앱 규칙 원본(평소 읽지 않음, 앱 고유 제약이 필요할 때만): `/Volumes/Data/Project/_backup/app-claude-md/MyWiki.md`

## 현재 상태
- 앱 표시 이름 MyWiki. 탭: 사전·최근·시사·검색 (설정은 ⋯/톱니), 웜 아이보리 배경
- 질문 목록 저장(＋ → 질문 목록, 홈 검색창) → 오프라인이면 대기, 연결 시 LLM이 답해 정리. 시사 탭(위키백과 피드, 3시간마다)
- 부분 선택 복사(상세), 목록 길게 눌러 복사, 고유명사 영문 병기(새 정리분부터). 컴파일만 확인, 기기 확인 필요
- 카드 안 관련 검색, AI 대화 공유 링크 읽기(Shared/ConversationPage.swift, 실제 링크 미검증), 아이콘 돋보기+북마크(docs/icon-search.swift)
- TestFlight 1.0 (3)에는 위 변경 없음. GitHub outinletter/mywiki `ios-app` (main은 별도 MkDocs 프로젝트라 건드리지 않음)

## 다음 할 일
- [ ] 기기 확인: 오프라인 질문 저장→연결 시 정리, 저장 후 홈 목록, 시사 탭, 복사, 영문 병기 (MyWiki/Views/)
- [ ] 실제 ChatGPT·Gemini 공유 링크로 읽기 확인, 저장됨 버튼·카드 검색 확인 (기기)
- [ ] ChatGPT·Claude 키로 연결·정리 확인 (기기, Shared/ClaudeService.swift·LLMClient.swift)
- [ ] App Store Connect 앱 이름을 MyWiki로 (사용자 확인 후)
- [ ] 심사 전: 연령 등급 '제한 없는 웹 접근' 답변 확인
- [ ] 아이폰에서 공유→앱 열림→정리→병합 흐름 확인 (사용자)
- [ ] Swift Testing 단위 테스트(GoogleURL, WikiStore 트리), XCUITest
- [ ] 개인정보 처리방침 페이지(Gemini로 전송되는 내용 명시)

## 주의사항 / 결정된 사항
- google.com 자동 스크래핑은 하지 않기로 함 — 공유 시트나 앱 내 브라우저에서 사용자가 담는 방식(검색 결과 화면은 선택한 글 또는 검색어만)
- 기록(entries) 본문은 개요에 흡수되면 비움(질문·출처만 유지). 위키백과 요약은 CC BY-SA 출처 표기 유지
- 공유 확장에서 앱 열기는 응답자 체인 openURL 우회(비공식) — 심사 거절 위험 있음, 실패 시 확장 안에서 처리
- TestFlight: 1.0 (3)까지 업로드됨. 다음 업로드 전 CURRENT_PROJECT_VERSION 4로. 2027-04부터 iOS 27 SDK 필수
- Gemini 검색 그라운딩은 무료 한도가 작아 앱에서는 사용 안 함
- 제공사 4종: Groq(기본)·Gemini·ChatGPT·Claude(HTTP 직접, claude-opus-5-5, effort low). 실제 키로 미검증. 처리방침에 OpenAI·Anthropic 전송 명시 필요
- 기본 제공사 Groq `openai/gpt-oss-120b`(무료 약 1,000회/일). Gemini 3.8 Flash 무료는 하루 약 20회라 부족
- 이전 Gemini 모델 설정은 standard UserDefaults에 있었음 → 새 키(model.gemini)로 이전 안 됨, 기본값 사용

- Google 앱 AI 모드 공유는 `share.google/aimode/…` 링크만 옴(본문은 JS 렌더링이라 못 읽음) → 링크를 따라가 `q=` 검색어로 Gemini가 답변 생성

- 사진 검색은 lens.google.com/v3/upload(비공식 주소)에 POST — 안 되면 여기부터 확인. 개인정보 처리방침에 "고른 사진이 Google로 전송" 명시 필요

## 최근 세션 로그
- 2026-12-17 — 아이폰 설치(제공사 추가분까지), 이후 관광 소분류=도시·홈 소분류 묶음·상태 표시줄 겹침 수정 / 재설치·기존 항목 '전체 다시 정리' 남음
- 2026-12-17 — ChatGPT·Claude 제공사 추가 / 실제 키 확인 남음
- 2026-12-17 — 카드 내 검색, 대화 공유 링크, 아이콘 변경, 저장됨 버튼, 검색어 지우기 / 기기 확인 남음
- 2026-12-17 — MyWiki 이름 변경, 오프라인 질문 대기열, 시사 탭, 홈 목록 표시 수정, 복사, 영문 병기 / 기기 확인·TestFlight 남음
- 2026-12-11 — 구글 검색 기본 AI 모드(udm=50), 입력 중 ＋ 버튼 숨김, 푸시·아이폰 설치 / 기기 확인·TestFlight 미반영
- 2026-12-11 — 배경 웜 아이보리로 변경(Shared/Theme.swift), 푸시·아이폰 설치 / TestFlight 미반영
- 2026-12-11 — 검색창 카메라 버튼 → 사진 보관함/촬영 → 구글 렌즈, 푸시·아이폰 설치 / 기기 확인·TestFlight 미반영
- 2026-12-11 — 입력 화면에 키보드 닫기 버튼, 푸시·아이폰 설치 / 화면 확인·TestFlight 미반영
- 2026-12-11 — Google 버튼을 검색창 안으로 이동, 푸시·아이폰 설치 / TestFlight 미반영
- 2026-12-11 — 지구본→글자 버튼, 브라우저 버튼 HIG 정리(닫기 X·저장 강조·주소창 대비), 푸시 / TestFlight 미반영
