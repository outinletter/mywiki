# PROGRESS

> 앱 규칙 원본(평소 읽지 않음, 앱 고유 제약이 필요할 때만): `/Volumes/Data/Project/_backup/app-claude-md/MyWiki.md`
> 원본 전체 이력: `/Volumes/Data/Project/_backup/progress_20261217/MyWiki_PROGRESS.md`

## 현재 상태 (2026-12-17 기준)
- 앱 표시 이름 MyWiki(ASC 이름 변경은 사용자 확인 후). 탭: 사전·최근·시사·검색(설정은 ⋯/톱니), 웜 아이보리 배경. GitHub outinletter/mywiki `ios-app`(main은 별도 MkDocs 프로젝트라 건드리지 않음).
- 질문 목록 저장(＋ → 질문 목록, 홈 검색창) → 오프라인이면 대기, 연결 시 LLM이 정리. 시사 탭(위키백과 피드, 3시간마다). 카드 안 관련 검색, AI 대화 공유 링크 읽기(`Shared/ConversationPage.swift`, 실제 링크 미검증), 부분 선택 복사·목록 길게 눌러 복사, 고유명사 영문 병기(새 정리분부터), 아이콘 돋보기+북마크.
- YouTube 링크 → 자막으로 정리(`Shared/YouTubeTranscript.swift`, 비공식 Android InnerTube — 주소가 바뀌면 깨질 수 있음, 자막 없는 영상은 대기열에 남김), 질문 기록은 접이식. 설치함, 영상 공유 흐름은 기기 확인 전.
- 긴 공유(대화·영상·글)는 토막(Groq 4,500자/그 외 12,000자, 최대 10)으로 나눠 주제별 여러 항목(대›중›소=category›subcategory›title)으로 정리, Groq 429는 retry-after만큼 기다려 재시도. 기기 확인 전.
- 새 항목이 5개 쌓이면(`newSinceTidy`, `tidyThreshold`) 자동으로 '전체 다시 정리' 실행(합침은 세지 않음, 정리하면 0으로). 비용 절감: Claude 기본 모델 Haiku 5.5, 항목 목록을 앞부분(cachedPrefix)에 두고 Claude 프롬프트 캐시 사용, 목록 id는 앞 8자만 전송(토큰 절약). 규칙 변경 버전(tidyRulesV2) 첫 실행 때 기존 항목도 1회 자동 정리.
- 제공사 4종(Groq 기본·Gemini·ChatGPT·Claude) 추가·아이폰 설치. 최근 수정: 관광 소분류=도시, 홈 소분류 묶음, 상태 표시줄 겹침. **TestFlight는 1.0(3)까지(위 변경 미포함), 대부분 기기 확인 전.**

## 다음 할 일
- [ ] 기기 확인: 오프라인 질문 저장→연결 정리, 홈 목록, 시사 탭, 복사, 영문 병기(`MyWiki/Views/`), 재설치 후 기존 항목 '전체 다시 정리'
- [ ] 실제 ChatGPT·Gemini 공유 링크 읽기, 저장됨 버튼·카드 검색, ChatGPT·Claude 키 연결·정리 확인(`Shared/ClaudeService.swift`, `LLMClient.swift`), 공유→앱 열림→병합 흐름
- [ ] ASC 앱 이름을 MyWiki로, 심사 전 연령 등급 '제한 없는 웹 접근' 답변 확인
- [ ] 개인정보 처리방침 페이지(Gemini·OpenAI·Anthropic로 전송되는 내용, 고른 사진이 Google로 전송됨 명시)
- [ ] Swift Testing 단위 테스트(GoogleURL, WikiStore 트리), XCUITest

## 주의사항 / 결정된 사항
- google.com 자동 스크래핑 금지 — 공유 시트·앱 내 브라우저에서 사용자가 담는 방식. Google 앱 AI 모드 공유(`share.google/aimode/…`)는 본문을 못 읽어 링크의 `q=` 검색어로 Gemini가 답변 생성. 사진 검색은 비공식 `lens.google.com/v3/upload` POST(안 되면 여기부터 확인).
- 기록(entries) 본문은 개요에 흡수되면 비움(질문·출처만 유지). 위키백과 요약은 CC BY-SA 출처 표기 유지.
- 공유 확장에서 앱 열기는 응답자 체인 openURL 우회(비공식) — 심사 거절 위험, 실패 시 확장 안에서 처리.
- 기본 제공사 Groq `openai/gpt-oss-120b`(무료 약 1,000회/일). Gemini 3.8 Flash 무료는 하루 약 20회라 부족, Gemini 검색 그라운딩은 사용 안 함. Claude는 HTTP 직접(기본 `claude-haiku-5-5`, effort low). 실제 키로 미검증. 이전 Gemini 모델 설정(standard UserDefaults)은 새 키(`model.gemini`)로 이전 안 됨.
- TestFlight 다음 업로드 전 CURRENT_PROJECT_VERSION 4로. 2027-04부터 iOS 27 SDK 필수.

## 최근 변경
- 2026-12-17 — 이름 MyWiki 변경, 오프라인 질문 대기열, 시사 탭, 복사·영문 병기, 카드 내 검색, 대화 공유 링크, 아이콘 변경, ChatGPT·Claude 제공사 추가, 관광·홈 소분류·상태 표시줄 수정(설치)

## 이전 이력 요약
- 12-11: 구글 검색 기본 AI 모드, 사진 검색(렌즈), 웜 아이보리 배경, 키보드 닫기 버튼, Google 버튼 검색창 안으로 이동, 브라우저 버튼 HIG 정리
