---
title: "로컬 AI 3단계 · AI 게이트웨이 구축"
date: 2026-12-01
projects: ["local-ai-gateway"]
step: 3
summary: "미니PC에 LiteLLM 게이트웨이를 두고 서비스는 게이트웨이 주소 하나만 부르게 한다. 로컬 노드가 꺼지면 Claude로 자동 전환되고, 다시 켜지면 로컬로 돌아오는지 실험으로 확인하고, 헬스체크로 전환 대기를 없앤다."
tags: ["로컬 AI", "LiteLLM", "Proxmox", "가용성", "트러블슈팅"]
troubleshooting:
  - "API로 부르면 생각 모드가 안 꺼짐"
  - "No connected db. 에러"
  - "Claude로 폴백 실패 (invalid x-api-key)"
  - "장애 직후 첫 요청이 30초 걸림"
  - "Open WebUI 첫 답이 37초"
  - "아이패드에서 한글이 영어로 바뀜"
draft: false
---

## 목표

미니PC에 LiteLLM 게이트웨이를 두고, 서비스는 게이트웨이 주소 하나만 부르게 한다. 로컬 노드가 꺼지면 Claude로 자동 전환되고, 다시 켜지면 로컬로 돌아오는지 실험으로 확인한다.

## A. 미니PC 메모리 정리와 LXC 만들기

- `free -h`: 전체 15GB 중 사용 가능 2.8GB, 스왑을 이미 쓰는 중
- VM별 실제 사용량(`pvesh get /cluster/resources --type vm`)을 보고 여유가 큰 playlog를 2048 → 1536MB로 줄임 → 사용 가능 4.0GB
- LXC 108 `gateway`: Debian 12, 2코어, 1GB, 16GB, nesting(LXC 안 Docker), 부팅 시 자동 시작
  - VM보다 가벼운 LXC를 고른 이유: 호스트 커널을 같이 써서 메모리를 덜 먹음
- LXC에서 Tailscale이 돌게 `/etc/pve/lxc/108.conf`에 tun 장치 허용 → Docker, Tailscale 설치 → 데스크톱 Ollama 호출 확인

## B. LiteLLM 설치와 폴백 설정

- `/opt/litellm`에 compose로 실행 (포트 4000, `network_mode: host` → Tailscale 기기 이름을 그대로 찾음)
- 비밀값은 `.env`에만 (마스터 키, 게이트웨이 전용 Claude 키)

```yaml
model_list:
  - model_name: desktop
    litellm_params: &desktop
      model: ollama_chat/qwen3:8b
      api_base: http://desktop-haewon:11434
      timeout: 30
      think: false
  - model_name: mac                # 같은 설정, 맥북 주소
  - model_name: service
    litellm_params: *desktop
  - model_name: local-only
    litellm_params: *desktop
  - model_name: claude
    litellm_params:
      model: anthropic/claude-sonnet-5-5

router_settings:
  fallbacks: [{"service": ["mac", "claude"]}, {"local-only": ["mac"]}]
  num_retries: 0
  allowed_fails: 1
  cooldown_time: 60
```

- 서비스용 `service`: 로컬 → 로컬 → Claude
- 개인용 `local-only`: 로컬까지만. Claude로는 안 넘어감 (개인정보)
- 1번 실패한 노드는 60초 동안 건너뜀 (쿨다운)
- 테스트 스크립트 `test.sh <모델>`: 누가 답했는지(`x-litellm-model-api-base` 헤더), 걸린 시간, 응답을 한 번에 출력

## C. 자동 전환 실험

| 상황 | 답한 곳 | 시간 |
| --- | --- | --- |
| 정상 | 데스크톱 | 1.1초 |
| 데스크톱 꺼짐, 맥북 켜짐 | 맥북 (자동 전환) | 31.2초 |
| 로컬 노드 없음, 첫 요청 | Claude (자동 전환) | 31.9초 |
| 로컬 노드 없음, 바로 다음 요청 | Claude (쿨다운으로 바로) | 0.8초 |
| 데스크톱 다시 켜고 첫 요청 | 데스크톱 (자동 복귀, 모델 로딩 포함) | 16.7초 |
| 개인용, 로컬 노드 없음 | 에러 (Claude로 안 넘어감) | 30.9초 |

- 노드가 돌아오면 설정 변경 없이 다시 로컬로
- 개인용은 외부 API로 새지 않는 것 확인
- 문제: 장애 직후 첫 요청만 30초 (트러블슈팅 4번)

