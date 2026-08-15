# Personal Knowledge Wiki

개인 지식 관리 시스템입니다.

이 위키는 사용자의 일상적인 질문, 연구, 의사결정, 그리고 유용한 정보를 체계적으로 정리하여 연결된 지식 기반을 구축합니다.

## Features

- **구조화된 토픽**: 도메인별 분류 체계
- **질문 기록**: 날짜별 질문 아카이브
- **의사결정 기록**: 중요한 선택 사항 문서화
- **출처 관리**: 정보의 출처와 검색 일시 기록

## Quick Start

### 로컬에서 보기

```bash
pip install mkdocs-material
mkdocs serve
```

이후 `http://localhost:8000`에서 위키 확인 가능

### 빌드

```bash
mkdocs build
```

`site/` 디렉토리에 정적 사이트가 생성됩니다.

## Structure

```
PersonalWiki/
├── docs/                    # MkDocs 문서 (웹사이트용)
│   ├── index.md            # 메인 페이지
│   ├── topics/             # 주제별 지식 문서
│   ├── questions/          # 질문 기록
│   └── decisions/          # 의사결정 기록
├── mkdocs.yml              # MkDocs 설정
├── AGENTS.md               # AI 에이전트 지침
└── README.md               # 프로젝트 개요
```

## Contributing

이 위키는 AI 에이전트가 관리합니다. 새로운 질문은 언제든 환영합니다.

- 질문을 하면 관련 지식을 검색/조사하여 답변합니다.
- 장기적으로 가치 있는 정보는 위키에 기록됩니다.
- 개인 정보는 별도로 구분하여 관리합니다.

## License

개인용 프로젝트입니다.
