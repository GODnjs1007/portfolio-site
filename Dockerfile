# 사이트 이미지: Hugo로 빌드하고 결과(public/)만 Nginx에 담는다. GitHub Actions가 만든다
FROM ghcr.io/gohugoio/hugo:v0.172.1 AS build
USER root
WORKDIR /src
COPY . .
RUN hugo --destination /out

FROM nginx:1.31.6
LABEL org.opencontainers.image.source=https://github.com/GODnjs1007/portfolio-site
COPY --from=build /out /usr/share/nginx/html
