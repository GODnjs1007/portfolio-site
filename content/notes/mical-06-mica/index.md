---
title: "MiCAL 6단계 · AI 비서 MiCA"
date: 2026-11-19
projects: ["web-project"]
step: 6
summary: "기획 때 구독 서비스로 잡아둔 AI 비서 MiCA를 실제로 붙인다. Gemini로 나한테 맞는 공지를 골라 주고, 말로 적은 일정을 개인 일정으로 넣어 준다."
tags: ["생성형 AI", "API", "트러블슈팅"]
troubleshooting:
  - "추천이 '요청을 처리하지 못했어요'로 끊김"
draft: false
---

## 목표

기획 때 '구독 서비스'로 잡아둔 AI 비서 MiCA를 실제로 붙인다. Gemini로 나한테 맞는 공지를 골라 주고, 말로 적은 일정을 개인 일정으로 넣어 준다.

## A. 공지 추천

- 학년·전공을 받아 Gemini로 나한테 맞는 공지를 최대 8개 추천 (`POST /api/mica/recommend/`)
- 서버가 먼저 후보를 만듦: 앞으로 120일 안 마감인 장학금·공모전·프로그램 + 내 학과 일정
- Gemini는 후보 중에서 고르기만. 돌아온 id 중 후보에 실제로 있는 것만 남기고, 내용은 Gemini 답이 아니라 DB 값을 씀

```py
for choice in answer.get("items") or []:
    key = str(choice.get("id", ""))
    if key in lookup and key not in seen:   # 후보에 없는 id(지어낸 공지)는 버림
        seen.add(key)
        items.append({**lookup[key], "reason": str(choice.get("reason", ""))[:300]})
    if len(items) >= MAX_PICKS:
        break
```

- 답은 JSON 스키마를 지정해서 받음 → 파싱 실패가 적음
- 키는 서버 `.env`에만. 처리방침에 Gemini로 보내는 것(학년·전공·관심사·공지 제목) 추가, 이름·아이디·런어스 주소는 안 보냄
- 실제로 써 보니 다른 지역 한정 장학금이 섞여 나옴 → 프로필에 '사는 지역(시·군·구까지, 번지 숫자는 거절)'을 받고, 지역을 모르면 지역 한정 공지는 뺌

## B. 말로 일정 넣기·삭제

- "월요일마다 9시부터 12시까지 근로출근 넣어줘" → 날짜별 미리보기 → 확인하면 개인 일정으로
- Gemini는 '무엇을·어느 요일·몇 시' 규칙만 뽑고 날짜 펼치기는 서버 코드가 계산

```py
if item.get("repeat") == "weekly":
    days = {WEEKDAYS.index(d) for d in item.get("weekdays") or [] if d in WEEKDAYS}
    first = max(_date(item.get("from_date")) or today, today)
    until = _date(item.get("until_date")) or first + timedelta(weeks=DEFAULT_WEEKS) - timedelta(days=1)
    until = min(until, last)
    day = first
    while day <= until:
        if day.weekday() in days:
            out.append({"title": title, "date": day.isoformat(), **times})
        day += timedelta(days=1)
return out[:MAX_EVENTS], defaulted
```

- 기간이 없으면 8주, 최대 60개. 끝 시각이 없거나 시작보다 이르면 1시간으로
- 바로 저장하지 않고 미리보기 → 고치기 요청("12시까지로", "수요일도 추가"), 날짜별 빼기
- '일정 삭제': 개인 일정을 제목으로 찾아 한꺼번에 삭제·되돌리기 (매주로 펼친 8주치를 지울 때)
- AI에 날짜 계산을 맡기지 않는 이유: 요일·날짜 계산은 틀릴 수 있고, 코드는 항상 같은 답을 냄

## C. 요금제 3단계와 입력창 하나로

| 요금제 | 할 수 있는 것 |
| --- | --- |
| 무료 | 안내만 보임 |
| 3,300원 (basic) | 말로 일정 넣기·지우기 |
| 5,500원 (plus) | + 학과·학년 맞춤 공지 추천 |

- 실제 결제는 없고 관리 화면에서 회원별 요금제를 고름 (기획의 구독 모델을 보여주는 용도)
- 켜져 있던 회원은 기능이 안 줄게 plus로 옮기고, 예전 `mica_enabled`는 '3,300원 이상' 뜻의 속성으로 남겨 예전 코드·테스트가 그대로 돌아감
- 문지기 `gate`: 요금제·키 설정·1시간 20번을 Gemini 부르기 전에 확인 → 무료 회원 요청은 비용 0

```py
def gate(request, need="basic"):
    profile = get_profile(request.user)
    if not profile.mica_enabled:                            # 403
        return _forbidden()
    if need == "plus" and not profile.mica_can_recommend:  # 403 plus_required
        return _plus_required()
    if not gemini.is_configured():                          # 503
        return Response(..., status=503)
    if _too_many(request.user.id):                          # 429
        return Response(..., status=429)
    return None
```

- 입력창 하나(`/api/mica/ask/`): 학생이 적은 말을 Gemini가 '넣기 / 추천 / 지우기 / 그 외'로 구분하고 필요한 값을 한 번에 뽑음. 탭 3개 → 입력창 + 예시 버튼 4개

## 트러블슈팅

### 1. 추천이 '요청을 처리하지 못했어요'로 끊김

- 증상 : 입력창을 합친 뒤 추천만 실패. 화면엔 기본 문구만
- 확인한 것 : 추천이 Gemini를 두 번(구분 → 추천) 부름
- 원인 : gunicorn 기본 시간 제한 30초를 넘겨 워커가 끊기고 JSON 대신 오류 페이지가 감
- 해결 : `--timeout 90`. '추천'·'장학금 알려줘' 같은 말은 구분 단계 없이 바로 추천 (Gemini 한 번). '넣어'·'지워'가 섞이면 AI가 구분. 화면은 502·504·500이면 이유가 보이는 문구
- 재발 방지 : 외부 AI를 여러 번 부르는 요청은 웹 서버 시간 제한과 같이 본다
