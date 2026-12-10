---
title: "MiCAL 7단계 · 친구 기능"
date: 2026-11-22
projects: ["web-project"]
step: 7
summary: "팀플·약속 시간 잡기용 친구 기능. 친구의 일정 내용은 보여 주지 않고 공개 범위에 따라 '바쁜 시간'과 담은 공지만 내 캘린더에 겹쳐 본다."
tags: ["권한", "API", "Django"]
draft: false
---

## 목표

회의에서 나온 친구 기능. 팀플·약속 시간 잡기용으로, 친구의 일정 내용은 보여 주지 않고 '바쁜 시간'만 내 캘린더에 겹쳐 본다.

## A. 친구 서버

- 친구 코드: 프로필마다 8자리 (헷갈리는 0·O·1·I 뺀 문자). 구글·카카오 가입자는 보이는 아이디가 없어서 코드가 필요함
- 소셜 가입자의 내부 아이디(`kakao-123`)로는 안 찾아지게 막음
- `Friendship` 표: 신청한 회원 → 받은 회원, 수락 여부. 같은 쌍 중복 금지와 자기 자신 금지를 DB 제약으로
- 상대가 먼저 신청해 두었으면 내가 신청하는 순간 바로 친구

| API | 하는 일 |
| --- | --- |
| `GET /api/friends/` | 내 코드, 친구·받은 신청·보낸 신청 |
| `POST /api/friends/` | 코드(또는 아이디)로 신청, 1시간 30번까지 |
| `POST /api/friends/<id>/accept/` | 받은 신청 수락 |
| `DELETE /api/friends/<id>/` | 끊기·거절·취소 |
| `GET /api/friends/<id>/busy/` | 친구의 바쁜 시간 (한 번에 62일까지) |

```py
rows = (Event.objects.filter(owner_id=user_id, source=Event.Source.PERSONAL, start_at__lt=hi)
        .filter(Q(end_at__gte=lo) | Q(end_at__isnull=True, start_at__gte=lo - timedelta(days=1)))
        .order_by("start_at").values("start_at", "end_at", "all_day")[:500])   # DB에서부터 제목을 안 꺼냄
```

- 바쁜 시간에는 시작·끝 시각과 종일 여부만. 제목·장소·메모는 보내지 않음
- 런어스 과제 마감은 '그 시각에 바쁜 것'이 아니라서 뺌
- 수락한 친구만 볼 수 있고, 신청만 한 상태나 모르는 사람이면 404 (403이면 "있긴 하다"는 걸 알려주게 됨)

## B. 친구 화면

- '친구' 버튼, 받은 신청이 있으면 숫자 표시
- 친구 창: 내 코드·복사, 친구 추가, 받은 신청(수락·거절), 친구 목록(캘린더에 표시·끊기), 보낸 신청(취소)
- 캘린더: 친구 바쁜 시간을 회색 빗금 'OO 바쁨'으로, 오늘 앞뒤 약 4개월(62일씩 두 번)
- 개인정보 처리방침에 친구 기능 줄 추가

## C. 공개 범위·친한 친구·친구가 담은 공지

- 공개 범위를 둘로 나눔: 바쁜 시간(`share_busy`), 담은 공지(`share_pins`) 각각 나만 보기·친한 친구·전체
- 친한 친구는 각자 정함 → `from_close`, `to_close` 두 칸
- 보여줘도 되는지 판단을 함수 하나로 모음

```py
def shares_with(owner_profile, field, friendship):
    level = getattr(owner_profile, field)
    if not friendship.accepted or level == Profile.Share.NONE:
        return False
    return level == Profile.Share.ALL or friendship.is_close(owner_profile.user_id)
```

- `GET /api/friends/pins/`: 친구가 담은 공지를 `{"api-공지번호": [친구 id]}`로 한 번에. 상대의 공개 범위를 지킨 결과만
- 화면에서 숨겨도 API를 직접 부르면 보이므로 권한 검사는 서버에서
- 팀원 브랜치가 없는 API를 부르고 있어서, 화면은 살리고 있는 API로 연결

## D. 프로필 사진

- 문제: 사진이 브라우저(localStorage)에만 저장돼 친구 목록에는 안 보임
- 화면에서 가운데를 정사각형으로 잘라 192px JPEG로 줄여 data URL로 보냄, 서버는 6만 자·형식 검사 후 `Profile.avatar`에 저장
- 파일 서버 없이 DB 한 칸으로 해결. 대신 큰 사진은 못 받음
- 예전 브라우저 사진은 그 기기로 로그인하면 계정으로 한 번 옮김

## E. 확인

- 가짜 API로 두 계정 신청 → 배지 → 수락 → 캘린더 표시 → 표시 끄기 (PC·폰)
- 서버 테스트: 코드·아이디 신청, 서로 신청하면 바로 친구, 친구 아닌 사람은 바쁜 시간 못 봄, 응답에 제목 없음, 양쪽에서 끊기
- 실제 사이트에서 팀원 3명 신청·수락 확인

## 남은 작업

- [ ] 친구가 많아지면 바쁜 시간을 한 번에 받는 API (지금은 친구마다 2번 호출)
