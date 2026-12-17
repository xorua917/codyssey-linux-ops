# 4-3 · 1분 간격 서비스 관제

`monitor.sh`는 일반 계정에서 서비스 프로세스와 리슨 포트를 확인하고, 자원 사용률 한 줄을 기록한다. 앱이 멈추면 오류로 끝내고 방화벽 비활성이나 임계 초과는 경고 로그로 남긴다.

## 검증

- [관제 스크립트](bin/monitor.sh) · [통계 요약 스크립트](bin/summary.sh)
- [설치·실행·임계값과 검증 결과](docs/worklog.md)
- [운영 상태별 콘솔 원문](evidence/session.txt) · [보존 정책 실측](evidence/retention.txt)
- [장애 시험 후 일반 앱·cron·방화벽 복구 및 설치 파일 해시](evidence/restored.txt)

## 실행 방법

4-2 실습 환경과 해당 아키텍처의 제공 앱이 필요하다. 다음 명령은 이 폴더에서 실행한다.

```bash
H=/home/agent-admin/agent-app
sudo install -d -o agent-dev -g agent-core -m 0750 "$H/bin"
sudo install -o agent-dev -g agent-core -m 0750 bin/monitor.sh bin/summary.sh "$H/bin/"
sudo -u agent-admin "$H/bin/monitor.sh"
sudo -u agent-admin "$H/bin/summary.sh"
sudo -u agent-admin "$H/bin/monitor.sh" --maintain
```

계정 이름과 전체 실행 경로로 `pgrep`을 제한해 15자 이름 잘림과 검사 명령의 오검출을 피했다. `ss`는 지정 포트의 TCP 리슨 소켓을 직접 읽는다. 두 확인을 모두 통과한 실행만 정상 로그에 더한다.

## 보너스 · 통계와 보존

<!-- G-001 -->
`summary.sh`는 유효한 표본의 평균·최대·최소·개수를 계산한다. `monitor.sh --maintain`은 닫힌 로그의 압축과 보존 기간을 관리한다. [계산값과 압축·정리 결과](evidence/retention.txt)
