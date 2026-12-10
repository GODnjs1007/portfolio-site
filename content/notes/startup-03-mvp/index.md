---
title: "모두의 창업 3단계 · MVP 개발 (홈랩 전용 VM)"
date: 2026-11-17
projects: ["startup-contest"]
step: 3
summary: "홈랩 자원을 점검해 VM 메모리 할당을 18GB에서 10.5GB로 줄이고 전용 VM을 명령 한 줄로 만들었다. 깃허브 조직·FastAPI+PostgreSQL+Caddy 뼈대·Cloudflare Tunnel 도메인을 하루에 올리고, 웹 사전 상담·견적 범위·실제 결제 금액으로 견적을 보정하는 기능, 앱 연동 API, Alembic 마이그레이션·백업·요청 제한까지 붙였다. 미용사 자문을 받아 2차 기능을 11/28 배포했다."
tags: ["홈랩", "Proxmox", "FastAPI", "PostgreSQL", "Docker", "트러블슈팅"]
troubleshooting:
  - "api 컨테이너 재시작 반복 (python-multipart 누락)"
  - "alembic 넣고 사이트 다운"
  - "터미널 로그를 VM 터미널에 붙여넣음"
  - "VM 시간대 UTC라 백업 시각이 어긋남"
  - "VM 안에서 ssh-copy-id 실행"
draft: false
---

## 목표

홈랩 미니PC에 서비스 전용 VM을 만들고, 깃허브 조직·FastAPI 뼈대·도메인까지 연결해 팀원이 바로 개발을 시작할 수 있게 한다. 이어서 웹 사전 상담과 견적 보정, 앱 연동 API를 만든다. (11/17 ~ 11/28)

- 팀 역할 (11/17 회의) : 나 = 사전질문 웹·서버·DB·API / 팀원 = 앱 / 팀원 = AI 이미지 합성
- 흐름 : A 자원 점검과 VM 생성 → B 깃허브 조직 → C 뼈대와 도메인 → D 웹 사전 상담과 견적 보정 → E 앱 연동 API와 DB 안전장치 → F API 2차·손님 웹 배포 → G 미용사 자문과 2차 기능

| 항목 | 값 |
| --- | --- |
| VM | 107 `hairnote` · 2코어 / 2GB / 30GB |
| 설치 | Ubuntu 26.04.1, Docker + Compose, cloudflared (systemd) |
| 서비스 | FastAPI + PostgreSQL 17 + Caddy (127.0.0.1:8080) |
| 외부 공개 | Cloudflare Tunnel → hairnote.ihaewon.com |
| DB | Alembic 마이그레이션, 매일 04:10 백업 14일 보관 |

## A. 홈랩 자원 점검과 VM 107 생성 (11/17)

### 점검

- 새 VM을 만들기 전에 미니PC(RAM 16GB)에 여유가 있는지 확인

```bash
free -h; qm list
for i in $(qm list | awk 'NR>1{print $1}'); do echo "=== $i"; qm config $i | grep -E '^(name|cores|memory)'; done
```

- 호스트 : 15GB 중 13GB 사용, 스왑 1.9GB 사용 중. 켜진 VM 할당 합계 18GB > 실제 RAM → 과할당

| VM | 할당 | 실제 사용 |
| --- | --- | --- |
| 100 portfolio | 4GB | 0.9GB |
| 103 careernavi | 4GB | 1.5GB |
| 104 yeoulmok | 4GB | 0.8GB |
| 105 calendar | 4GB | 0.9GB |
| 106 playlog | 2GB | 0.5GB |
| 합계 | 18GB | 약 4.6GB |

- 나머지는 VM 안의 캐시. VM이 한 번 잡은 메모리는 호스트에 잘 안 돌려줘서 호스트에선 꽉 찬 것처럼 보임

### 할당 줄이기

```bash
qm set 100 --memory 2048 && qm shutdown 100 && qm start 100
qm set 103 --memory 2560 && qm shutdown 103 && qm start 103
qm set 104 --memory 2048 && qm shutdown 104 && qm start 104
qm set 105 --memory 2048 && qm shutdown 105 && qm start 105
```

- 18GB → 10.5GB (+ 새 VM 2GB = 12.5GB, 호스트 몫 남김)
  - `qm set --memory` : 다음 부팅부터 적용이라 shutdown → start 필요

### VM 생성 (명령어로)

```bash
qm create 107 --name hairnote --ostype l26 --cpu host --cores 2 --memory 2048 \
  --agent 1 --net0 virtio,bridge=vmbr0 \
  --scsihw virtio-scsi-single --scsi0 local-lvm:30,discard=on,ssd=1 \
  --ide2 local:iso/ubuntu-26.04.1-live-server-amd64.iso,media=cdrom \
  --boot 'order=scsi0;ide2'
qm start 107
```

