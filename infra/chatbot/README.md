# 포트폴리오 챗봇 중계 서버

```
방문자 → Cloudflare → site Nginx(/api/chat) → 이 서버(172.17.0.1:8787) → gateway:4000 (Tailscale)
                                                    │ 헬스체크 결과 먼저 확인
                                                    ├ 맥북·데스크톱 중 하나라도 켜짐 → model "chat"
                                                    └ 둘 다 꺼짐 → model "claude" 바로
```

- 게이트웨이 주소·키는 이 서버의 `.env`에만 둔다 (깃 제외). 브라우저엔 "mac/desktop/claude" 이름만 간다
- 제한: 방문자(IP)당 하루 10개, 전체 하루 200개, 질문 300자, 답 600토큰
- 챗봇 자료는 `content/` 의 프로젝트 front matter와 `about.md` (draft·confidential 제외). 글을 고치면 `docker compose restart`
- 로그에는 질문 내용을 남기지 않고 시각·답한 노드·걸린 시간만 남긴다 (`docker compose logs`)

## 설치 (portfolio VM)

```bash
cd ~/portfolio-site/infra/chatbot
# .env 에 LITELLM_MASTER_KEY=... 한 줄 (맥에서 파이프로 넣으면 복붙 없이 가능)
docker compose up -d --build
docker exec site nginx -s reload      # infra/nginx/site.conf 의 /api/chat 반영
curl -s localhost/api/chat/status     # {"nodes":{"mac":...,"desktop":...}} 나오면 성공
```
