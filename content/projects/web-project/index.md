---
title: "MiCAL · 학사·학과·장학금 일정 통합 캘린더"
summary: "학교·학과 학사일정, 장학금, 비교과, 공모전, 런어스 과제처럼 여러 홈페이지에 흩어진 일정을 한 캘린더로 모아 보여주는 웹 서비스입니다. 웹프로그래밍 5인 조별 과제로 백엔드·DB·서버를 맡았고, 홈랩 VM 105에서 calendar.ihaewon.com으로 공개했습니다."
role: "조원 · 백엔드·DB·서버"
status: "12.3 발표 · 운영 중 · 학기 후 확장 예정"
done: true
live:
  url: "https://calendar.ihaewon.com/demo/"
  label: "체험해 보기"
category: "서비스"
stack: ["Django 5.2", "Django REST Framework", "PostgreSQL 16", "Docker Compose", "Nginx", "Cloudflare Tunnel", "cron", "Gemini API", "자체 서버(Proxmox)"]
period: "2026 2학기"
alsoOn:
  host: "homelab"
  via: "서버"
  label: "vm 105"
  title: "MiCAL 서버"
tone: "#C49A32"
weight: 27
mapLabel: "웹프"
diagram:
  src: "diagram-mical.webp"
  alt: "MiCAL 데이터 흐름과 서버 구성"
  oneline: "흩어진 학교 일정 742건을 중복 없이 한 DB에 모으는 서버 전체를 맡았고, 백엔드 테스트 132개를 통과시킨 뒤 홈랩에서 공개 운영합니다."
brief:
  why: "학사일정, 학과 공지, 장학금, 비교과, 공모전, 런어스 과제가 서로 다른 홈페이지에 흩어져 있어서 하나씩 찾아봐야 했습니다. 이 일정들을 한 캘린더로 모아 보여주는 서비스를 웹프로그래밍 조별 과제로 만들기로 했습니다."
  did:
    - "크롤러와 DB 사이 일정 JSON 형식(docs/data-format.md)을 정함. source + external_id가 같으면 덮어쓰는(upsert) 규칙으로 여러 번 수집해도 중복이 쌓이지 않게 설계. 관리자가 고친 일정은 잠가서 다음 수집이 덮지 않게 함"
    - "홈랩에 프로젝트 전용 VM 105를 만들고 frontend(nginx)·web(Django)·db(PostgreSQL) 컨테이너로 구성, Cloudflare Tunnel로 calendar.ihaewon.com 공개 (공유기 포트 개방 없음). 비밀값은 서버 .env에만"
    - "로그인: 아이디·비밀번호(해시 저장)와 구글·카카오 OAuth, 비밀번호 찾기. 세션 쿠키 + CSRF 토큰, IP당 1분 10번 제한. 개인 일정은 조회 쿼리 단계에서 본인 것만"
    - "런어스는 아이디·비번을 받지 않고 사용자가 등록한 iCal URL을 2시간마다 받아오는 방식. URL에 인증 토큰이 들어 있어 Fernet으로 암호화해 저장하고 응답·로그에 원문을 남기지 않음"
    - "크롤러를 출처별 주기로 cron 실행. 화면의 '공지 새로고침' 버튼은 요청만 DB 대기열에 남기고 VM 작업자가 매분 가져가 실행 (웹 컨테이너에는 크롤러를 넣지 않음, 끝난 뒤 10분은 다시 안 돌림)"
    - "친구 기능: 친구 코드로 신청·수락, 공개 범위(나만·친한 친구·전체)에 따라 일정 제목 없이 바쁜 시간과 담은 공지만 공유"
    - "AI 비서 MiCA(Gemini): 말로 일정 넣기와 맞춤 공지 추천. 요금제 확인을 Gemini 호출 전에 하고 1시간 20번 제한, Gemini가 고른 공지 중 실제 후보에 있는 것만 남기고 날짜 계산은 서버 코드가 함"
    - "포트폴리오용 체험판(/demo/): 화면 파일을 복사하고 브라우저 안 가짜 API를 끼워 백엔드·로그인 없이 둘러볼 수 있게 함. MiCA만 진짜 Gemini를 쓰되 IP·하루 횟수 제한과 허용 주소만 CORS"
  verified:
    - "백엔드 테스트 132개 통과 (비밀번호 해시·약한 비번 거절, 남의 개인 일정 안 보임, 공식 일정 수정 막힘, import 중복 없음, 친구 공개 범위, MiCA 요금제·횟수 제한, 체험판 CORS 등)"
    - "크롤링 데이터 첫 적재 742건 (학사 168, 소프트웨어학부 2, 경영 6, 장학금 28, 공모전 24, 비교과 514). 재실행 시 새로 2 / 갱신 740 / 건너뜀 0으로 upsert가 설계대로 동작"
    - "리눅스 서버에서만 실패하던 학과 사이트 SSL 오류를 빠진 중간 인증서 등록으로 해결 (인증서 확인은 끄지 않음)"
    - "실제 데이터를 붙이자 주간 보기에서 같은 시간 일정 10개 이상이 찌그러지는 문제를 찾아 최대 2개 + '+N개 더'로 수정, 23:59 마감 일정이 칸 밖으로 넘치던 것도 수정"
    - "체험판 /demo/가 404 나던 것을 nginx location 우선순위(^~) 문제로 찾아 수정"
steps:
  - { name: "저장소와 서버 구축 (시안 배포까지)", status: "완료", note: "mical-01-repo-server" }
  - { name: "백엔드 배포와 데이터 적재 (DB 설계, 로그인·일정 API, 크롤링 데이터)", status: "완료", note: "mical-02-backend-data" }
  - { name: "화면과 API 연결", status: "완료", note: "mical-03-frontend-api" }
  - { name: "로그인과 관리 화면 (아이디·구글·카카오, 비밀번호 찾기)", status: "완료", note: "mical-04-login-admin" }
  - { name: "런어스 iCal 연동·크롤러 주기 실행·새로고침 버튼", status: "완료", note: "mical-05-crawl-learnus" }
  - { name: "AI 비서 MiCA (공지 추천, 말로 일정 넣기, 요금제)", status: "완료", note: "mical-06-mica" }
  - { name: "친구 기능 (공개 범위, 바쁜 시간)", status: "완료", note: "mical-07-friends" }
  - { name: "시연 점검·비밀번호 찾기·최종 배포", status: "완료", note: "mical-08-check-reset" }
  - { name: "포트폴리오 체험판, 코드 주석·문서 정리", status: "완료", note: "mical-09-demo-wrapup" }
  - { name: "2차 과제 발표 (12.3)", status: "완료" }
next: "12.3 발표로 1차를 마무리했고 서비스는 계속 운영합니다. 학기가 끝나면 팀과 기능을 넓힐 예정입니다. 부하 테스트를 하지 않은 것, 캘린더가 날짜 범위 없이 일정을 전부 받아오는 것은 확장 때 먼저 손볼 부분입니다."
draft: false
---

## 개요

여러 홈페이지에 흩어진 학교 일정을 한 캘린더로 모아 보여주는 웹 서비스 MiCAL(Merge in CAL)입니다. 1차는 기획 문서, 2차는 Frontend + Backend 구현 과제입니다. 저는 크롤링 결과를 받아 DB에 저장하고 화면에 API로 넘기는 서버 전체(DB 설계, Django API, 로그인·친구·AI 비서 API, 런어스 연동, 배포·운영)를 맡았고, 팀원들이 PM·크롤링·화면 디자인과 프론트를 맡았습니다.

<!-- 작성 틀: 선택한 이유 / 배운 점 은 직접 작성 -->
