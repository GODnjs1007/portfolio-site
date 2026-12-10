---
title: "MiCAL 4단계 · 로그인과 관리 화면"
date: 2026-11-09
projects: ["web-project"]
step: 4
summary: "아이디·비번 회원가입과 구글·카카오 로그인을 붙이고, 회원가입 때 런어스 URL을 암호화해 받는다. 운영자가 회원·일정 현황을 보는 관리 화면도 만든다."
tags: ["인증", "보안", "Django", "트러블슈팅"]
troubleshooting:
  - "배포했는데 화면이 안 바뀜"
  - "배포 명령을 다른 서버에서 실행함"
  - "관리 화면 배포 직후 API 응답이 빈칸"
draft: false
---

## 목표

아이디·비번 회원가입과 구글·카카오 로그인을 붙이고, 회원가입 때 런어스 URL을 받을 수 있게 한다. 운영자가 회원·일정 현황을 보는 관리 화면도 만든다. 로그인 방식은 커리어 내비에서 만든 설계를 가져와 FastAPI → Django로 옮겼다.

## A. 아이디·비번 로그인과 런어스 URL 저장

- 회원가입·로그인 API와 화면을 만들고 서버에 배포 (PR #6)
- 로그인 유지를 토큰 방식에서 세션 쿠키 방식으로 바꿈
  - 토큰: 화면이 저장해 두고 요청마다 붙여 보냄. 화면 코드(JS)가 읽을 수 있어서 새어 나가기 쉬움
  - 세션 쿠키: 서버가 로그인 기록을 DB(`django_session`)에 두고 브라우저엔 무작위 번호만 줌. HttpOnly라 JS가 못 읽음
  - 구글·카카오 로그인은 브라우저가 페이지를 옮겨 다니는 방식이라 쿠키가 더 자연스러움
- 쿠키 방식이라 POST 요청에 CSRF 토큰을 같이 보냄 (쿠키 `csrftoken` 값을 헤더 `X-CSRFToken`으로)
- 가입 때 받는 것: 아이디(영어 소문자·숫자·밑줄 4~20자), 비밀번호, 런어스 캘린더 주소(선택). 이메일·이름·학번은 안 받음
- 회원 정보는 Django 기본 `User` 옆에 모델 2개를 붙임 (User 모델을 갈아끼우면 기존 마이그레이션이 꼬여서)
  - `Profile`: 표시 이름, 런어스 URL(암호문), 개인 설정값(JSON)
  - `SocialAccount`: 구글·카카오 고유 번호 ↔ User 연결
- 런어스 URL은 암호화해서 저장하고 API로 원문을 다시 내려주지 않음 (등록 여부만)
  - URL 안의 `authtoken`만 있으면 로그인 없이 그 사람 과제 일정을 읽을 수 있음
  - Fernet 키는 VM `.env`의 `LEARNUS_ENC_KEY`에만 → DB만 새어도 원문을 못 봄
- 로그인 시도 제한: IP당 1분 10회. 터널을 거쳐 서버에 보이는 IP가 전부 같아서 `CF-Connecting-IP` 헤더로 진짜 IP를 셈

| 주소 | 하는 일 |
| --- | --- |
| `GET /api/auth/me/` | 내 정보 (비로그인이면 `user: null`), 켜진 소셜 로그인 목록 |
| `POST /api/auth/signup/` | 가입 + 로그인 |
| `POST /api/auth/login/` | 로그인 |
| `POST /api/auth/logout/` | 로그아웃 |
| `PATCH /api/auth/settings/` | 표시 이름, 런어스 URL, 설정값 저장 |

- 작업 순서: 브랜치 → 맥북 로컬 테스트(임시 SQLite) → main 머지 → VM 반영. VM은 실제 서비스라 테스트용으로 브랜치를 바꾸지 않음

```bash
cd ~/campus-calendar && git switch main && git pull && docker compose up -d --build web && sleep 15 && docker compose logs --tail=20 web
```

- `.env`에 `COOKIE_SECURE=1`(https에서만 쿠키), `LEARNUS_ENC_KEY`, `PUBLIC_BASE_URL` 추가
- `LEARNUS_ENC_KEY`를 잃으면 저장된 런어스 URL을 못 풂 → 사용자가 다시 등록해야 함

## B. 구글·카카오 로그인

```txt
"구글로 시작하기"
→ /api/auth/google/start : 무작위 state를 쿠키에 저장하고 구글로 보냄
→ 구글에서 로그인·동의
→ /api/auth/google/callback?code=...&state=...
→ state가 쿠키 값과 같은지 확인 (위조 방지)
→ code로 토큰 받고 → 고유 번호·닉네임만 받음
→ 처음이면 가입, 아니면 로그인 → 세션 쿠키 → 캘린더
```

- 커리어 내비 `oauth.py`를 거의 그대로 가져오고 바깥(Django 뷰)만 바꿈
- 이메일을 안 받음 → 처리방침이 단순해짐
- 실패하면 `/login.html?login_error=cancelled|state|provider|db|rate`로 돌려보내고 안내 문구
- 처음 가입한 사람은 런어스 주소 입력 칸을 열어줌 (선택)
- 키가 설정된 제공자만 버튼이 뜸. 키는 VM `.env`에만
- 커리어 내비 키를 같이 쓰지 않음: 동의 화면에 다른 서비스 이름이 떠서 헷갈림

## C. 관리 화면

- 두 개로 나눔
  - `admin.html`: 운영자가 매일 보는 화면 (회원 숫자, 공식 일정 출처별 개수, 마지막 적재 시각, 회원 표 + 삭제)
  - `/admin/`: Django 기본 관리자. 일정 하나하나를 고치거나 지울 때
- 개인 일정 내용과 런어스 주소는 안 보여줌 (개수·연동 여부만)
- 관리자 계정과 본인은 못 지움. 지우면 프로필·소셜 연결·개인 일정·세션도 같이 지워짐
- 관리자는 VM에서 `createsuperuser`로만 만듦. 화면에서 될 방법은 없음
- Django 관리자 꾸미기: MiCAL 색·로고, 다크 모드, 모델·필드 이름 한글로 (이름표만 바뀌고 DB 구조는 그대로)
- 확인한 현황 (11/9): 공식 일정 742건, 마지막 적재 11/2 → 그 뒤로 크롤링이 안 돌았음 (5단계에서 해결)

## 트러블슈팅

### 1. 배포했는데 화면이 안 바뀜

- 증상 : 배포 후에도 캘린더 화면에 예전 `관리` 버튼이 그대로
- 확인한 것 : VM 코드도 최신, 서버가 주는 파일도 최신 (`curl http://127.0.0.1:8080/prototype-auth.js`)
- 원인 : 브라우저와 Cloudflare가 JS 파일을 복사해 들고 있음. Cloudflare Browser Cache TTL 4시간이 서버 설정을 덮어씀
- 해결 : nginx에서 HTML·JS·CSS에 `Cache-Control: no-cache` (안 바뀌었으면 304라 느려지지 않음), 이미지는 하루 캐시. Cloudflare는 한 번 Purge, Browser Cache TTL → Respect Existing Headers

```nginx
location ~* \.(html|js|css)$ {
    add_header Cache-Control "no-cache" always;
    try_files $uri =404;
}
```

- 재발 방지 : 화면 파일만 바뀌면 `git pull` → 새로고침으로 끝

### 2. 배포 명령을 다른 서버에서 실행함

- 증상 : MiCAL 배포 명령을 커리어 내비 터미널 탭에서 침 → `cd` 실패 후 다음 줄들이 다른 레포에서 실행됨
- 확인한 것 : `git reflog`로 배포 폴더 브랜치가 main으로 바뀐 것 확인. `docker compose`는 설정 파일이 없어서 아무것도 안 함 → 서비스 영향 없음
- 원인 : 명령을 줄마다 따로 줘서 앞 줄이 실패해도 다음 줄이 실행됨. 터미널 탭이 여러 개
- 해결 : 원래 브랜치로 `git switch`. 이후 배포 명령은 `&&`로 이어서 `cd`가 실패하면 거기서 멈추게
- 재발 방지 : 명령 치기 전에 프롬프트의 호스트 이름 확인. 배포 명령은 항상 `cd 폴더 && ...` 한 줄로

### 3. 관리 화면 배포 직후 API 응답이 빈칸

- 증상 : 배포 명령 끝의 `curl`이 아무것도 안 찍음 → 고장인 줄 알고 되돌림
- 원인 : 컨테이너가 켜지는 중(마이그레이션·정적 파일 복사)이라 5초 안에 응답을 못 함. 코드 문제 아니었음
- 해결 : 15초 기다리고 로그까지 같이 보는 명령으로 다시 배포 → 정상
- 재발 방지 : 백엔드 재빌드 후 확인은 `sleep 15` + `docker compose logs --tail=20 web`
