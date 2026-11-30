---
title: "실시간 헬스케어 모니터링 · 부트캠프 수업"
summary: "AI부트캠프 의료버티컬AI에이전트 수업에서 만든 서비스입니다(NestJS 백엔드, React 웹, 문서·웹 검색 AI 에이전트). 수업 실습을 따라 구현한 뒤 기능을 더하고 GitHub Actions로 배포했습니다."
role: "구현 · 기능 추가 · 배포"
status: "수업 과제"
done: true
category: "서비스"
stack: ["NestJS", "TypeORM", "React", "Vite", "FastAPI", "RAG", "Docker Compose", "Nginx", "GitHub Actions"]
period: "2026.07"
weight: 28
mapLabel: "부트캠프 수업"
brief:
  why: "시뮬레이터가 보내는 실시간 건강정보(심박수·혈압·혈당 등)를 저장하고, 웹에서 모니터링하며, AI로 분석하는 서비스를 수업에서 만들었습니다."
  did:
    - "모노레포 구성: health-backend(NestJS) · health-web(React) · health-ai(FastAPI) · shared(백엔드·웹 공용 타입)"
    - "GitHub Actions 배포 3개(백엔드·웹·AI): main에 push되고 해당 폴더가 바뀔 때만 실행, SSH로 서버에 소스를 복사한 뒤 docker compose로 빌드·재시작"
    - "배포 뒤 헬스체크를 돌리고, 실패하면 컨테이너 로그를 남기고 배포를 실패로 처리"
    - "같은 서버에 여러 수강생이 배포해도 겹치지 않게 폴더 이름과 동시 실행 그룹을 포트별로 나눔. SSH 키·DB 비밀번호는 secrets, 호스트·포트는 vars"
    - "백엔드 모듈: JWT 로그인, 회원, 건강 수치, 실시간 전송(WebSocket), 시뮬레이터, 알림"
    - "AI: 문서를 넣어 두고 검색해서 답하는 RAG API"
steps:
  - { name: "수업 실습 구현 · 기능 추가 · GitHub Actions 배포", status: "완료" }
  - { name: "배포 파이프라인 복습", status: "예정" }
  - { name: "AI·백엔드 구조 복습", status: "예정" }
next: "12월에 배포 파이프라인(GitHub Actions)을 중심으로 다시 보고 설명할 수 있게 정리합니다."
draft: false
---

## 개요

AI부트캠프 의료버티컬AI에이전트 수업에서 만든 교육용 서비스입니다. 시뮬레이터가 건강 수치를 보내면 백엔드가 저장하고 웹으로 실시간 전달하며, AI 서버가 문서를 찾아 질문에 답합니다. 세 서비스는 GitHub Actions가 각각 서버에 배포합니다.

```plain text
시뮬레이터 → health-backend (NestJS) → DB
                 │  WebSocket
                 ▼
            health-web (React)          health-ai (FastAPI · RAG)

main에 push → GitHub Actions → SSH로 소스 복사 → docker compose up --build → 헬스체크
```
