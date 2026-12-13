---
title: "Proxmox 홈랩"
summary: "미니PC 한 대에 Proxmox를 설치해 용도별 VM으로 나누고, 포트를 열지 않고 Tailscale과 SSH 키로만 접속하는 서버 환경을 만들었습니다."
role: "개인 프로젝트, 설계부터 운영까지"
status: "진행 중"
category: "인프라"
stack: ["Proxmox VE", "Ubuntu Server", "Tailscale", "SSH", "Docker", "Nginx", "Cloudflare Tunnel", "k3s", "GitHub Actions", "Argo CD", "Prometheus", "Grafana", "Alertmanager"]
period: "2026.09 ~"
featured: true
weight: 2
mapLabel: "homelab"
isHost: true
aliases: ["/posts/proxmox-homelab/"]
diagram:
  src: "diagram-homelab.webp"
  alt: "홈랩 구성도"
  oneline: "미니PC 한 대에 VM 8대(3대 중지)와 LXC 1대를 올려, 공유기 포트를 하나도 열지 않고 서비스 5개를 공개하고 관리는 Tailscale로만 접속합니다."
brief:
  why: "AWS에서 매니지드 서비스가 대신 해주던 서버, 네트워크, 접속 관리, 배포를 직접 구성해보면서 그 서비스들이 무엇을 대신하는지 확인하려고 시작했습니다."
  did:
    - "Proxmox VE 설치, 개인 사이트·산학 서버·논문 실측·팀 프로젝트마다 VM을 따로 분리"
    - "공유기 포트를 열지 않고 Tailscale 내부망으로만 접속"
    - "SSH 키 인증으로 바꾸고 비밀번호 로그인 차단"
    - "VM마다 Docker 설치, 디스크(LVM) 확장, 기본 세팅 후 스냅샷 저장"
    - "도메인 구매 후 Cloudflare Tunnel로 HTTPS 외부 공개"
    - "Prometheus·Grafana로 서버 통합 모니터링(처음 4대 기준), 서버다운·디스크·메모리·CPU 알림 규칙"
    - "포트폴리오 사이트를 k3s로 옮기고(컨테이너 2개), GitHub Actions·Argo CD로 push하면 서버 접속 없이 배포"
    - "감시 대상을 7대로 정리하고 blackbox_exporter로 사이트 5개를 밖에서 1분마다 접속 확인, Alertmanager로 장애·복구 알림을 디스코드로 보냄"
  verified:
    - "집 밖 맥북에서 Tailscale 주소로 각 VM에 SSH 접속"
    - "ihaewon.com이 VM 100의 Docker Nginx 컨테이너에서 서빙됨"
    - "공유기 포트를 열지 않고 Cloudflare Tunnel로 ihaewon.com 외부 공개, 외부 네트워크에서 접속 확인"
    - "Prometheus targets 화면에서 서버 4대 전부 UP, 울리는 알림 0 확인 (10.13)"
    - "k3s 컨테이너 하나를 지우는 동안 0.2초마다 접속 100번 모두 200 (12.13)"
    - "main에 push하고 6분 안에 새 버전 반영, 그동안 2초 간격 접속 150번 실패 0 (12.13)"
    - "hairnote VM을 일부러 끄고 약 2분 뒤 디스코드에 서버다운·사이트다운 알림, 켜면 복구 알림 (12.12, 2회)"
