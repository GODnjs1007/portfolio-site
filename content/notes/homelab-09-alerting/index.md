---
title: "홈랩 9단계 · 장애 대응과 알림"
date: 2026-12-12
projects: ["homelab"]
step: 9
summary: "서버나 사이트가 죽으면 사람이 화면을 보고 있지 않아도 2분 안에 알림이 오게 한다."
tags: ["모니터링", "컨테이너", "리눅스", "트러블슈팅"]
troubleshooting:
  - "인터넷 이전 뒤 ihaewon.com 1033"
  - "Grafana 비번 바꾼 뒤에도 로그인 401"
  - "Prometheus 컨테이너에서 Tailscale 이름이 안 풀림"
  - "gateway(LXC) ssh 비번 계속 틀림"
  - "Alertmanager v0.27에서 \"no discord webhook URL provided\""
  - "디스코드 알림 제목에 서버 IP 노출"
  - "폰으로 디스코드 푸시가 안 울림 (미해결)"
draft: false
---

## 목표

- 서버나 사이트가 죽으면 사람이 화면을 보고 있지 않아도 2분 안에 알림이 오게 한다 (12.12)
- 7단계는 "화면으로 본다"까지였음. 이번엔 "알아채고 대응한다"까지
- 계기 : 12.12 인터넷 이전 뒤 VM이 전부 꺼져 있었는데 ihaewon.com이 1033으로 죽은 걸 늦게 알았음 (트러블슈팅 1번 참고)

## A. 감시 대상 정리

- Grafana 관리자 비번 재설정 (7단계부터 남은 일)
  - compose의 `GF_SECURITY_ADMIN_PASSWORD`는 처음 켜질 때만 적용 → 컨테이너 안에서 초기화 명령으로 바꿈
  - 비번은 명령어에 직접 쓰지 않고 `read -s`로 입력 → `--password-from-stdin`으로 넘김
    - read -s : 입력한 글자를 화면에 안 보여주고 변수에 담음. 셸 기록(history)에도 안 남음
  - 비번은 VM의 `infra/monitoring/.env`에만 둠 (깃 제외). 다음 `docker compose up` 때 자동으로 읽음
  - 확인 : VM 안에서 `curl -u admin:비번 localhost:3000/api/user` → 200 (트러블슈팅 2번 참고)
- 새 VM 5대에 node-exporter 설치 : calendar, careernavi, yeoulmok, hairnote, gateway
  - VM 4대는 7단계 B와 같이 `apt install prometheus-node-exporter`. 맥에서 ssh로 한 대씩 차례로 돌림
  - gateway는 LXC라 내 계정이 없음 → Proxmox 호스트에서 `pct exec`로 설치 (트러블슈팅 4번 참고)
    - LXC : VM처럼 따로 떨어진 서버지만 OS를 통째로 띄우지 않고 호스트와 커널을 같이 쓰는 가벼운 방식
    - pct exec : Proxmox 호스트에서 LXC 안에 바로 명령을 넣는 명령 (로그인 필요 없음)
  - 5대 모두 실행 중(active) · 자동 시작(enabled) · 지표 1,800~2,100개, portfolio VM에서 `이름:9100` 접속 200
- 수집 대상 정리 (`targets.local.yml`)
  - 추가 : 위 5대 / 빼기 : ecg, paper (꺼둔 VM) / 그대로 : portfolio, proxmox → 총 7대
  - Prometheus 컨테이너 안에서는 Tailscale 이름이 안 풀려서 IP를 씀 (트러블슈팅 3번 참고)
  - IP는 VM이 `tailscale ip -4 이름`으로 직접 찾아 파일에 씀 → 채팅·깃에 IP가 안 나감
  - 깃에는 `targets.example.yml`(자리표시)만 갱신. 이전 목록은 VM 홈에 백업
  - 재시작 없이 30초 안에 반영 (refresh_interval 30s), Prometheus targets에서 7대 모두 UP
- 컨테이너 패널 범례를 ID → 이름으로
  - cAdvisor가 Docker 29에서 이름을 못 읽어 범례가 `234de9a633fd` 같은 ID로만 나왔음
  - `container_names.sh`가 1분마다(cron) "ID ↔ 이름" 표를 파일로 씀 → node-exporter가 그 파일을 지표로 내보냄 → Grafana 식에서 ID 옆에 이름을 붙임
    - textfile collector : node-exporter가 정해진 폴더의 `.prom` 파일을 읽어 지표로 내보내는 기능
    - cron : 정해진 시간마다 명령을 자동 실행하는 리눅스 기능
    - `group_left` : 두 지표를 같은 값(cid)으로 잇고 오른쪽의 라벨(cname)을 가져오는 Prometheus 문법
  - 컨테이너를 새로 만들면 ID가 바뀌어서 최대 1분은 그 선이 안 보일 수 있음

