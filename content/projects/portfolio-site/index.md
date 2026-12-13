---
title: "ihaewon.com 포트폴리오 사이트"
summary: "Hugo로 만든 정적 사이트(ihaewon.com)를 홈랩 VM 100의 k3s에서 운영하고, push하면 GitHub Actions·Argo CD로 자동 배포합니다."
role: "개인 프로젝트"
status: "진행 중"
category: "인프라"
stack: ["Hugo", "PaperMod", "Docker", "Nginx", "k3s", "GitHub Actions", "Argo CD", "Cloudflare Tunnel"]
period: "2026.10 ~"
featured: true
weight: 3
mapLabel: "vm 100"
runsOn: "homelab"
here: true
diagram:
  src: "diagram-portfolio.webp"
  alt: "사이트 배포 흐름과 챗봇 구성"
  oneline: "Markdown 파일 하나만 추가하면 반영되는 정적 사이트를 홈랩에서 운영하고, 홈랩 AI 게이트웨이에 연결된 챗봇을 붙였습니다."
brief:
  why: "만든 것과 겪은 문제를 한곳에 쌓아두고, 그 사이트도 홈랩 서버에서 운영하려고 만들었습니다."
  did:
    - "Hugo로 사이트 구성, GitHub 저장소로 관리"
    - "VM 100에서 빌드 결과를 Nginx 컨테이너가 읽기 전용으로 서빙"
    - "프로젝트·기록을 Markdown 파일만 추가하면 목록과 지도에 반영되는 구조로 설계"
    - "Cloudflare Tunnel로 ihaewon.com에 HTTPS 공개"
    - "12.13 사이트를 k3s로 옮김: 컨테이너 2개, 새것이 준비된 뒤 옛것을 끄는 방식"
    - "main에 push하면 GitHub Actions가 이미지를 만들어 확인하고, 홈랩의 Argo CD가 가져가서 반영 (GitHub에 서버 접속 키를 두지 않음)"
steps:
  - { name: "Hugo 사이트 구성과 GitHub 업로드", status: "완료", note: "homelab-03-site-deploy" }
  - { name: "VM 100 Docker Nginx 배포", status: "완료", note: "homelab-03-site-deploy" }
  - { name: "사이트 구조·디자인 개편", status: "완료" }
  - { name: "도메인·HTTPS 외부 공개 (ihaewon.com)", status: "완료" }
  - { name: "k3s 이전", status: "완료", note: "homelab-05-k3s" }
  - { name: "push하면 자동 배포 (GitHub Actions·Argo CD)", status: "완료", note: "homelab-06-cicd" }
next: "글을 바꾸면 챗봇 자료도 자동으로 갱신되게 하고, 챗봇도 k3s로 옮길지 검토합니다."
draft: false
---

## 개요

배포 과정은 홈랩 3단계 기록과 같은 작업이라 자세한 내용은 그 기록에 있습니다.
