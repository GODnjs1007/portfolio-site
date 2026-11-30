---
title: "Adaptive Local AI Infrastructure · 이기종 장비 AI 게이트웨이"
summary: "집에 있는 장비 3대(맥북 M4 Pro, RTX 3050 데스크톱, 미니PC)로 AI 서비스를 운영합니다. 항상 켜진 미니PC의 게이트웨이가 켜져 있는 연산 장비로 요청을 보내고, 다 꺼져 있으면 외부 API로 넘깁니다. 새 장비는 사지 않습니다."
role: "개인 프로젝트"
status: "진행 중"
category: "인프라"
stack: ["LiteLLM", "Ollama", "Tailscale", "Docker", "Proxmox LXC", "Claude API"]
weight: 4
mapLabel: "로컬 AI"
brief:
  why: "내 서비스(커리어 내비 등)에 로컬 AI를 실제로 붙여서 정확도·지연·비용을 재 보려고 시작했습니다. 개인 AI 채팅은 외부로 넘기지 않고, 서비스용은 로컬을 먼저 쓰되 외부 API로 가용성을 지키는 구조입니다."
  did:
    - "연산 노드 2대 구성: 데스크톱(RTX 3050 8GB)과 맥북(M4 Pro, 통합 메모리 24GB)에 Ollama, qwen3 모델"
    - "맥북 추론 엔진 비교(Ollama vs MLX-LM) 후 Ollama 유지"
    - "미니PC에 LXC 108 gateway(Debian 12, 2코어, 1GB)를 만들고 Docker로 LiteLLM 게이트웨이 구성"
    - "순서대로 시도: ① 데스크톱 → ② 맥북 → ③ Claude API로 자동 전환. 개인용(local-only) 모델은 ③ 없이 실패로 끝나게 해 외부로 안 넘어감"
    - "모든 연결은 Tailscale. Ollama는 인증이 없어서 공유기 포트는 열지 않고, 데스크톱 방화벽도 Tailscale 대역만 허용"
    - "API 키는 gateway의 .env에만 보관"
steps:
  - { name: "연산 노드 구축 (데스크톱 재부팅 자동 시작 확인만 남음)", status: "완료" }
  - { name: "맥북 추론 엔진 선정 (Ollama 유지)", status: "완료" }
  - { name: "AI 게이트웨이 구축 (LiteLLM·노드 3개·자동 전환 완료)", status: "진행 중" }
  - { name: "실서비스 적용 (커리어 내비 정답 채점 → 연결 → 장애 실험 → Grafana)", status: "예정" }
next: "게이트웨이에 Open WebUI를 붙이고 첫 요청이 30초 걸리는 문제를 개선한 뒤, 커리어 내비에 연결해 장애 실험과 Grafana 측정을 진행합니다."
draft: false
---

## 개요

```plain text
 [폰·아이패드·맥: 채팅]          [커리어 내비 · hairnote]
            \                          /
   [미니PC LXC 108 gateway: LiteLLM]   ← 24시간 켜짐
            |  순서대로 시도
 ① 데스크톱 Ollama (RTX 3050) → ② 맥북 Ollama → ③ Claude API
 (개인용 모델은 ③ 없이 실패로 끝남)
```
