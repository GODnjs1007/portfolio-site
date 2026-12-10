---
title: "커리어 내비 4단계 · 데이터 연동"
date: 2026-11-08
projects: ["career-navi"]
step: 4
summary: "로그인(아이디·구글·카카오)을 붙여 진단 결과를 DB에 저장하고, 교내 자원 197개를 pgvector에 넣었다. 학과를 23개로 늘리려고 대학요람·강의계획서를 수집·요약했고, 팀원이 내 폴더 권한 없이도 배포할 수 있게 배포 스크립트 하나만 sudoers로 열었다."
tags: ["PostgreSQL", "pgvector", "OAuth", "Linux", "트러블슈팅"]
troubleshooting:
  - "DB 연결 실패 (.env 값 실수)"
  - "팀원 계정이 배포를 못 함"
  - "구글 콘솔 설정"
draft: false
---

## 목표

진단 결과를 저장하고 교내 자원을 DB에서 찾게 한다. 저장의 전제인 로그인을 붙이고, 추천에 쓸 학과 데이터를 늘린다. (11/8 ~ 11/14)

- 흐름 : A 로그인과 진단 저장·pgvector → B 학과 확장과 강의계획서 수집 → C 팀원 배포 권한

## A. 로그인과 진단 저장·pgvector (11/8~9, PR #38)

- 팀원이 만든 PR #37(아이디 로그인 + 진단 저장 + 로드맵 체크 + pgvector)을 이어받아 구글·카카오 로그인을 더해 PR #38로 머지
  - 테스트 20개까지 통과한 PR이라 처음부터 다시 짜지 않음

### 사용자 테이블

```sql
CREATE TABLE IF NOT EXISTS users (
    id            BIGSERIAL PRIMARY KEY,
    username      TEXT UNIQUE,                    -- 소셜 가입자는 NULL
    password_hash TEXT,                           -- 소셜 가입자는 NULL
    provider      TEXT NOT NULL DEFAULT 'local',  -- local / google / kakao
    provider_id   TEXT,                           -- 구글 sub, 카카오 회원번호
    display_name  TEXT,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (provider, provider_id)                -- 같은 구글 계정 = 같은 회원
);
```

- 비밀번호는 scrypt 해시로만, 세션은 무작위 토큰을 HttpOnly 쿠키로 주고 DB에는 토큰 해시만 (14일)
- 개인정보 최소화 : 이메일·학번은 안 받음. 구글·카카오는 고유 ID와 닉네임만
  - scrypt : 일부러 느리게 만든 비밀번호 해시 함수. 무차별 대입을 어렵게 함
  - HttpOnly 쿠키 : 자바스크립트로 읽을 수 없는 쿠키

### 구글·카카오 로그인 (OAuth)

| 순서 | 라우트 | 하는 일 |
| --- | --- | --- |
| 1 | `GET /api/auth/{google\|kakao}/start` | state를 쿠키에 넣고 로그인 페이지로 보냄 |
| 2 | (구글·카카오) | 사용자가 로그인·동의 |
| 3 | `GET /api/auth/{google\|kakao}/callback` | state 비교 → code로 토큰 → 고유 ID·닉네임 → 세션 쿠키 → 홈 |

```py
@app.get("/api/auth/{provider}/callback")
def oauth_callback(provider, request, code="", state="", error=""):
    if error:
        return fail("cancelled")
    saved = request.cookies.get(oauth.STATE_COOKIE)
    if not saved or not secrets.compare_digest(saved, state):
        return fail("state")                     # 우리가 보낸 요청이 아님
    provider_id, name = oauth.fetch_user(provider, code)
    _, token = accounts.social_login(provider, provider_id, name)  # 없으면 가입
    response = RedirectResponse("/")
    _set_session(response, request, token)
    return response
```

- 실패해도 홈으로 돌려보내고 `?login_error=...`로 이유를 알림
  - state : 로그인 시작 때 만든 무작위 값. 돌아올 때 같은지 비교해 남이 꾸민 요청(CSRF)을 막음
  - Redirect URI : 로그인 끝나고 돌아올 주소. 콘솔에 등록한 것과 한 글자라도 다르면 거부됨

### 콘솔 설정

- 구글 : 프로젝트를 새로 만들어 분리, 승인된 리디렉션 URI만 등록, 기본 권한(openid·profile)만 써서 앱 검증 없이 게시. 게시에 필요한 개인정보처리방침 페이지(`privacy.html`) 추가
- 카카오 : 카카오 로그인 사용 설정, 동의항목 닉네임 필수. 회원번호·닉네임만 받으면 검수 불필요

### 서버 반영

```bash
docker network create careernavi          # api가 db를 이름으로 찾게
docker network connect careernavi db
docker network connect careernavi api
docker restart api
docker logs --since 2m api 2>&1 | grep -E "pgvector|DB 연결|warmup"
```

- 머지 전에 PR 브랜치로 VM을 바꿔 실제 도메인에서 먼저 테스트 → 확인 후 머지, main으로 복귀
  - docker network : 같은 네트워크의 컨테이너끼리 이름(`db`)으로 찾을 수 있음. 기본 bridge에서는 이름으로 못 찾음

### 확인