## D. 헬스체크와 순서·그룹 정리

- LiteLLM 헬스체크를 30초마다 돌려 꺼진 노드를 요청 전에 미리 뺌
- 결과: 맥북 Ollama가 꺼진 상태에서 요청하면 0.35초 만에 데스크톱이 답함 (헬스체크 전에는 약 30초)
- 4단계 비교 결과로 순서를 맥북(qwen3.5:9b) → 데스크톱(qwen3:8b) → Claude로 바꿈
- 그룹을 용도별로 나눔
  - `service`: 서비스용, 타임아웃 120초
  - `chat`: 사이트 챗봇용, 60초, 문맥 8192
  - `local-only`: 외부로 안 넘어감
  - `claude`: 바로 Claude

## E. Open WebUI 설치 (12/13)

- Open WebUI : 내 서버의 AI 모델과 대화하는 채팅 화면. 아이패드 브라우저에서 접속
- gateway LXC 메모리 1GB → 2GB로 늘리고 v0.14.0-slim 설치
  - Tailscale 기기에서만 접속, 회원가입은 막음
  - `local-only` 모델만 연결 → 대화가 외부 API로 안 넘어감
- 설정은 화면이 아니라 설치 스크립트(`install.sh`)에서 관리
- 아이패드에서 답변 확인. 메모리 사용 336MB

## 트러블슈팅

### 1. API로 부르면 생각 모드가 안 꺼짐

- 증상 : 응답에 `reasoning_content`가 길게 붙고 출력 토큰 483개
- 확인한 것 : 프롬프트에 `/no_think`를 넣었는데도 그대로
- 원인 : `/no_think` 글자는 대화 창에서만 먹힘. API는 옵션으로 꺼야 함
- 해결 : LiteLLM 설정에 `think: false` → 출력 45토큰
- 재발 방지 : 로컬 모델을 추가할 때는 항상 `think: false`를 같이

### 2. No connected db. 에러

- 증상 : 게이트웨이 호출에 `{"error":{"message":"No connected db."}}`
- 원인 : 마스터 키 자리에 예시 글자를 넣음. 키가 맞지 않으면 LiteLLM이 DB에 등록된 키인지 찾으려는데 DB가 없음
- 해결 : `.env`에서 키를 읽어 호출
- 재발 방지 : 키는 손으로 옮기지 않고 파일에서 읽게 함. 이 메시지가 나오면 키부터 의심

### 3. Claude로 폴백 실패 (invalid x-api-key)

- 증상 : 데스크톱을 끄면 Claude로 넘어가려다 인증 에러
- 확인한 것 : `.env` 앞부분만 잘라 보니 키 이름이 두 번 들어가 있음. 고친 뒤에도 같은 에러 → 다른 VM에서 바로 불러도 같은 에러
- 원인 : 키 이름 중복 + 가져온 키가 만료됨
- 해결 : 게이트웨이 전용 키를 새로 만들고, 게이트웨이를 거치기 전에 curl로 키부터 확인
- 재발 방지 : 키 만료일을 캘린더에 적어 두고 3일 전에 교체

### 4. 장애 직후 첫 요청이 30초 걸림

- 증상 : 데스크톱 Ollama를 끄고 부르면 다음 노드로 가기까지 약 31초
- 원인 : 꺼진 포트로 온 연결을 Windows 방화벽이 거절하지 않고 무시해서 타임아웃(30초)까지 기다림
- 고민 : 타임아웃을 줄이면 모델 로딩(16초)을 실패로 잡음
- 해결 : 헬스체크로 죽은 노드를 미리 빼둠 → 0.35초 (D)
- 재발 방지 : 노드를 추가하면 헬스체크 대상에도 넣음

### 5. Open WebUI 첫 답이 37초

- 확인한 것 : 맥북 로그에 짧은 질문인데 입력이 7,624토큰
- 원인 : Open WebUI의 내장 도구 설명이 질문마다 같이 붙음
- 해결 : 내장 도구 끔 → 36토큰, 1.6초

### 6. 아이패드에서 한글이 영어로 바뀜

- 해결 : 설정의 「다양한 텍스트 서식 사용」을 끔

## 남은 작업

- [x] Open WebUI (12.13, LXC 메모리 2GB로 늘려서 설치, E)
- [x] Claude 키 교체 (12.12)
- [ ] Claude 잔액 충전 후 실제 응답 확인 (지금은 잔액이 없어 호출 거절)
