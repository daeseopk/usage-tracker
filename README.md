# Usage Tracker

Claude Code 사용량을 macOS 상단바에서 바로 보여 주는 메뉴바 앱입니다.

- **세션(5시간) / 주간 한도 %와 리셋 시각**: `/usage` 명령과 같은 공식 값
- **오늘 / 최근 7일 토큰과 추정 비용**: 로컬 세션 로그로 계산
- **현재 세션의 토큰 소모 속도와 모델별 사용량**

<img src="docs/menubar.png" alt="상단바 표시 (세션 %)" height="37">

상단바에는 세션 %가 표시됩니다(표시 형식은 설정에서 변경). 클릭하면 세션 게이지, 주간 한도, 오늘/7일 합계, 모델별 내역이 담긴 패널이 열립니다.

<img src="docs/panel.png" alt="사용량 패널" width="340">

## 요구 사항

- macOS 14 (Sonoma) 이상
- Xcode 16 이상 (Swift 6 툴체인)
- Claude Code에 로그인되어 있을 것 (공식 사용량 조회에 필요)

## 빌드 & 실행

```bash
# 테스트
swift test

# .app 번들 생성 (ad-hoc 서명) → build/Usage Tracker.app
./scripts/bundle.sh
open "build/Usage Tracker.app"

# 개발 중 바로 실행
swift run
```

계속 쓰려면 `build/Usage Tracker.app`을 `/Applications`로 옮기고, 패널의 **설정 → 로그인 시 자동 실행**을 켜세요. 자동 실행은 `.app` 번들로 실행했을 때만 켤 수 있습니다.

## 동작 방식

### 공식 한도 (세션 %, 주간 %, 리셋 시각)

Claude Code가 macOS Keychain에 저장한 OAuth 토큰(`Claude Code-credentials`)을 `/usr/bin/security`로 읽어서, 60초마다 `https://api.anthropic.com/api/oauth/usage`를 호출합니다. `/usage` 명령이 보여 주는 값과 같은 데이터입니다.

- 토큰은 **읽기만** 합니다. 앱이 직접 갱신(refresh)하면 Claude Code에 저장된 refresh 토큰이 바뀌어 로그아웃될 수 있기 때문입니다. 토큰이 만료되면 Claude Code를 한 번 실행하세요. Claude Code가 갱신한 토큰을 앱이 다음 주기에 다시 읽습니다.
- 토큰은 로그, 화면, 파일 어디에도 남기지 않고, 위 엔드포인트 외에는 보내지 않습니다.
- 서버가 429를 돌려주면 5분 동안 호출하지 않습니다.
- 조회에 실패하면 마지막으로 받은 값을 계속 보여 주고 경고를 함께 표시합니다. 받은 값이 아예 없으면 로컬 추정치로 대체합니다.

> ⚠️ `/api/oauth/usage`는 공개 문서가 없는 Claude Code 내부 엔드포인트입니다. 응답 형식이 바뀌면 패널에 "응답 형식이 바뀌었습니다"가 표시되고 추정치로 대체됩니다.

### 토큰 · 비용 (로컬 로그)

`~/.claude/projects/**/*.jsonl` (또는 `~/.config/claude/projects`)의 세션 로그를 읽습니다.

- 파일마다 읽은 위치(byte offset)를 기억해 **새로 추가된 줄만** 읽습니다. 최근 8일 이내에 수정된 파일만 대상입니다.
- FSEvents로 변경을 감지해 몇 초 안에 반영하고, 60초마다 한 번 더 확인합니다.
- 같은 응답이 여러 줄이나 파일에 기록될 수 있어서 `message.id + requestId`로 중복을 제거합니다.
- **비용은 Anthropic API 정가 기준 추정치**입니다. 구독 플랜은 토큰 단위로 과금되지 않으므로, 같은 사용량을 API로 썼을 때의 금액이라는 뜻입니다. 단가는 `Sources/UsageCore/Pricing.swift`에 있습니다.
  - 캐시 쓰기: 입력 단가의 1.25배(5분 TTL), 2배(1시간 TTL)
  - fast mode 요청은 해당 모델의 배수를 적용합니다.
  - 가격표에 없는 모델은 비용에서 빼고 패널에 건수를 표시합니다.

### 대체 추정치

공식 값을 가져오지 못할 때만 씁니다.

- **세션:** 첫 요청 시각을 정시로 내림한 뒤 5시간을 한 블록으로 보는 ccusage 방식의 근사치입니다. 공식 리셋 시각과 다를 수 있습니다.
- **기준(100%):** 설정의 "블록 토큰 예산"입니다. 0이면 최근 8일 중 가장 많이 쓴 블록을 100%로 봅니다.

## 설정

| 항목 | 설명 |
|---|---|
| 상단바 표시 | 세션 % + 오늘 비용 / 세션 % / 오늘 비용 / 세션 토큰 |
| 블록 토큰 예산 | 대체 추정용. 0 = 자동 |
| 주간 토큰 예산 | 대체 추정용. 0 = 끔 |
| 로그인 시 자동 실행 | `SMAppService` 사용 (.app 번들에서만) |

## 프로젝트 구조

```
Sources/
├── UsageCore/            # UI 없는 순수 로직 (단위 테스트 대상)
│   ├── LogParser.swift       # JSONL 한 줄 → UsageEntry
│   ├── LogScanner.swift      # 증분 파일 스캔 (actor)
│   ├── Pricing.swift         # 모델별 단가 · 비용 계산
│   ├── BlockCalculator.swift # 5시간 블록 근사
│   ├── UsageSnapshot.swift   # 오늘 / 7일 / 모델별 집계
│   ├── PlanUsage.swift       # 공식 사용량 응답 파싱
│   └── UsageFormat.swift     # 숫자 · 시간 포맷
└── UsageTracker/         # SwiftUI 메뉴바 앱
    ├── UsageTrackerApp.swift
    ├── Store/                # UsageStore, PlanUsageClient, FSEvents 감시, 설정
    └── UI/                   # 상단바 라벨, 패널, 설정 화면
Tests/UsageCoreTests/     # Swift Testing
scripts/bundle.sh         # release 빌드 → .app 번들 + ad-hoc 서명
Resources/Info.plist      # LSUIElement (Dock 아이콘 없음)
```

## 한계

- ad-hoc 서명이라 이 Mac에서만 실행할 수 있습니다. 다른 사람에게 배포하려면 Developer ID 서명과 공증이 필요합니다.
- 상단바 아이콘은 코드로 그린 스파크 모양입니다. Anthropic 공식 로고는 포함하지 않습니다.
- Claude Code 외의 사용량(claude.ai 채팅 등)은 공식 한도 %에는 반영되지만, 로컬 토큰/비용 집계에는 포함되지 않습니다.
