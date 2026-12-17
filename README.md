# 코디세이 Linux와 OS 실습 · 4-1 ~ 4-4

동일한 Debian 13 x86-64 실습 VM에서 계정 권한을 설정하고, 서버 진입 경로를 제한한 뒤, 관제 스크립트로 세 가지 장애를 분석했다.

## 검증 결과와 제출 자료

| 미션 | 제출 자료 | 직접 확인한 결과 |
|---|---|---|
| 4-1 · 파일과 디렉터리 권한 | [권한 점검표](4-1-permissions/docs/checklist.md) · [실패 3종 복구](4-1-permissions/docs/failure-recovery.md) · [계정별 실험](4-1-permissions/docs/bonus.md) | 같은 `444` 파일의 삭제 결과가 부모 쓰기 권한에 따라 달라짐 |
| 4-2 · 서버 문단속 | [설정·검증 내역서](4-2-server-access/docs/worklog.md) · [복구 절차](4-2-server-access/docs/rollback.md) | 20022·15034만 허용, 테스터 쓰기 차단, 앱 부팅 5/5·리슨 확인 |
| 4-3 · 자동 상태 점검 | [관제 코드](4-3-monitor/bin/monitor.sh) · [수행 내역서](4-3-monitor/docs/worklog.md) · [통계 코드](4-3-monitor/bin/summary.sh) | 프로세스·포트 오류 종료, 방화벽 경고 후 계속 실행, 실제 cron 로그 증가 |
| 4-4 · 장애 원인 분석 | [메모리](4-4-incidents/docs/oom.md) · [CPU](4-4-incidents/docs/cpu.md) · [교착 상태](4-4-incidents/docs/deadlock.md) · [스케줄링](4-4-incidents/docs/scheduling.md) | 제공 프로그램 8회 비교, RSS·Watchdog·스레드 대기 근거 확인 |

## 실행 방법

4-1의 권한 실험부터 시작해 4-2의 역할 계정과 서비스 경로를 갖춘 다음, 4-3에서 `sudo -u agent-admin /home/agent-admin/agent-app/bin/monitor.sh`를 실행한다. 4-4 보고서의 실행표는 같은 포트를 쓰는 장애 분석 앱을 별도로 관찰한 기록이다.

게스트는 Linux `6.12.122+deb13-amd64`, ext4, 1 vCPU, 할당 메모리 768 MiB다. QEMU를 전용 Docker 컨테이너 안에서 실행했다. 게스트 포트는 컨트롤러의 루프백에서만 연결했고 Windows 호스트로 포트를 게시하지 않았다. 측정 시각은 UTC다.

명령 블록은 실제 실습 출력을 발췌했다. 각 미션의 `evidence/`에는 터미널의 줄바꿈을 정리한 기록이 있다. `[exit N]`은 명령 종료 직후 수집기가 읽은 종료 코드다. 재실행에는 과제에서 배포한 원본 실행 파일과 전용 Linux 환경이 필요하다. [관제 실행 방법](4-3-monitor/README.md) · [장애 측정 방법과 표본](4-4-incidents/README.md)

## 보너스 실험

<!-- G-001 -->
[계정별 접근 비교](4-1-permissions/docs/bonus.md) · [방화벽과 ACL 되돌리기](4-2-server-access/docs/rollback.md) · [로그 통계·압축·만료 실측](4-3-monitor/evidence/retention.txt) · [작업 순서와 스케줄링](4-4-incidents/docs/scheduling.md)