- `/api/auth/me` → `providers: ["google", "kakao"]`
- 교내 자원 197개가 pgvector에 들어감 (처음 한 번 임베딩)
- 아이디 가입·로그인, 구글·카카오 로그인 후 홈으로 돌아와 이름 표시

## B. 학과 확장과 강의계획서 수집 (11/13~14)

학과를 소프트웨어학부 하나에서 23개로 늘리는 작업 중 내 몫(요람·강의계획서 데이터). 엔진·학과 설정은 팀원.

### 대학요람 교과과정 (#91, #92)

- 요람 PDF(528쪽)에서 학과별 표를 pypdf `extract_text()` + 정규식으로 한 줄씩 읽어 기존 `curriculum_sw.json`과 같은 형식으로
- 학정번호 없는 신설 과목은 `code=null, new=true`

### 강의계획서 수집 (데스크톱)

- 학과코드 찾기 → 대상 과목 csv → 수집 순서. 학과마다 학번별 코드가 여러 개라 같이 넣어야 학년이 다 잡힘
- 여러 학과는 한 줄로 이어서 밤새 돌림
- 원문은 깃에 절대 안 올림 : 교수 이름·연락처가 들어 있음 (`data/private/`, .gitignore)
- 요약 : 원문 → 개요·수업목표·성적평가 비중만 남겨 `syllabi_<학과>.json`. 엔진이 자동으로 같이 읽음

| 학과 | 과목 | PR |
| --- | --- | --- |
| 데이터사이언스 / AI반도체 | 29 / 33 | #93, #94 |
| AI보건정보관리 / 경영 | 32 / 70 | #97, #98 |
| 보건행정 / 의공·바이오공 / 방사선 / 연계전공 | 39 / 50 / 43 / 11 | #104 |
| 과기대 5개 + 보건과학대학 4개 | 393 | #125 |

## C. 팀원 배포 권한 (11/13)

- 팀원 계정은 docker 그룹엔 있는데 저장소가 내 홈 폴더 안이라 배포를 못 함
- 폴더 권한을 열거나 저장소를 옮기지 않고(실행 중인 컨테이너가 그 경로를 씀), **배포 스크립트 하나만** 내 계정으로 실행하게 허용

```bash
# ~/deploy-careernavi.sh (내 계정 소유)
cd /home/haewonlee/career-navi
git checkout main
git pull --ff-only
if [ "${1:-}" = "--demo" ]; then rm -f backend/demo_result.json; fi   # 엔진 바뀌었을 때만
docker restart api
docker run --rm -v /home/haewonlee/career-navi/frontend:/app -w /app node:22 sh -c "npm install && npm run build"
docker restart web
```

```bash
echo '<팀원 계정> ALL=(haewonlee) NOPASSWD: /home/haewonlee/deploy-careernavi.sh' | sudo tee /etc/sudoers.d/careernavi-deploy
sudo chmod 440 /etc/sudoers.d/careernavi-deploy
sudo visudo -cf /etc/sudoers.d/careernavi-deploy   # parsed OK 확인
```

- 팀원이 docker 그룹이라 사실상 VM 전체 권한이 있음 → 이건 보안이 아니라 실수 방지 (파일 주인이 계속 나라서 git이 안 꼬임)
  - sudoers : 누가 어떤 명령을 누구 권한으로 실행할 수 있는지 적는 설정
  - `git pull --ff-only` : 서버 쪽에 따로 바뀐 게 있으면 합치지 않고 멈춤
- VM 상태 (11/13) : 메모리 3.3G 중 여유 1.8G, 디스크 16G 남음. 팀원 #102로 서버 준비(warmup) 238초 → 9초

## 트러블슈팅

### 1. DB 연결 실패 (.env 값 실수)

- 증상: `password authentication failed`
- 원인 ①: `.env`에 틀의 꺾쇠(`<...>`)를 그대로 넣음 → 실제 값으로 교체
- 원인 ②: 줄이 `DATABASE_URL=DATABASE_URL=...`로 겹침 → `sed`로 앞부분 제거
- 확인할 때 비밀번호를 화면에 안 띄우려고 `sed`로 비밀번호 부분만 `****`로 가려서 출력

### 2. 팀원 계정이 배포를 못 함

- 증상: 팀원 계정에서 `ls /home/haewonlee/career-navi` → Permission denied. `docker ps`는 됨
- 원인: 저장소가 내 홈 폴더 안이고, 홈 폴더는 다른 사용자가 못 들어감
- 해결: 배포 스크립트 하나만 sudoers로 허용 (C)
- 재발 방지: 다른 사람이 배포해야 하는 서버는 처음부터 배포 스크립트 + sudoers로

### 3. 구글 콘솔 설정

- 리디렉션 URI를 「자바스크립트 원본」 칸에 넣어 "경로를 포함할 수 없습니다" → 아래 「승인된 리디렉션 URI」 칸으로
- 「앱 게시」 버튼 비활성 → 브랜딩에 홈페이지·개인정보처리방침 URL이 없어서. 처리방침 페이지를 만들고 입력

## 남은 작업

- [x] 로그인 + 진단 저장 + 로드맵 체크 + pgvector (PR #38)
- [x] 학과 23개 데이터 (요람·강의계획서 요약)
- [x] 팀원 배포 권한
- [ ] DB 백업 (`pg_dump` 크론)
