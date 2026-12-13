---
title: "홈랩 6단계 · GitHub Actions·Argo CD 자동 배포"
date: 2026-12-13
projects: ["homelab"]
step: 6
summary: "글을 push하면 서버에 들어가지 않아도 사이트에 반영되게 한다."
tags: ["컨테이너", "IaC", "구축", "트러블슈팅"]
troubleshooting:
  - "이미지 올리기에서 denied"
  - "Argo CD 상태가 Unknown"
draft: false
---

## 목표

- 글을 push하면 서버에 들어가지 않아도 사이트에 반영되게 한다 (12.13)
- 전에는 VM에 접속해서 `git pull`, `hugo`를 직접 실행했음

## 전체 흐름

```txt
main에 push
  → GitHub Actions : 사이트 이미지 만들기 → 열리는지 확인 → 이미지 저장소(ghcr.io)에 올리기
  → deploy 브랜치에 새 버전 번호 기록
  → Argo CD(홈랩 k3s 안) : deploy 브랜치를 보고 k3s에 반영
```

- GitHub가 홈랩에 접속하는 게 아니라 홈랩이 GitHub를 보고 가져감 → 포트를 열거나 서버 접속 키를 GitHub에 둘 필요가 없음
- 버전은 커밋 번호로 구분. 어떤 커밋이 떠 있는지 바로 알 수 있음

## 진행 과정

### A. 이미지 만들기

- Dockerfile : Hugo로 빌드하고 결과만 nginx에 담음 (약 71MB)
- 기존 서버의 파일과 목록 비교 : 이미지에 없는 47개는 예전 빌드가 남긴 파일(옛 CSS, 지운 글의 이미지 등)

### B. GitHub Actions

- 첫 화면과 프로젝트 목록이 열려야 다음 단계로 넘어감
- 문서·모니터링 파일만 바뀌면 실행 안 함

### C. Argo CD

- v3.6.6, 메모리를 아끼려고 화면 없는 최소 버전(core) 설치
  - Argo CD : 깃에 적힌 상태와 실제 서버 상태를 비교해서 깃 쪽으로 맞춰주는 프로그램
- 전용 프로젝트(AppProject)로 이 저장소를 portfolio 네임스페이스에만 반영하도록 제한
- 설치 뒤 VM 메모리 사용 가능 약 1.0GB

### D. 실제 확인

- main에 합치자 서버 접속 없이 6분 안에 새 버전이 올라감 (빌드 약 40초 포함)
- 그동안 2초 간격으로 150번 접속, 실패 0번

## 트러블슈팅

### 1. 이미지 올리기에서 denied

- 증상 : 이미지 조각은 다 올라갔는데 마지막 등록에서 거절
- 해결 : Dockerfile에 저장소 주소 라벨(`org.opencontainers.image.source`)을 넣고 다시 실행하니 성공
- 원인 : 이미지가 저장소와 연결되지 않아서로 추정. 일시적인 오류였을 수도 있음

### 2. Argo CD 상태가 Unknown

- 증상 : 설치는 됐는데 Unknown으로 나오고 사이트가 안 바뀜
- 원인 : 최소 버전에는 화면 서버가 없어서 default 프로젝트가 자동으로 안 만들어진 것으로 추정
- 해결 : 전용 프로젝트를 직접 만들고 연결 → Synced / Healthy

## 남은 작업

- [ ] 글을 바꿔도 챗봇 자료는 자동으로 안 바뀜. VM에서 `git pull` 후 챗봇 재시작 필요