- 지금까진 웹 UI로 만들었는데 옵션을 다 알게 돼서 한 줄로
  - discard=on : VM에서 지운 공간을 미니PC 디스크로 돌려줌
  - --boot order=scsi0;ide2 : 디스크가 비어 있으면 ISO로 부팅 → 설치 후엔 디스크로

```bash
sudo lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
sudo apt update && sudo apt install -y qemu-guest-agent
curl -fsSL https://tailscale.com/install.sh | sh && sudo tailscale up
curl -fsSL https://get.docker.com | sudo sh && sudo usermod -aG docker $USER
```

## B. 깃허브 조직과 VM 연결 (11/17)

- 조직으로 한 이유 : 저장소가 최소 2개(서버·앱), 팀원이 이미 한 번 바뀜 → 개인 저장소면 권한이 내 계정에 묶임. 조직은 멤버만 넣고 빼면 됨
- 저장소 : `hairnote-api`(서버·DB·API + 사전질문 웹 + AI 폴더), `hairnote-app`(앱), 이후 `hairnote-web`
- VM은 배포 키로 연결
  - 배포 키 : 저장소 하나에만 붙는 SSH 키. 사람은 각자 깃허브 계정에 자기 키를 등록

## C. 프로젝트 뼈대와 도메인 (11/17)

- 스택 : FastAPI + PostgreSQL 17 + Caddy (docker compose)
- FastAPI를 고른 이유 : `/docs`에 API 명세가 자동으로 생김 → 앱 담당이 이걸 보고 바로 작업
- AI 키는 앱에 넣지 않고 서버 .env에만 → 앱은 서버를 거쳐 합성 요청

```txt
hairnote-api/
├─ api/app/
│  ├─ routers/   precheck, salons, images
│  ├─ engine/    card.py(응답 → 상담 카드), price.py(추가금)
│  ├─ ai/        synthesize() — 팀원
│  └─ models.py
├─ web/          사전질문 웹
├─ Caddyfile     /api/* → FastAPI, 나머지 → web
└─ docker-compose.yml   db + api + web(127.0.0.1:8080)
```

```bash
cd ~/hairnote-api && git pull
PW=$(openssl rand -hex 16); sed "s/change-me/$PW/g" .env.example > .env
docker compose up -d --build
curl localhost:8080/api/health   # {"ok":true}
```

- DB 비밀번호는 랜덤으로 만들어 .env에만 (.gitignore)
- 도메인 : 홈랩과 같은 Cloudflare Tunnel 방식. 외부에 열린 건 8080(웹·API)뿐, SSH·DB는 Tailscale 안에서만
- 서브도메인은 안 나눔 : 터널 한 줄 + Caddy가 경로로 나눔. 같은 주소라 CORS 문제 없음

## D. 웹 사전 상담과 견적 보정 (11/18~19)

### 바뀐 결정

| 항목 | 전 | 후 |
| --- | --- | --- |
| 링크 단위 | 매장 | **디자이너** (`/d/{slug}`) |
| 앱 이어받기 | 6자리 코드 | **휴대폰 번호** |
| 예상 추가금 | 합계 하나 | **범위** (최소~최대) |
| 개인정보 | - | 보낼 때 동의, 예약 확인 안 되면 7일 뒤 자동 삭제, 번호는 가려서 보여줌 |

### 웹 사전 상담 (9화면)

- 시작 → 기장 → 모질 → 손상·두피 → 최근 1년 시술 이력 → 원하는 시술 → 예상 추가금(영수증) → 이름·번호·예약시간·동의 → 보내기
- 각 질문에 "잘 모르겠어요" → 디자이너 카드의 「직접 확인 항목」으로
- 단순 HTML+JS (빌드 없음). 가짜 API 서버 + Playwright로 처음부터 끝까지 눌러보고 확인

### 예상 추가금 규칙 (`engine/price.py`)

- 고른 시술 기본가 합산, 펌·염색이면 기장 추가금. 기장을 모르면 가격표 기장 추가금 최소~최대를 범위로
- 손상 케어는 **판정하지 않고** 0 ~ 클리닉 가격 범위로만 ("필요 여부는 디자이너가 판단")
- 예 : 가슴 기장 · 펌 · 많이 상함 → 110,000 ~ 140,000원

### 시술 기록과 견적 보정 (`engine/calibrate.py`)