## B. 사이트 감시

- 서버가 살아 있어도 사이트는 죽을 수 있음 (Cloudflare Tunnel 끊김, 컨테이너 죽음) → 주소를 직접 열어보는 감시 추가
- blackbox_exporter를 portfolio의 모니터링 compose에 추가. 포트는 밖으로 안 엶
  - blackbox_exporter : 서버 안을 보는 게 아니라 손님처럼 밖에서 주소에 접속해보고 성공/실패·응답 시간을 숫자로 남기는 프로그램
  - probe_success : 1 = 성공, 0 = 실패 / probe_duration_seconds : 응답 시간
- 감시 주소 5개, 1분마다 (사이트는 15초마다 볼 필요 없어서)

| 이름 | 주소 | 처음 확인 (12.12) |
| --- | --- | --- |
| portfolio | https://ihaewon.com | 성공, 0.35초 |
| calendar | https://calendar.ihaewon.com | 성공, 0.29초 |
| careernavi | https://careernavi.ihaewon.com | 성공, 0.41초 |
| hairnote | https://hairnote.ihaewon.com | 성공, 0.27초 |
| yeoulmok | https://yeoulmok.ihaewon.com/api/health | 성공, 0.30초 |

- 홈랩 → 인터넷 → Cloudflare → 홈랩으로 돌아오는 길 전체를 확인함. 그래서 터널이 끊겨도 잡힘
- Prometheus에 `site` 수집 항목 추가. 주소를 blackbox에 넘겨서 대신 접속하게 함 (relabel)
  - relabel : 수집하기 전에 라벨을 바꾸는 설정. 여기선 "접속할 주소"를 blackbox로 바꾸고 원래 주소는 검사 대상으로 넘김
- 적용 전에 VM에서 임시 컨테이너로 `promtool check config` 통과 확인 후 반영

## C. 디스코드 알림

- Alertmanager를 compose에 추가해서 알림을 디스코드 `#alerts` 채널로 보냄
  - Alertmanager : Prometheus가 "문제 생김"이라고 판단한 걸 받아서 메신저로 보내는 프로그램. 같은 알림이 반복해서 오는 것도 막음
  - 웹훅 : 이 주소로 보내면 그 채널에 글이 올라가는 채널 전용 주소. 아는 사람은 누구나 글을 쓸 수 있어서 비밀값
- 디스코드를 고른 이유 : 웹훅 주소 하나로 끝나고, 알림이 채널에 쌓여서 기록으로 보기 좋음 (텔레그램도 후보였음)
- 웹훅 주소는 VM의 `alertmanager/discord_webhook` 파일에만 (깃 제외). 설정 파일은 그 파일 위치만 가리킴 (`webhook_url_file`)
  - Alertmanager v0.27은 디스코드에서 이 방식을 지원 안 해서 v0.28.1 사용 (트러블슈팅 5번 참고)
- 알림 묶기·간격
  - group_by [alertname, name] : 같은 알림·같은 서버끼리 한 번에
  - group_wait 30s : 첫 알림은 30초 모았다가 보냄
  - group_interval 5m : 같은 묶음에 변화가 생기면 5분 뒤 (복구 알림이 최대 5분 늦을 수 있는 이유)
  - repeat_interval 4h : 안 고쳐지면 4시간마다 다시
  - send_resolved : 복구되면 복구 알림도 보냄
- 알림 규칙 변경 (`alerts.yml`)
  - 사이트다운 추가 : `probe_success{job="site"} == 0`이 1분 지속
  - 서버다운 2분 → 1분 : 1분 지속 + 30초 대기 → 꺼지고 약 2분 안에 도착이 목표
- 디스코드 메시지 양식을 직접 정함
  - 기본 양식은 제목에 서버 IP가 나오고, 안 열리는 Source 링크가 붙음 (트러블슈팅 6번 참고)
  - 제목 `[장애] 서버다운 hairnote` / `[복구] 서버다운 hairnote`, 본문은 요약 한 줄
