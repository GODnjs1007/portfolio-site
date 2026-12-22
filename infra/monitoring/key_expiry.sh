#!/bin/sh
# API 키 만료일을 Prometheus 지표로 바꾼다 (아이패드 상황판의 "API 키 남은 날", 3일 전 디스코드 알림)
# 키 값은 쓰지 않는다. 이름과 날짜만 keys.local.txt에 한 줄씩 (깃 제외)
#   예: 여울목 2026-12-31
# 키를 바꾸면 keys.local.txt 날짜를 고치고 이 파일을 다시 실행
# 만료 시각은 그날 0시(한국)로 잡는다 → 실제보다 최대 하루 일찍 알려줌
set -eu
cd "$(dirname "$0")"
mkdir -p textfile
tmp="textfile/.keys.prom.$$"
trap 'rm -f "$tmp"' EXIT
{
  echo '# HELP api_key_expiry_timestamp_seconds API 키 만료 시각'
  echo '# TYPE api_key_expiry_timestamp_seconds gauge'
  while read -r name day || [ -n "$name" ]; do
    case "$name" in ''|'#'*) continue ;; esac
    ts="$(TZ=Asia/Seoul date -d "$day" +%s)"
    printf 'api_key_expiry_timestamp_seconds{key="%s"} %s\n' "$name" "$ts"
  done < keys.local.txt
} > "$tmp"
chmod 644 "$tmp"
mv "$tmp" textfile/keys.prom
cat textfile/keys.prom
