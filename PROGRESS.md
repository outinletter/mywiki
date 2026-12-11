# PROGRESS

> 앱 규칙 원본(평소 읽지 않음, 앱 고유 제약이 필요할 때만): `/Volumes/Data/Project/_backup/app-claude-md/MyWiki.md`

## 현재 상태
- 하단 탭(사전·최근·설정·검색), 공유 → 앱 바로 열림 → 자동 분류·병합·위키백과 요약, 밝은/어두운 파스텔 테마, 오프라인(대기열·썸네일 저장)
- 홈 검색창 안 오른쪽 "Google" 버튼(⋯ 메뉴 "웹 검색") → 앱 내 구글 검색 + "위키에 저장"(BrowserView), TestFlight 1.0 (3)에는 버튼 변경 전 화면, 실제 동작은 기기 확인 필요
- GitHub outinletter/mywiki `ios-app` 브랜치 (main은 별도 MkDocs 위키 프로젝트라 건드리지 않음)

## 다음 할 일
- [ ] TestFlight 1.0 (3)에서 앱 내 검색→저장 확인 (사용자, MyWiki/Views/BrowserView.swift)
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
- 기본 제공사 Groq `openai/gpt-oss-120b`(무료 약 1,000회/일). Gemini 3.8 Flash 무료는 하루 약 20회라 부족
- 이전 Gemini 모델 설정은 standard UserDefaults에 있었음 → 새 키(model.gemini)로 이전 안 됨, 기본값 사용

- Google 앱 AI 모드 공유는 `share.google/aimode/…` 링크만 옴(본문은 JS 렌더링이라 못 읽음) → 링크를 따라가 `q=` 검색어로 Gemini가 답변 생성

- 사진 검색은 lens.google.com/v3/upload(비공식 주소)에 POST — 안 되면 여기부터 확인. 개인정보 처리방침에 "고른 사진이 Google로 전송" 명시 필요

## 최근 세션 로그
- 2026-12-11 — 검색창 카메라 버튼 → 사진 보관함/촬영 → 구글 렌즈, 푸시·아이폰 설치 / 기기 확인·TestFlight 미반영
- 2026-12-11 — 입력 화면에 키보드 닫기 버튼, 푸시·아이폰 설치 / 화면 확인·TestFlight 미반영
- 2026-12-11 — Google 버튼을 검색창 안으로 이동, 푸시·아이폰 설치 / TestFlight 미반영
- 2026-12-11 — 지구본→글자 버튼, 브라우저 버튼 HIG 정리(닫기 X·저장 강조·주소창 대비), 푸시 / TestFlight 미반영
- 2026-12-11 — 앱 내 구글 검색 + 위키에 저장 추가, TestFlight 1.0 (3) 업로드·푸시 / 기기 확인 남음
- 2026-12-04 — 아이콘 카드 경계 강조 시안 A~E(docs/icon-edges.png, 생성 코드 icon-edges.py) / D안(진한 색+그림자) 아이콘·헤더 로고에 적용·설치, TestFlight 미반영·미커밋
- 2026-11-30 — 아이콘 배경 네이비 그라데이션(#2d3a6e→#121733), 설치 / TestFlight 미반영(빌드 2는 단색 네이비)·커밋 남음
- 2026-11-30 — 아이콘 딥 네이비·로고 105%, 개요 글머리표 내어쓰기, 위키백과 이미지 글 감싸기, 설치·TestFlight 1.0 (2) 업로드 / 커밋 남음
- 2026-11-30 — 분류 칩 이름·개수 한 줄, 아이콘 로고 100%, 목록 카드 2행(제목·날짜/설명), 설치 / TestFlight 2·커밋 남음
- 2026-11-30 — 투명 헤더 로고, 샘플 테크 지식 11개(최초 1회, Shared/SampleData.swift), 앱 아이콘 파스텔 B 1.0배(docs/icon-sizes.html 비교), 헤더 로고는 같은 그림을 배경 없는 벡터(LogoMark)로, 분류·목록 아이콘은 배경 없는 윤곽선만, 설치 / TestFlight 2·커밋 남음