- 확인 : `amtool alert add`로 테스트 알림 → 30초 뒤 디스코드 도착, 5분 뒤 복구 메시지 도착
  - amtool : Alertmanager에 들어 있는 명령줄 도구. 설정 검사, 테스트 알림 보내기 등

## D. 장애 실험

- hairnote VM(107)을 Proxmox에서 일부러 종료하고 알림이 오는지 확인 (12.12, 2회)
  - portfolio는 감시 프로그램이 있어서 제외. 서비스 VM을 끄면 서버다운·사이트다운이 둘 다 울림
  - `qm shutdown 107` : OS가 스스로 꺼지게 하는 정상 종료

| 단계 | 1차 | 2차 |
| --- | --- | --- |
| VM 종료 | 17:23:24 | 17:32 |
| Prometheus 감지 (pending) | 사이트 17:23:43 / 서버 17:23:58 | 사이트 17:32:43 / 서버 17:32:58 |
| 디스코드 도착 | 17:25 (약 2분) | 약 2분 |
| 다시 켜기 → 복구 알림 | 17:28 도착 | 17:38 복구 확인 |

- 알림 흐름 : 꺼짐 → Prometheus가 감지해 대기(pending) → 1분 계속되면 울림(firing) → Alertmanager 30초 모음 → 디스코드
  - pending : 조건은 만족했지만 아직 `for` 시간이 안 지난 상태. 잠깐 끊긴 걸로 알림이 오지 않게 함
- Grafana에서 hairnote DOWN, 울리는 알림 0 → 1로 바뀌는 것 확인
- 남은 문제 : 디스코드 메시지는 오는데 폰 푸시가 안 울림 (트러블슈팅 7번, 미해결)

![9-1 끄기 전 Grafana, hairnote UP (2차)](img-01.webp)
![9-2 hairnote DOWN, 울리는 알림 1 (2차)](img-02.webp)
![9-3 디스코드 사이트다운 알림 (1차, 메시지 양식 바꾸기 전)](img-03.webp)
![9-4 디스코드 복구 알림 (1차, 메시지 양식 바꾼 뒤)](img-04.webp)

## 포트 정리 (12.12, 8단계 남은 일)

- Prometheus(9090)·Grafana(3000)를 `127.0.0.1`에만 열도록 변경 → 같은 공유기(LAN) 안에서도 바로 접속 불가
- Grafana는 `tailscale serve --http 3000`으로 Tailscale 기기에서만 열림. 주소 `portfolio:3000`은 그대로
- 확인 : Tailscale 기기에서 접속 200

## 아이패드 상황판 (12.13)

- 아이패드에서 Tailscale로 Grafana에 접속하고, 주소 끝에 `&kiosk`를 붙여 홈 화면에 추가
  - kiosk 모드 : Grafana 메뉴를 숨기고 대시보드만 꽉 차게 보여주는 옵션
- 서버 7대 UP, 울리는 알림 0 확인

![9-5 아이패드 상황판](img-05.webp)

## 트러블슈팅

### 1. 인터넷 이전 뒤 ihaewon.com 1033

- 증상 : ihaewon.com 접속 시 Cloudflare 1033 에러
- 확인한 것 : Proxmox에서 VM이 전부 stopped
- 원인 : 인터넷 이전으로 미니PC가 꺼졌다 켜졌는데, VM에 자동 시작(onboot)이 안 켜져 있었음
  - 1033 : Cloudflare가 터널 반대편(cloudflared)을 찾지 못할 때 내는 에러
- 해결 : 100·103·104·105·107 켜고 onboot 1 설정
- 재발 방지 : 서버다운·사이트다운 알림을 디스코드로 보냄 (C). BIOS 정전 후 자동 부팅은 남은 작업

### 2. Grafana 비번 바꾼 뒤에도 로그인 401

- 증상 : 비번 초기화 성공 메시지가 나왔는데 새 비번으로 로그인 401
- 확인한 것 : Grafana 로그에 `invalid password`와 `too many consecutive incorrect login attempts ... temporarily blocked`
- 원인 : 브라우저에서 여러 번 틀려서 admin 로그인이 잠깐 잠김. 잠긴 동안은 맞는 비번도 401
  - Grafana는 짧은 시간에 여러 번 틀리면 일정 시간 로그인을 막음 (무작위 대입 방지)