- 특허 핵심(실제 금액으로 견적을 계속 보정)을 실제로 돌아가게 만든 부분
- 디자이너가 시술 후 실제 결제 금액을 넣으면 예상 범위 안/높음/낮음 자동 판정
- 같은 디자이너 기록에서 범위를 벗어난 금액의 **75번째 백분위**를 다음 견적의 최대(또는 최소)에 반영
- 머리끝 상태별로 따로 계산(그룹 3건 이상), 부족하면 디자이너 전체 값. 금액 기록 5건 이상부터 적용
- 예 : 많이 상함 손님 4건이 예상보다 더 나왔으면 110,000~140,000 → 110,000~162,000원
- `/calibration` : 예상 범위 안 비율·보정 값 → 사업계획서의 「견적 정확도」 숫자

### 확인

- `scripts/smoke.sh` : 견적 → 보내기 → 카드 → 시술 기록 → 보정. 실제 150,000원 > 예상 최대 140,000원 → higher 자동 판정

## E. 앱 연동 API와 DB 안전장치 (11/19)

### 앱 API 요청서 처리

- 앱 담당이 API 요청서(14개 항목)를 보냄 → 휴대폰 인증·로그인·웹 답변 이어받기, 계정 삭제, 강제 업데이트(426), 디자이너 로그인·매장 정보, 카드 열람 기록 등 처리. 답변은 `docs/API_RESPONSE.md`
- 디자이너 로그인은 소셜 대신 휴대폰 인증 (앱 등록·개발자 계정 없이)
- 불가·보류도 이유와 함께 : 「카드 안 보낸 손님 예약 하루 전 알림」은 카드가 와야 예약을 알 수 있어서 불가
- 토큰은 서버에 해시만, 인증번호 3분·5회

### DB 마이그레이션 (Alembic)

- 전 : 켜질 때 `create_all` → 칸이 바뀌면 `docker compose down -v`로 **데이터 전부 삭제**해야 했음
- 후 : 켜질 때마다 `alembic upgrade head` → 데이터 유지하면서 구조만 최신으로

```bash
# Dockerfile CMD
alembic upgrade head && exec uvicorn app.main:app ...
docker compose exec api alembic check   # No new upgrade operations detected = OK
```

- 마이그레이션 : DB 구조 변경을 버전별 파일로 관리하는 것. 깃 커밋처럼 순서대로 적용됨

### 백업

```bash
./scripts/backup.sh          # pg_dump → ~/backups/hairnote/*.sql.gz, 14일 보관
./scripts/restore.sh <파일>   # yes 입력해야 복구
```

- cron 매일 04:10. 백업이 같은 VM 디스크에 있어서 VM이 죽으면 같이 사라짐 → 다른 곳 복사는 남은 과제

### 요청 제한

| 대상 | 제한 |
| --- | --- |
| 예상 추가금 | IP당 1분 60번 |
| 보내기 | IP당 1시간 10번, 같은 번호→같은 디자이너 하루 3번 |
| 인증번호 받기 | IP당 1시간 10번 |

- IP는 Cloudflare가 넣어주는 `CF-Connecting-IP` 헤더 (8080은 127.0.0.1에만 열려 있어 위조 불가)

### 확인

- smoke.sh : 견적 → 보내기 → 손님 인증·이어받기 → 틀린 번호 401 → 디자이너 카드 열기 → 시술 기록 → 남의 카드 401 → 계정 삭제 후 401. 전체 통과 + 재시작 후 데이터 유지

## F. API 2차와 손님 웹 배포 (11/19)

- 앱 2차·웹 API 요청서 반영, 손님 웹(hairnote-web)을 Caddy가 서빙. 빌드는 node를 docker로
- Caddy 보안 헤더(HSTS·CSP 등)·캐시 설정
- AI 미리보기 : 로그인 필수, 손님당 하루 5장, 얼굴 확인, 결과 사진 30일 보관, 서명된 주소로 보기
- 정한 것 : 손님이 탈퇴해도 시술 기록 있는 카드는 남김(디자이너의 고객 기록), 시술 기록 없는 카드는 7일 뒤 삭제

## G. 미용사 자문과 2차 기능 (11/23~28)

### 자문 내용

- 원칙 : 손님이 판단해야 하는 질문("숱 많아요?") 대신 겪은 걸로 묻는 우회 질문("말리는 데 얼마나 걸려요?")
- 남자 상담 때 실제로 보는 것 : 앞머리 길이, 옆머리 뜨는지, 블럭 여부, 뒤통수 모양
- 남자 시술비가 올라가는 주된 이유 : 다운펌 추가
- 기능 아이디어 : 손님이 자기 문진 카드를 붙여 질문하면 여러 디자이너가 답하는 헤어 Q&A → 특허 청구항·2라운드 계획에 반영

