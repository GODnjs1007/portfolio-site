---
title: "AWS 인프라 10단계"
summary: "EC2 한 대에서 시작해 VPC, ALB·Auto Scaling, Terraform, Private RDS, ECS, CloudWatch까지 단계별로 확장한 실습입니다."
role: "개인 프로젝트"
status: "진행 중"
category: "인프라"
stack: ["EC2", "VPC", "ALB", "Auto Scaling", "Terraform", "RDS", "Docker", "ECS Fargate", "CloudWatch"]
period: "2026.07 ~ 2026.09"
featured: true
weight: 1
mapLabel: "aws"
relations: ["다음 단계 → 홈랩"]
diagram:
  src: "diagram-aws.webp"
  alt: "AWS 최종 구성도"
  oneline: "EC2 1대에서 시작해 9단계에 걸쳐 2개 AZ·ALB·ECS Fargate·프라이빗 RDS 구조로 넓히고, Terraform 코드와 CloudWatch 메일 알림까지 붙였습니다."
brief:
  why: "콘솔에서 서버 한 대를 띄우는 것부터 시작해, 서버를 늘리고 코드로 만들고 컨테이너로 옮기고 감시하는 과정을 한 단계씩 해봤습니다."
  did:
    - "EC2에 Nginx 배포, 일부러 장애 4종을 만들어 로그로 원인 찾기"
    - "VPC·보안 그룹·탄력적 IP로 접근 범위 좁히기"
    - "ALB + Auto Scaling으로 두 AZ에 서버 분산"
    - "Terraform으로 인프라 코드화, 퍼블릭 EC2와 Private RDS 분리"
    - "Docker 이미지 → ECR → ECS Fargate 배포"
    - "CloudWatch 로그 확인과 이메일 알람 구성"
  verified:
    - "ALB 주소를 새로고침하면 AZ-2a, 2b 서버가 번갈아 응답"
    - "서버의 Nginx를 중지시켜 자동 복구 동작 확인"
    - "ECS 태스크를 강제로 중지시켜 새 태스크로 자동 교체되는 것 확인"
    - "알람을 실제로 발생시켜 이메일 수신까지 확인"
steps:
  - { name: "EC2 + Nginx 기본 배포", status: "완료", note: "aws-01-ec2-nginx" }
  - { name: "커스텀 웹페이지 배포", status: "완료", note: "aws-02-custom-page" }
  - { name: "장애 발생 및 트러블슈팅", status: "완료", note: "aws-03-troubleshooting" }
  - { name: "VPC·보안 설정", status: "완료", note: "aws-04-vpc-security" }
  - { name: "ALB·Auto Scaling", status: "완료", note: "aws-05-alb-asg" }
  - { name: "Terraform 자동화", status: "완료", note: "aws-06-terraform" }
  - { name: "Terraform 기반 Private RDS", status: "완료", note: "aws-07-private-rds" }
  - { name: "Docker·ECS", status: "완료", note: "aws-08-docker-ecs" }
  - { name: "CloudWatch 모니터링", status: "완료", note: "aws-09-cloudwatch" }
  - { name: "비용·보안 최적화", status: "예정" }
next: "10단계 비용·보안 최적화를 진행합니다."
draft: false
---

<!-- 작성 틀: 선택한 이유 / 배운 점 은 직접 작성 -->
