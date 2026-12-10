---
title: "로컬 AI 1단계 · 연산 노드 구축"
date: 2026-11-29
projects: ["local-ai-gateway"]
step: 1
summary: "맥북과 데스크톱에 Ollama로 로컬 모델을 올리고, 미니PC에서 Tailscale로 불러 쓸 수 있게 연다. 두 장비의 실제 속도를 재서 어느 쪽을 먼저 쓸지 정한다."
tags: ["로컬 AI", "Ollama", "네트워크", "트러블슈팅"]
troubleshooting:
  - "환경변수를 넣었는데 127.0.0.1로만 열림"
  - "데스크톱 첫 요청 입력 처리가 느림"
  - "맥 LaunchAgent 등록 실패"
  - "맥 재부팅 후 다시 localhost로만 열림"
draft: false
---

## 목표

맥북과 데스크톱에 Ollama로 로컬 모델을 올리고, 미니PC에서 Tailscale로 불러 쓸 수 있게 연다. 두 장비의 실제 속도를 재서 어느 쪽을 먼저 쓸지 정할 근거를 만든다.

## A. 맥북 Ollama 설치와 측정

- `brew install --cask ollama`로 Ollama 설치, qwen3 8B·14B로 채용공고 한 건 역량 추출(JSON) 측정 (`ollama run 모델 --verbose`)

| 모델 | 조건 | 전체 시간 | 생성 속도 | 정확도 |
| --- | --- | --- | --- | --- |
| qwen3:14b | 생각 켬 | 55초 | 10.7 tok/s | 6/6 |
| qwen3:14b | 생각 끔 | 8.5초 | 10.8 tok/s | 6/6 |
| qwen3:8b | 생각 끔 | 5.3초 | 19.4 tok/s | 6/6 |

- 생각 모드를 끄면 정확도는 그대로고 시간은 1/5
- 8B도 6/6을 맞춰서 추출용은 8B로 (속도 1.8배, 메모리 절반)
- 출력 형식이 매번 다름 (코드블록으로 감싸기 등) → 서비스에 붙일 때 JSON 스키마 강제 필요
- 한계: 테스트 공고에 "필수/우대"가 그대로 적혀 있어서 쉬움 → 4단계 정답 채점으로 다시 검증

## B. 데스크톱 Ollama 설치와 측정

- `winget install Ollama.Ollama`, `nvidia-smi`로 VRAM 8GB 확인 (평소 약 2GB 사용 → 여유 약 6GB)

| qwen3:8b 생각 끔 | 전체 시간 | 생성 속도 | 입력 처리 |
| --- | --- | --- | --- |
| 첫 요청 | 7.7초 | 37.6 tok/s | 2.3 tok/s |
| 예열 후 | 2.8초 | 37.1 tok/s | 671 tok/s |

- `ollama ps`: 5.6GB, 100% GPU → VRAM 안에 다 들어감
- 집에서는 데스크톱이 맥북보다 약 2배 빠름 → 처음엔 게이트웨이 1순위를 데스크톱으로

## C. 다른 기기에서 부를 수 있게 열기

- Ollama는 기본으로 127.0.0.1에서만 받음 → `OLLAMA_HOST=0.0.0.0:11434`, `OLLAMA_KEEP_ALIVE=10m`

```powershell
[Environment]::SetEnvironmentVariable("OLLAMA_HOST","0.0.0.0:11434","User")
New-NetFirewallRule -DisplayName "Ollama (Tailscale only)" -Direction Inbound -Protocol TCP -LocalPort 11434 -RemoteAddress 100.64.0.0/10 -Action Allow
```

- 방화벽은 Tailscale 주소 대역(100.64.0.0/10)에서 오는 것만 허용. Ollama는 인증이 없어서 공유기 포트포워딩은 안 함
- 맥북은 로그인할 때 설정을 넣고 Ollama를 켜는 LaunchAgent 등록
- 확인: 게이트웨이에서 `curl http://<기기>:11434/api/tags` → 두 기기 모두 모델 목록 응답
- 꺼져 있다가 처음 부르면 모델 로딩 때문에 +16초

## 트러블슈팅

### 1. 환경변수를 넣었는데 127.0.0.1로만 열림

- 증상 : VM에서 데스크톱 `curl`이 135초 기다리다 실패
- 확인한 것 : `netstat -ano | findstr 11434` → 127.0.0.1:11434만 LISTENING. 환경변수 값은 제대로 들어가 있음
- 원인 : 환경변수를 넣기 전에 켜진 Ollama 서버가 옛 설정 그대로 돎. 앱 창을 닫는 건 서버를 끄는 게 아님
- 해결 : `Get-Process *ollama* | Stop-Process -Force` 후 다시 실행 → 0.0.0.0:11434
- 재발 방지 : 설정을 바꾼 뒤엔 `netstat`으로 열린 주소부터 확인

### 2. 데스크톱 첫 요청 입력 처리가 느림

- 증상 : 입력 121토큰 처리에 32초
- 확인한 것 : 100% GPU, VRAM 넘침 없음. 같은 프롬프트 두 번째는 671 tok/s
- 원인 : 첫 실행에서 GPU가 준비되는 시간(예열)이 섞임
- 해결 : 측정은 예열 후 값으로 기록
- 재발 방지 : 운영에서는 미리 한 번 불러 데워두는 방법 검토

### 3. 맥 LaunchAgent 등록 실패

- 증상 : 앱 종료가 `사용자가 취소함 (-128)`, 다시 등록하니 `Load failed: 5: Input/output error`
- 원인 : Ollama 앱이 종료 요청을 거절함, 이미 등록돼 있어 중복 등록 에러
- 해결 : `killall Ollama` → `launchctl unload` 후 다시 `load` → `lsof -iTCP:11434`에서 `*:11434` 확인
- 재발 방지 : 등록을 바꿀 때는 unload → load 순서

### 4. 맥 재부팅 후 다시 localhost로만 열림

- 증상 : 재부팅 후 `lsof -iTCP:11434` → `localhost:11434`
- 원인 : Ollama 앱이 로그인 항목으로 먼저 켜져서 LaunchAgent가 넣는 `OLLAMA_HOST`를 받기 전에 서버가 떠버림 (실행 순서 경쟁)
- 해결 : Ollama 앱 설정의 "Expose Ollama to the network"를 켜서 앱 설정으로 고정
- 재발 방지 : 재부팅 후 `*:11434` 확인을 점검 목록에

## 남은 작업

- [ ] 데스크톱 재부팅 후 자동 시작 확인