servers:
  host:
    name: "pve"
    kind: "Proxmox 호스트"
    spec: "i5-14450HX / RAM 16GB / NVMe 512GB"
    state: "가동 중"
  access: "Tailscale 내부망 · 공유기 포트 개방 없음"
  vms:
    - { id: "VM 100", name: "portfolio", spec: "4코어 / RAM 3GB / 디스크 38GB", role: "ihaewon.com을 서빙하고 홈랩 통합 모니터링을 맡음. 12.13부터 사이트는 k3s(컨테이너 2개), 배포는 GitHub Actions·Argo CD. 처음 만든 VM. 처음엔 4GB였다가 11.17 실제 사용량에 맞춰 2GB로 줄이고, 12.13 k3s를 올리며 3GB로 늘림. 설치 기본값(LVM)이 루트를 18.5GB만 잡아서 lvextend로 38GB까지 늘림. Tailscale·SSH 키 로그인·Docker를 세팅하고 스냅샷을 남긴 뒤 이후 VM도 같은 순서로 만듦.", here: true }
    - { id: "VM 101", name: "산학 서버", spec: "4코어 / RAM 6GB / 디스크 39GB", role: "산학 프로젝트 팀 테스트 서버. 팀원은 이 VM에만 접속. 10.28 팀 서버 이전 후 중지. 부하테스트를 해야 해서 portfolio보다 메모리를 6GB로 더 줌. portfolio에서 겪은 걸 반영해 설치 때 LVM을 끄고 처음부터 39GB 전부 사용. 공개 데이터만 두고, 환자 6~100명 부하테스트와 Prometheus·Grafana 모니터링을 이 VM에서 진행.", off: true }
    - { id: "VM 102", name: "paper", spec: "2코어 / RAM 1GB / 디스크 20GB", role: "논문 실측 데이터 수집 (cron). 10.26 수집 종료 후 중지. cron으로 10분마다 API를 부르는 일 하나만 해서 자원을 최소로 배정. 실측 기록이 다른 작업에 섞이지 않게 VM을 따로 둠. 수집을 끝낸 뒤 데이터를 백업하고 중지, 학술대회 발표 후 삭제 예정.", off: true }
    - { id: "VM 103", name: "careernavi", spec: "2코어 / RAM 2.5GB / 디스크 28GB", role: "커리어 내비 팀 개발 서버. 팀원 계정과 Tailscale 공유는 이 VM 하나만. RAM 4GB는 FastAPI·Nginx·PostgreSQL에 한국어 임베딩 모델(약 2GB)과 여유분을 더해 잡음. 루트가 13.67GB만 잡혀 있어 lvextend로 28GB까지 늘림. docker 그룹이 사실상 관리자 권한이라 이 VM에는 이 프로젝트만 둠.", }
    - { id: "VM 104", name: "yeoulmok", spec: "2코어 / RAM 2GB / 디스크 28GB", role: "여울목 서버(관측 데이터 수집·경보 판정 API). 디스크를 늘린 뒤 리눅스 파티션도 같이 늘려(LVM 확장) 28GB 사용. Tailscale 기기 이름으로 접속하고, 저장소 하나에만 쓰는 배포 키로 GitHub와 연결. API 키는 VM 안 별도 파일(권한 600)에만 두고 저장소엔 키 이름만 올림." }
    - { id: "VM 105", name: "calendar", spec: "2코어 / RAM 2GB / 디스크 28GB", role: "웹프로젝트 MiCAL 서버. calendar.ihaewon.com으로 외부 공개. Qemu Agent와 Discard는 켜고, 우분투에 필요 없는 TPM은 끔. 루트가 14GB만 잡혀 있어 28GB까지 늘리고, 기초 세팅이 끝난 상태를 스냅샷 base-setup으로 저장. 저장소 전용 배포 키를 SSH Host 별칭으로 구분해 한 VM에 여러 저장소 키를 둘 수 있게 함." }
    - { id: "VM 106", name: "playlog", spec: "1코어 / RAM 2GB / 디스크 20GB", role: "캡스톤 게임 Frozen Stiff의 플레이 기록 수집 서버. playlog.ihaewon.com으로 외부 공개. 기록 파일만 쌓는 가벼운 서버라 지금까지 VM 중 자원을 가장 적게 줌. 설치 화면에서 루트가 10GB만 잡혀 있어 그 자리에서 18.2GB로 늘림. Docker 없이 systemd로 상시 실행하고, 토큰은 VM 안 별도 파일(권한 600)에만 둠. 서버는 127.0.0.1에만 열고 Cloudflare 터널로만 들어오게 함. 12월 학기 종료 후 기록을 팀에 넘기고 중지.", off: true }
    - { id: "VM 107", name: "hairnote", spec: "2코어 / RAM 2GB / 디스크 28GB", role: "「모두의 창업」 미용실 사전상담 MVP 서버. hairnote.ihaewon.com으로 외부 공개. 매장별 데이터를 나누는 DB·API 서버를 이 VM에 둠." }
    - { id: "LXC 108", name: "gateway", spec: "Debian 12 / 2코어 / RAM 2GB", role: "로컬 AI 게이트웨이(LiteLLM)와 개인 AI 채팅 화면(Open WebUI, 12.13 추가하며 RAM 1→2GB). 이 사이트 챗봇 질문이 여기를 거쳐 맥북·데스크톱 모델로, 둘 다 꺼져 있으면 Claude API로 간다. 가벼운 일이라 VM 대신 LXC로 만들고, API 키는 이 컨테이너의 .env에만 보관." }
steps:
  - { name: "Proxmox 설치와 원격 접속", status: "완료", note: "homelab-01-proxmox" }
  - { name: "VM 원격 접속과 Docker", status: "완료", note: "homelab-02-vm-docker" }
  - { name: "포트폴리오 사이트 배포", status: "완료", note: "homelab-03-site-deploy" }
  - { name: "도메인·HTTPS 외부 공개", status: "완료", note: "homelab-04-domain-https" }
  - { name: "k3s 구축과 서비스 이전", status: "완료", note: "homelab-05-k3s" }
  - { name: "GitHub Actions·Argo CD 자동 배포", status: "완료", note: "homelab-06-cicd" }
  - { name: "통합 모니터링 (먼저 진행)", status: "완료", note: "homelab-07-monitoring" }
  - { name: "홈랩 운영 점검", status: "완료", note: "homelab-08-ops-check" }
  - { name: "장애 대응과 알림", status: "진행 중", note: "homelab-09-alerting" }
next: "며칠 지켜본 뒤 예전 docker 사이트와 k3s 이전 전 스냅샷을 정리하고, 폰 알림이 울리지 않는 문제를 해결한 뒤 정전 후 자동 부팅을 BIOS에서 켤 계획입니다."
case:
  n: "01"
  live: true
  problem: "팀 프로젝트 서버 여러 개를 집에서 공개해야 하는데, 공유기 포트를 열면 외부에 그대로 노출됨"
  judge: "공개는 Cloudflare Tunnel, 관리는 Tailscale로만. SSH는 키 인증, 비밀번호 로그인 차단"
  result: "포트 0개 개방으로 서비스 공개 · 서버 7대·사이트 5개 감시, 장애 약 2분 뒤 디스코드 알림 · push하면 무중단 자동 배포"
draft: false
---

<!-- 작성 틀: 선택한 이유 / 배운 점(호스트·VM별) 은 직접 작성. 서버별 배운 점은 front matter servers.*.learn 에 넣으면 펼치기 칸에 표시됨 -->
