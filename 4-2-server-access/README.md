# 4-2 · 실습 서버 문단속

일반 계정으로 SSH에 접속하고, 공용 업로드·키·로그의 접근 권한을 역할별로 확인했다. 제공된 x86 프로그램은 `agent-admin`으로 실행해 부팅 점검 5개를 통과했다.

## 실행 방법

실습 콘솔에서 복구 절차를 먼저 준비한다. 수행 내역서 순서로 설정한 뒤 `sudo -iu agent-admin`으로 새 셸을 열고 `"$AGENT_HOME/agent-app-linux-x86"`을 실행한다. 별도 세션에서 `ss -lnt 'sport = :15034'`로 리슨을 확인한다.

## 검증

- [수행 내역서와 최종 점검표](docs/worklog.md)
- [변경 전에 작성한 복구 절차](docs/rollback.md)
- [초기 설정 출력](evidence/setup.txt) · [권한·부팅·되돌리기 출력](evidence/verification.txt) · [새 SSH 세션 확인](evidence/ssh.txt)

## 보너스 · 되돌리기

<!-- G-001 -->
두 포트 허용 규칙과 테스터 ACL을 되돌린 시점, 다시 적용한 시점의 실제 결과를 비교했다. [명령 비교표](docs/rollback.md) · [결과 원문](evidence/verification.txt)
