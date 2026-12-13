---
title: "Adaptive Local AI Infrastructure · 이기종 장비 AI 게이트웨이"
summary: "집에 있는 장비 3대(맥북 M4 Pro, RTX 3050 데스크톱, 미니PC)로 AI 서비스를 운영합니다. 항상 켜진 미니PC의 게이트웨이가 켜져 있는 연산 장비로 요청을 보내고, 다 꺼져 있으면 외부 API로 넘깁니다. 새 장비는 사지 않습니다."
role: "개인 프로젝트"
status: "진행 중"
category: "인프라"
stack: ["LiteLLM", "Ollama", "MLX", "Tailscale", "Docker", "Proxmox LXC", "FastAPI", "Claude API", "Open WebUI", "Prometheus", "Grafana"]
weight: 4
mapLabel: "로컬 AI"
diagram:
  src: "diagram-localai.webp"
  alt: "로컬 AI 게이트웨이 요청 흐름"
  oneline: "맥북 → 데스크톱 → Claude 순서로 자동 전환하는 게이트웨이를 새 장비 없이 만들었고, 헬스체크로 노드가 꺼졌을 때 전환 시간을 30초에서 0.35초로 줄였습니다."
brief:
  why: "내 서비스(커리어 내비 등)에 로컬 AI를 실제로 붙여서 정확도·지연·비용을 재 보려고 시작했습니다. 개인 AI 채팅은 외부로 넘기지 않고, 서비스용은 로컬을 먼저 쓰되 외부 API로 가용성을 지키는 구조입니다."
  did:
    - "연산 노드 2대 구성: 데스크톱(RTX 3050 8GB)과 맥북(M4 Pro, 통합 메모리 24GB)에 Ollama, qwen3 모델"
    - "맥북 추론 엔진 비교(Ollama vs MLX-LM) 후 Ollama 유지. Ollama가 MLX 버전 모델(qwen3.5:9b)은 MLX 엔진으로 돌린다는 걸 확인해 맥북 모델로 선정"
    - "미니PC에 LXC 108 gateway(Debian 12, 2코어, 처음 1GB → 12.13 2GB)를 만들고 Docker로 LiteLLM 게이트웨이 구성"
    - "순서대로 시도: ① 맥북 → ② 데스크톱 → ③ Claude API로 자동 전환. 개인용(local-only) 모델은 ③ 없이 실패로 끝나게 해 외부로 안 넘어감"
    - "게이트웨이 헬스체크로 꺼진 노드를 요청 전에 미리 빼서, 노드가 꺼져 있을 때 30초 타임아웃을 기다리던 문제를 없앰"
    - "커리어 내비 실제 프롬프트와 대표 공고 8개로 Claude 결과를 기준 삼아 로컬 모델을 비교 (속도, 근거 문장 원문 일치, 필수/우대 구분)"
    - "이 사이트 오른쪽 아래 챗봇을 게이트웨이에 연결: 질문 전에 헬스체크 결과를 보고 로컬이 다 꺼져 있으면 바로 Claude로 보냄. 방문자당 하루 10개, 사이트 전체 하루 200개로 제한하고, 게이트웨이 주소와 키는 portfolio VM 중계 서버에만 둠"
    - "커리어 내비의 글자 호출(공고 역량 추출 등)을 게이트웨이로 연결 (PR #147, 12.13). 게이트웨이가 실패하면 기존 방식(Claude API)으로 한 번 더"
    - "Open WebUI로 폰·아이패드에서 쓰는 개인 AI 채팅 화면 추가 (local-only 모델만, Tailscale에서만 접속)"
    - "LiteLLM 지표를 Prometheus로 모아 Grafana에 누가 답했나·평균 응답 시간·Claude로 간 횟수·실패 패널 추가"
    - "모든 연결은 Tailscale. Ollama는 인증이 없어서 공유기 포트는 열지 않고, 데스크톱 방화벽도 Tailscale 대역만 허용"
    - "API 키는 gateway의 .env에만 보관"
  verified:
    - "로컬 모델 비교 (커리어 내비 공고 역량 추출, Claude Sonnet 5.5 기준): 맥북 qwen3.5:9b 평균 24.5초 · 원문 일치 95% · 필수/우대 일치 87%, 데스크톱 qwen3:8b 35.0초 · 100% · 76%, Claude 5.4~6.5초"
    - "자동 전환: 맥북 Ollama가 꺼진 상태에서 요청하면 0.35초 만에 데스크톱이 답함 (헬스체크 적용 전에는 약 30초 대기)"
    - "Open WebUI 첫 답 37초 → 1.6초: 질문마다 붙던 내장 도구 설명(7,624토큰 → 36토큰)을 꺼서 줄임 (12.13)"
steps:
  - { name: "연산 노드 구축 (데스크톱 재부팅 자동 시작 확인만 남음)", status: "완료", note: "localai-01-nodes" }
  - { name: "맥북 추론 엔진 선정 (Ollama 유지)", status: "완료", note: "localai-02-engine" }
  - { name: "AI 게이트웨이 구축 (LiteLLM·노드 3개·자동 전환·헬스체크·Open WebUI)", status: "완료", note: "localai-03-gateway" }
  - { name: "실서비스 적용 (모델 비교 → 사이트 챗봇 → 커리어 내비 연결 → Grafana, 커리어 내비 실제 응답 확인 남음)", status: "진행 중", note: "localai-04-service" }
next: "커리어 내비에서 처음 보는 공고로 분석해 로컬 모델이 실제로 답하는지 확인하고, 맥북을 껐을 때 지표가 데스크톱으로 세지는지 봅니다."
draft: false
---

