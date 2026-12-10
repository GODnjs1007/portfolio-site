---
title: "MiCAL 9단계 · 포트폴리오 체험판과 코드 정리"
date: 2026-11-30
projects: ["web-project"]
step: 9
summary: "서버·로그인 없이 누구나 모든 화면을 둘러볼 수 있는 체험판을 만들고, 제출 전에 내 담당 코드에 주석을 달고 깃·문서를 정리한다."
tags: ["nginx", "배포", "트러블슈팅"]
troubleshooting:
  - "/demo/ 주소가 404"
draft: false
---

## 목표

서버·로그인 없이 누구나 모든 화면을 둘러볼 수 있는 포트폴리오용 체험판을 만든다. 최종 제출 전에 내 담당 코드에 주석을 달고, 깃·문서를 정리하고, 제출물을 만든다.

## A. 체험판 만들기

- 주소: [calendar.ihaewon.com/demo/](https://calendar.ihaewon.com/demo/), 저장소 `demo/` (`python3 demo/build.py`로 다시 만듦)
- `frontend/`를 복사하고 `demo-api.js`가 `fetch('/api/...')`를 가로채 브라우저 안 가짜 데이터로 답함 → 화면 코드는 하나도 안 고침
- 체험 계정: 무료·3,300원·5,500원 요금제 계정 + 구글·카카오 버튼, 계정끼리 친구
- MiCA만 진짜 Gemini (`/api/demo/mica/*`): `DEMO_MICA=1`일 때만, 로그인이 없으니 IP당 1시간 15번 + 하루 전체 300번 두 가지로 제한, 허용한 주소만 CORS
- 확인: 실제 서비스와 기능 21개 비교 테스트 통과

## B. 코드 정리와 제출물

- 내 담당(backend·DB·Docker·demo) 파일 머리 주석 + 함수마다 한 줄. 크롤러·프론트는 각 담당자가
- 주석만 바꿨는지 확인: 파이썬은 바꾸기 전후 코드 구조(AST)를 비교해서 동작이 같은지 확인
- 문서: `docs/code-guide.md` 코드 안내서, README·API 표 최신화
- 깃: 머지된 브랜치 삭제, 머지 안 된 2개는 `archive/` 태그로 보관. 히스토리는 다시 쓰지 않음
- 제출용 소스는 `git archive`로 묶음 → `.git`·`.env`가 자동으로 빠짐
- 제출물: 발표자료 + 소스코드 + 실행방법 설명서 PDF
- 테스트: 백엔드 132개 (VM에서도 통과)
- 12.3 발표 후 서비스는 계속 운영, 학기 끝나고 팀과 확장하기로 함

## 트러블슈팅

### 1. /demo/ 주소가 404

- 증상 : 체험판 주소가 404
- 확인한 것 : nginx location 순서
- 원인 : `alias` + `try_files` 경로가 꼬이고, `.html|.js|.css` 정규식 location이 먼저 잡아서 엉뚱한 폴더를 봄
- 해결 : `location ^~ /demo/` + `root`. `^~`는 이 주소로 시작하면 정규식 location을 보지 않고 여기로 확정
- 재발 방지 : root는 폴더 뒤에 주소를 그대로 붙이고, alias는 주소 앞부분을 폴더로 바꿔치기. 하위 경로를 따로 서빙할 땐 `^~` + root
