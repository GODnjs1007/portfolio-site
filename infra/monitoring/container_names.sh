#!/bin/sh
# Grafana 컨테이너 패널에 이름을 붙이기 위한 "컨테이너 ID(앞 12자리) ↔ 이름" 대응표를 만든다
# cAdvisor는 Docker 29에서 이름을 못 읽어서(docker-compose.yml 주석) ID만 있음 → 이 표로 이름을 붙인다
# portfolio VM에서 cron으로 1분마다 실행:  * * * * * <이 파일 경로>
# 결과: ./textfile/containers.prom → node-exporter가 container_name_info 지표로 내보냄
set -eu
dir="$(cd "$(dirname "$0")" && pwd)/textfile"
mkdir -p "$dir"
tmp="$dir/.containers.prom.$$"   # .prom으로 안 끝나서 쓰는 도중엔 node-exporter가 안 읽음
{
  echo '# HELP container_name_info 컨테이너 ID 앞 12자리와 이름 대응'
  echo '# TYPE container_name_info gauge'
  docker ps --format '{{.ID}} {{.Names}}' | while read -r id name; do
    printf 'container_name_info{cid="%s",cname="%s"} 1\n' "$id" "$name"
  done
} > "$tmp"
mv "$tmp" "$dir/containers.prom"