### 반영 (PR #33, 11/28 배포)

- 문진 v2 : 성별, 공통 우회 질문 4개, 남자 문진 8문항. 답변을 디자이너 말로 바꿔 카드에 표시 ("남자 · 상고·스포츠 · 옆 하얗게")
  - 우회 질문으로 추정한 값은 "(답변으로 추정)" 표시 — 판정이 아님
- 견적 : 남자는 기장 추가금 없음, 옆머리 뜨는데 다운펌 안 고르면 "다운펌 (상담 시 추가될 수 있음)" 0~가격
- 시술 기록 구체화 : 자른 방식(앞·블럭·옆·뒤), 추가 시술, 다음 방문 메모(담당 디자이너만)
- 카드 사진 바꾸기 : 올린 사진은 다시 그려 저장(EXIF·위치 제거)
- 마이그레이션 0004, 테스트 66개 통과
- 새 필드를 전부 선택으로 둬서 기존 앱·웹을 안 고쳐도 그대로 돌아감 (하위 호환)

```bash
cd ~/hairnote-api && git pull && docker compose up -d --build && sleep 10 && docker compose logs --tail=20 api
```

## 트러블슈팅

### 1. api 컨테이너 재시작 반복 (11/17)

- 증상: `Container ... is restarting`, health 응답 없음
- 원인: 이미지 업로드(Form) 라우터에 필요한 `python-multipart`가 requirements에 없어 FastAPI가 시작 못 함
- 해결: requirements에 추가 후 `docker compose up -d --build`

### 2. alembic 넣고 사이트 다운 (11/19)

- 증상: `Restarting (1)`, 로그에 `ModuleNotFoundError: No module named 'app'`
- 원인: `alembic` 명령은 현재 폴더를 파이썬 경로에 안 넣음 → `env.py`의 `from app import models` 실패
- 해결: `alembic.ini`에 `prepend_sys_path = .`
- 재발 방지: 배포 한 줄이 `&&`로 이어져 있으면 중간에 말없이 멈춤 → `docker compose ps` + `logs api --tail 40`으로 바로 확인

### 3. 터미널 로그를 VM 터미널에 붙여넣음 (11/19)

- 증상: 로그 한 줄 한 줄이 명령으로 실행됨
- 실제로 실행된 것
  - 로그 안 `...; docker compose down -v` → `;` 뒤가 실행돼 DB 초기화 (테스트 데이터만이라 피해 없음)
  - `=> [internal]` 같은 줄의 `>`가 파일 저장으로 해석 → 폴더에 이상한 파일 10개
  - `restore.sh`도 실행됐지만 경로가 없어서 바로 멈춤 (경로 + yes 확인 두 단계로 만든 덕분)
- 해결: `git status --short` → `git clean -n`(목록 확인) → `git clean -f`
- 재발 방지: 로그는 채팅에만 붙이기. 위험한 스크립트는 인자·확인 없으면 멈추게

### 4. VM 시간대 UTC라 백업 시각이 어긋남

- 증상: cron 04:10이 한국 시간 13:10
- 해결: `sudo timedatectl set-timezone Asia/Seoul && sudo systemctl restart cron`

### 5. VM 안에서 ssh-copy-id 실행

- 증상: `No identities found` → VM에서 키까지 만들어 엉뚱한 VM에 등록됨
- 원인: 프롬프트가 VM인 걸 못 보고 맥이라고 생각함
- 해결: 맥에서 다시 실행, 잘못 들어간 키는 `authorized_keys`에서 제거. 실수로 만든 키는 깃허브 배포 키로 재활용

### 6. 그 밖에

- 붙여넣기하면 `[200~`이 붙어 첫 명령부터 실패 → `&&`로 이은 한 줄로 붙여넣기
- `cloudflared tunnel login`이 계속 Waiting → 브라우저에서 도메인 선택 후 Authorize를 안 누름
- 깃허브 Deploy keys 추가 버튼 없음 → 조직 정책에서 꺼져 있었음

## 남은 작업

- [x] 전용 VM·도메인·뼈대, 웹 사전 상담, 견적 보정
- [x] 앱 연동 API, Alembic·백업·요청 제한
- [x] 미용사 자문 반영 2차 기능 (11/28)
- [ ] 백업 파일 VM 밖으로 복사
- [ ] 문자 업체 연결 (지금은 테스트 번호만)
- [ ] VM 비밀번호 로그인 차단
