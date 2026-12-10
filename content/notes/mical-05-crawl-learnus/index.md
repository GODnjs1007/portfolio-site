---
title: "MiCAL 5단계 · 크롤링 자동화와 런어스 연동"
date: 2026-11-13
projects: ["web-project"]
step: 5
summary: "크롤러가 서버에서 정해진 주기로 알아서 돌게 하고, 회원이 등록한 런어스 캘린더 주소로 과제 마감을 받아와 그 사람 캘린더에만 넣는다."
tags: ["cron", "자동화", "트러블슈팅"]
troubleshooting:
  - "crawl.sh: Permission denied"
  - "지운 글이 다시 생길 수 있음"
  - "런어스 2시간 자동 실행이 등록 안 돼 있음"
draft: false
---

## 목표

크롤러가 서버에서 정해진 주기로 알아서 돌게 하고, 회원이 등록한 런어스 캘린더 주소로 과제 마감을 받아와 그 사람 캘린더에만 넣는다. (11/2 이후 적재가 멈춰 있었고, 런어스는 주소 저장까지만 돼 있었음)

## A. 크롤러 서버 반영과 주기 실행

- 팀원 크롤러 PR(날짜 정확도·공지 테이블·잠금·주기표)을 서버에 반영
  - 마이그레이션: 날짜 없는 공지용 `Notice` 표, 관리자가 고친 일정을 크롤링이 덮지 않게 하는 잠금(`locked`)
  - VM에 OCR 설치(`tesseract-ocr`, `tesseract-ocr-kor`) + 크롤러 전용 가상환경. 공지가 이미지·PDF로만 올라와도 신청 기간을 찾음
- cron 등록 (`infra/cron/crontab.example` 주기 그대로, 경로만 VM 기준으로)

| 대상 | 주기 |
| --- | --- |
| 학교 학사일정 | 매일 4시 |
| 장학금 | 평일 9·13·18시 |
| 학과 공지·공모전 | 평일 10·17시 |
| 비교과 | 평일 8~20시 매시 30분 |
| 런어스 과제 | 2시간마다 |
| 전체 다시 받기 | 일요일 3시 |

- `crawl.sh`: 크롤러 실행 → `import_events`로 DB에 넣기까지 한 번에. 로그는 `crawler/output/cron.log`
- 화면의 새로고침 버튼: 웹 컨테이너에는 크롤러를 안 넣음. 버튼은 DB(`CrawlRun`)에 '대기' 한 줄만 남기고 VM 작업자가 매분 가져가 실행

```py
def claim():   # 가장 오래된 대기 요청 하나를 '진행 중'으로 바꿔 가져감
    expire_stale()
    with transaction.atomic():
        run = (CrawlRun.objects.select_for_update().filter(status=S.QUEUED)
               .order_by("requested_at").first())
        if run is None:
            return None
        run.status, run.started_at = S.RUNNING, timezone.now()
        run.save(update_fields=["status", "started_at"])
    return run
```

- `select_for_update`로 잠가서 두 작업자가 같은 요청을 동시에 가져가지 않게. 끝난 뒤 10분은 다시 안 돌림 (학교 서버 부담), 멈춘 요청은 실패 처리
- 확인: 장학금 한 번 손으로 실행 → 18건 수집. 다음 날 화면에서 행사 890 → 947건

## B. 런어스 과제 동기화

- 런어스는 robots.txt로 수집 금지 → 크롤링 대신 사용자가 직접 준 iCal 주소 사용
- 크롤러가 아니라 백엔드(`events/learnus.py`)에 둠: 주소를 푸는 키가 서버 `.env`에만 있음
- 흐름: 암호문 풀기 → iCal 받기 → 파싱 → 그 사람 일정으로 upsert

```py
try:
    try:
        url = profile.get_learnus_url()
    except DecryptError:
        raise SyncError("key") from None
    counts = _upsert(profile.user, _fetch_items(url))
    profile.learnus_error = ""
except SyncError as e:
    profile.learnus_error = e.code
except Exception:
    profile.learnus_error = "network"     # 메시지에 URL이 있을 수 있어 종류만
```

- 주소를 등록하면 그 자리에서 한 번 받고, 그 뒤로는 cron이 2시간마다
- 실패해도 가입·설정 저장은 성공, 오류 종류만 화면에 안내. 로그에 주소 원문을 안 남김
- iCal에서 빠진 지난 과제는 지우지 않음 (내보내기가 '현재와 추후 2달'만 담아서)
- 과제 제목에 과목명을 붙임: `[SWE2009] 2차과제…` → `[웹프로그래밍] 2차과제 마감` (대학요람 PDF에서 뽑은 과목명 6,848개)
- 실제 주소로 첫 테스트: 등록 즉시 과제·퀴즈 18건

## 트러블슈팅

### 1. crawl.sh: Permission denied

- 증상 : 크롤러를 손으로 돌리자 `Permission denied`
- 확인한 것 : 깃에 파일 모드가 `100644`(실행 권한 없음)
- 원인 : 윈도우에서 만든 파일은 실행 권한이 깃에 기록되지 않음. cron도 같은 이유로 매번 실패했을 것
- 해결 : `git update-index --chmod=+x infra/cron/crawl.sh`로 권한만 커밋. VM에서 `chmod`만 하면 다음 `git pull` 때 로컬 변경으로 잡혀 꼬임
- 재발 방지 : 새 스크립트는 서버에서 `ls -l`로 `-rwx` 확인 후 cron 등록

### 2. 지운 글이 다시 생길 수 있음

- 증상 : 팀에서 빼기로 한 글을 DB에서 지웠는데 다음 cron 때 다시 들어올 수 있는 상황
- 원인 : 크롤러는 돌 때마다 결과 폴더의 모든 파일을 다시 넣음. 학과 결과 파일은 제외 규칙 전에 만들어진 옛날 파일
- 해결 : 학과·공모전 크롤러를 바로 한 번 돌려 결과 파일을 새 규칙으로 교체
- 재발 방지 : DB에서 글을 지울 때는 그 글이 든 결과 파일도 같이 새로 만들기

### 3. 런어스 2시간 자동 실행이 등록 안 돼 있음

- 증상 : 배포 후 `crontab -l | grep sync_learnus` 결과가 없음
- 원인 : cron은 그때의 예시 파일로 등록했고, 런어스 줄은 나중에 예시 파일에만 추가됨. 예시 파일을 고쳐도 서버 crontab은 안 바뀜
- 해결 : `(crontab -l; echo '15 */2 * * * ... sync_learnus ...') | crontab -`
- 재발 방지 : `crontab.example`이 바뀐 PR을 배포할 때는 서버 crontab도 같이 맞추기