- 해결 : 5분 기다린 뒤 `.env`의 비번으로 다시 테스트 → 200
- 재발 방지 : 401이 나오면 로그부터 보고, 잠금이면 시도를 멈추고 기다린다

### 3. Prometheus 컨테이너에서 Tailscale 이름이 안 풀림

- 증상 : portfolio VM에서는 `calendar:9100`이 열리는데, Prometheus 컨테이너 안에서는 `bad address`
- 원인 : Tailscale 이름 찾기(MagicDNS)는 VM의 DNS 설정에만 들어 있고, 도커 컨테이너는 그 설정을 못 씀
  - MagicDNS : Tailscale에 연결된 기기를 IP 대신 이름으로 찾게 해주는 기능
- 해결 : 목록에는 IP를 쓰고, IP는 VM에서 `tailscale ip -4 이름`으로 찾아 넣음
- 재발 방지 : `targets.example.yml` 주석에 이유를 적어둠

### 4. gateway(LXC) ssh 비번 계속 틀림

- 증상 : `ssh <사용자>@gateway`에서 비번을 맞게 쳐도 Permission denied
- 원인 : LXC는 만들 때 root 계정만 있음. 내 계정이 없었음
- 해결 : Proxmox 호스트에서 `pct exec <번호> -- 명령`으로 LXC 안에서 바로 실행
- 재발 방지 : 서버마다 계정이 다름. VM은 내 계정, LXC·Proxmox는 root

### 5. Alertmanager v0.27에서 "no discord webhook URL provided"

- 증상 : 웹훅 주소를 파일로 읽게 한 설정이 `amtool check-config`에서 실패
- 원인 : v0.27은 디스코드 설정에서 `webhook_url_file`을 지원 안 함
- 해결 : v0.28.1로 바꾸고 같은 검사 통과 확인
- 재발 방지 : 적용 전에 같은 버전 이미지로 설정 검사부터 한다

### 6. 디스코드 알림 제목에 서버 IP 노출

- 증상 : 서버다운 알림 제목에 Tailscale IP:9100이 그대로 나옴
- 원인 : 기본 양식이 제목에 라벨 값(instance 포함)을 모두 넣음
- 해결 : `title`·`message` 양식을 직접 정해서 알림 이름·서버 이름·요약만 보냄
- 재발 방지 : IP가 찍힌 예전 메시지는 채널에서 삭제, 캡처는 양식 바꾼 뒤 2차 실험으로 다시 찍음

### 7. 폰으로 디스코드 푸시가 안 울림 (미해결)

- 증상 : 맥 디스코드에는 알림이 오는데 폰 푸시는 안 울림
- 확인한 것
  - 맥 디스코드를 완전히 꺼도 안 울림
  - 서버 알림 "모든 메시지", 아이폰 알림 허용, 집중 모드 꺼짐, 예약된 요약 없음
  - 카드형(임베드) 말고 일반 글로 보내도 안 울림 → 양식 문제는 아님
  - Alertmanager 전송은 실패 0건
- 원인 : 아직 모름 (폰·계정 쪽)
- 다음에 해볼 것 : 폰 앱 재로그인 → 안 되면 텔레그램으로 바꾸기

## 9단계 용어

- node-exporter : 서버의 CPU·메모리·디스크 상태를 숫자로 내보내는 프로그램
- blackbox_exporter : 밖에서 주소에 접속해보고 성공/실패를 숫자로 남기는 프로그램
- Alertmanager : Prometheus 알림을 받아 메신저로 보내는 프로그램
- 웹훅 : 그 주소로 보내면 채널에 글이 올라가는 채널 전용 주소 (비밀값)
- pending / firing : 조건은 만족했지만 대기 중 / 진짜 울리는 상태
- LXC : 호스트와 커널을 같이 쓰는 가벼운 서버 (gateway)
- MagicDNS : Tailscale 기기를 IP 대신 이름으로 찾게 해주는 기능
- textfile collector : node-exporter가 폴더의 .prom 파일을 지표로 내보내는 기능
- cron : 정해진 시간마다 명령을 자동 실행하는 리눅스 기능

## 남은 작업

- [ ] 폰 디스코드 푸시 (트러블슈팅 7번)
- [x] 9090·3000 포트 노출 정리 (8단계 남은 일)
- [x] 아이패드 상황판 (kiosk 모드)
- [ ] BIOS 정전 후 자동 부팅 (나중에)
