---
title: "Frozen Stiff · 융합캡스톤디자인 게임"
summary: "팀 게임 프로젝트 Frozen Stiff에서 게임 로직 밖의 인프라를 맡았습니다. 멀티플레이 접속 솔루션 검증, 플레이 기록 수집 서버, 빌드·배포 자동화가 범위입니다."
role: "팀원 · 게임 밖 인프라"
status: "12.7 최종 발표 · 종료"
done: true
category: "서비스"
stack: ["Godot 4.6", "GodotSteam", "Steamworks", "FastAPI", "Python", "systemd", "Cloudflare Tunnel"]
period: "2026 2학기"
mapLabel: "캡스톤"
alsoOn:
  host: "homelab"
  via: "서버"
  label: "vm 106"
  off: true
  title: "플레이 기록 수집 서버"
weight: 26
diagram:
  src: "diagram-frozenstiff.webp"
  alt: "플레이 기록 수집 서버와 Steam 접속 검증"
  oneline: "플레이 기록 수집 서버를 포트 개방 없이 공개하고, 기획자가 브라우저 주소창만으로 CSV·zip·요약을 받게 만들었습니다."
brief:
  why: "게임 로직은 팀원들이 맡고, 저는 접속·기록 수집·빌드처럼 게임 밖에서 서비스를 받쳐주는 인프라를 맡았습니다."
  did:
    - "GodotSteam 설치 경로 확인 (GitHub → Codeberg 이전으로 Asset Library 연동이 끊긴 것 파악)"
    - "엔진 4.6.2에 맞는 GodotSteam 버전 선택 (하위호환 기준 g452)"
    - "Steam 테스트 앱ID 480으로 초기화·로그인·로비 생성 검증"
    - "플레이 기록 수집 서버(FastAPI): 이벤트 저장·목록·다운로드 API, 토큰 인증, run_id 경로 조작 차단"
    - "개선 1차: 브라우저 주소창만으로 CSV·전체 zip·런별 요약·쉘터 산점도 내보내기, 토큰 없으면 시작 거부, run_id 허용 문자 제한"
    - "홈랩 VM 106에 systemd로 상시 실행, Cloudflare 터널로 playlog.ihaewon.com 공개 (공유기 포트 개방 없음)"
  verified:
    - "Steam 초기화 true, 연결 성공, 공개 로비 생성 성공 출력 확인"
    - "단일 프로세스 기준 정상 동작. MultiplayerPeer는 4.6 정식 태그 전이라 조건부 지원으로 정리"
    - "Godot 4.6.2 HTTPRequest로 이벤트 10개 전송 → 저장·목록·다운로드 세 요청 모두 200, 10줄 그대로 내려받기"
    - "기획자가 준 실제 샘플 2개로 요약·CSV·산점도·zip 확인, 토큰 없이 실행하면 서버가 안 뜨고 콜론 run_id는 400"
    - "외부에서 https로 POST → 저장 확인"
steps:
  - { name: "GodotSteam 검증", status: "완료", note: "capstone-01-godotsteam" }
  - { name: "플레이 기록 수집 서버", status: "완료", note: "capstone-02-telemetry" }
  - { name: "플레이 기록 서버 개선 1차", status: "완료", note: "capstone-03-playlog-upgrade" }
  - { name: "플레이테스트 운영 지원·최종 보고 (1·2회차, 2회차 전송 831건 전부 정상 처리)", status: "완료", note: "capstone-04-playtest-report" }
  - { name: "빌드·배포 자동화", status: "이번 학기 미진행" }
next: "1·2회차 플레이테스트 동안 수집 서버를 운영했고, 12.7 최종 발표로 학기를 마쳤습니다. 빌드·배포 자동화는 Steamworks 등록이 늦어져 진행하지 못했습니다. 수집 서버(VM 106)는 기록을 팀에 넘기고 종료했습니다."
draft: false
---

## 개요

팀 3명(기획 총괄, 팀원 B, 팀원 A) 중 팀원 A로 게임 밖 인프라를 맡고 있습니다. 엔진은 Godot 4.6.2입니다. 코드는 공개하지 않고 진행 과정만 기록합니다.

<!-- 작성 틀: 선택한 이유 / 배운 점 은 직접 작성 -->
