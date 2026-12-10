---
title: "로컬 AI 2단계 · 맥북 추론 엔진 선정"
date: 2026-11-29
projects: ["local-ai-gateway"]
step: 2
summary: "같은 모델을 Ollama와 MLX-LM으로 각각 돌려 맥북 노드에 어느 엔진을 붙일지 정한다. MLX가 더 빠르다고 미리 가정하지 않고 같은 조건으로 잰다."
tags: ["로컬 AI", "측정", "트러블슈팅"]
troubleshooting:
  - "30B 모델 실행 중 메모리 부족으로 맥 재부팅"
draft: false
---

## 목표

같은 모델(Qwen3 8B, 4비트)을 Ollama와 MLX-LM으로 각각 돌려서 맥북 노드에 어느 엔진을 붙일지 정한다. MLX가 더 빠르다고 미리 가정하지 않고 같은 조건으로 잰다.

## A. 짧은 공고로 1차 측정

- 조건: 같은 채용공고 프롬프트, 생각 모드 끔, 4비트, 예열 후 값. MLX를 잴 때는 Ollama 모델을 메모리에서 내림

```bash
python3 -m venv ~/mlx && source ~/mlx/bin/activate && pip install -q mlx-lm
mlx_lm.generate --model mlx-community/Qwen3-8B-4bit --max-tokens 300 --prompt '... /no_think'
```

| 항목 | Ollama (llamacpp) | MLX-LM |
| --- | --- | --- |
| 생성 속도 | 18.7~19.4 tok/s | 21.3 tok/s |
| 입력 처리 | 200~215 tok/s | 98 tok/s |
| 메모리 | 5.6GB | 4.9GB |
| JSON 정확도 | 6/6 | 6/6 |

- 짧은 공고는 입력이 120토큰뿐이라 입력 처리 차이가 안 드러남. MLX는 명령마다 모델을 새로 올려서 입력 처리 값이 덜 정확할 수 있음

## B. 긴 공고로 다시 측정

| 긴 공고(약 650토큰), 예열 후 | Ollama 8B | MLX 8B | Ollama 14B | MLX 14B |
| --- | --- | --- | --- | --- |
| 입력 처리 | 208 tok/s | 225 tok/s | 115 tok/s | 118 tok/s |
| 생성 속도 | 18.0~18.5 | 21.3~21.8 | 10.4~10.7 | 12.3 |
| 전체 시간 | 약 17초 | 약 14초 | 약 29초 | 약 27초 |
| 메모리 | 5.6GB | 5.1GB | 약 9.7GB | 9.0GB |

- 긴 입력에서는 MLX가 생성 15~18%, 메모리 약 10% 앞섬. 짧은 공고에서 MLX 입력 처리가 느렸던 건 예열 전 값이었음
- 8B는 공고 문장을 그대로 옮겼고 14B는 "~해 보신 분"을 "~한 경험"처럼 고쳐 씀 → 근거 문장을 원문 그대로 요구하는 서비스엔 14B가 오히려 불리할 수 있음
- 30B-A3B는 메모리 부족으로 실패 → 24GB 맥북의 현실적 상한은 14B
- 1차 결론: 엔진은 Ollama 유지. MLX 이득은 확인했지만 게이트웨이에 필요한 JSON 형식 강제와 안 쓸 때 메모리 반납을 Ollama가 지원

## C. Ollama의 MLX 엔진 (qwen3.5:9b)

- Ollama는 모델 파일 형식으로 엔진을 고름 (GGUF → llamacpp, MLX 버전이 있는 모델 → mlx). `qwen3:8b`는 GGUF라 llamacpp였음
- `qwen3.5:9b`를 받으니 `ollama ps` RUNNER가 `mlx` → Ollama 기능은 그대로 두고 엔진만 MLX

| 긴 공고, 맥북 | qwen3:8b (llamacpp) | qwen3.5:9b (mlx) |
| --- | --- | --- |
| 입력 토큰 수 | 648 | 492 |
| 생성 속도 | 18 tok/s | 31.3 tok/s |
| 전체 시간 (로딩 제외) | 약 17초 | 약 8초 |
| 메모리 | 5.6GB | 7.8GB |

- 한국어를 더 적은 토큰으로 처리해서 입력도 빠름
- 품질 걱정: 원문을 줄여 쓰거나 숫자 띄어쓰기 오류 → 4단계 실제 프롬프트 채점에서 비교
- 결론: 맥북 후보는 qwen3.5:9b (Ollama MLX 엔진). 데스크톱(37 tok/s)에 거의 붙는 속도

## 트러블슈팅

### 1. 30B 모델 실행 중 메모리 부족으로 맥 재부팅

- 증상 : `Qwen3-30B-A3B-4bit` 실행 시 `Insufficient Memory`. GPU 한도를 올리고 다시 돌리자 맥이 멈추고 스스로 재부팅
- 확인한 것 : 모델은 16.4GB가 필요한데 macOS가 GPU에 허락한 메모리는 약 10.9GB
- 원인 : 통합 메모리 24GB여도 macOS가 시스템 몫을 남기려고 GPU 사용량을 제한함. `sysctl iogpu.wired_limit_mb`로 한도를 올리자 macOS 몫이 모자라 시스템이 멈춤
- 해결 : 재부팅으로 한도가 기본값으로 돌아옴. 30B는 포기하고 14B를 맥북 상한으로
- 재발 방지 : 모델 크기가 GPU 권장 한도를 넘으면 맥북에서 안 돌림. 한도 변경은 작업 저장 후에만
