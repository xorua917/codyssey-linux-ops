# 관제 수행 내역서

실행 위치는 `/home/agent-admin/agent-app/bin/monitor.sh`이고, 소유자는 `agent-dev:agent-core`, 모드는 `750`이다. 수동 실행과 cron 모두 `agent-admin`을 사용했다. 스크립트가 절대 경로와 PATH를 설정하므로 로그인 셸의 시작 파일에 의존하지 않는다.

| 상황 | 확인 | 관측 결과 |
|---|---|---|
| 정상 | `sudo -u agent-admin "$H/bin/monitor.sh"` | PID 1008과 TCP 15034 리슨, 종료 0. |
| 앱 종료 | 앱 소유 계정으로 실습 프로세스 종료 → 같은 스크립트 실행 | 프로세스·포트 경고가 모두 기록되고 종료 1. 일반 로그는 전후 1행으로 같았다. 재기동 후 PID 1320 리슨 확인. |
| 방화벽 비활성 | `sudo ufw --force disable` → 점검 → `sudo ufw --force enable` | `[WARNING] firewall inactive`, 종료 0. 복구 후 active와 두 허용 포트를 확인했다. |
| CPU 부하 | 1 vCPU 게스트에서 최대 7초 동안 단일 연산 수행 중 점검 | CPU가 100.0%로 측정됐다. 콘솔과 경고 파일 모두 20% 초과를 기록했다. |
| 자동 실행 | `sudo -u agent-admin crontab -l`, `wc -l`, `tail` | 12:48:11 UTC에 3행. 수동 실행 없이 기다린 뒤 12:49:29에 4행이었다. 새 행은 12:49:04에 기록됐다. |
| 요약 | `sudo -u agent-admin "$H/bin/summary.sh"` | 정상 표본 4개의 지표별 평균·최대·최소·개수를 출력했다. 경고 문장은 집계 대상에서 제외한다. |
| 보존 | `monitor.sh --maintain`, 파일 개수와 압축 무결성 확인 | 실습 로그와 분리한 마운트에서 회전 후 총 10개, 8일 된 닫힌 로그 압축, 31일 된 압축본 삭제를 확인했다. |

### 측정값의 범위와 종료 기준

- CPU는 게스트 전체의 `/proc/stat` 앞 8개 누적 카운터를 1초 간격으로 두 번 읽어, 전체 틱 중 idle·iowait를 뺀 비율을 구한다. 20%를 **초과**하면 경고한다.
- 메모리는 `(MemTotal - MemAvailable) / MemTotal`의 백분율이다. 게스트 전체에서 즉시 사용 가능한 메모리가 줄수록 높아진다. 10% 초과 시 경고한다.
- 디스크는 `df -P /`에 표시되는 루트 파일시스템 사용률이다. 80% 초과 시 경고한다. 세 지표 모두 임계값과 같으면 경고하지 않는다.
- 서비스 프로세스나 리슨 포트가 빠지면 정상 서비스를 관찰할 수 없어 경고 파일만 남기고 종료 1이다. 방화벽은 `sudo -n /usr/sbin/ufw status`의 실제 결과를 확인한다. 비활성과 확인 권한 오류를 구분하고, 두 경우 모두 자원 측정은 계속한다.

### cron과 로그 파일

일반 로그는 `[YYYY-MM-DD HH:MM:SS] PID:… CPU:…% MEM:…% DISK_USED:…%` 형식으로만 추가한다. 모든 경고에는 별도의 `monitor-warn.log`를 쓴다. 다음은 실습 계정의 실제 등록과 대기 전후 출력이다.

```text
$ printf "* * * * * %s/bin/monitor.sh\n12 0 * * * %s/bin/monitor.sh --maintain\n" "$H" "$H" | sudo -u agent-admin crontab - && sudo -u agent-admin crontab -l
* * * * * /home/agent-admin/agent-app/bin/monitor.sh
12 0 * * * /home/agent-admin/agent-app/bin/monitor.sh --maintain
[exit 0]

$ date -u; sudo -u agent-admin wc -l "$L/monitor.log"
Thu Dec 17 12:48:11 UTC 2026
3 /var/log/agent-app/monitor.log
[exit 0]

$ date -u; sudo -u agent-admin wc -l "$L/monitor.log"; sudo -u agent-admin tail -3 "$L/monitor.log"
Thu Dec 17 12:49:29 UTC 2026
4 /var/log/agent-app/monitor.log
[2026-12-17 12:47:57] PID:1320 CPU:35.5% MEM:31.7% DISK_USED:20%
[2026-12-17 12:48:07] PID:1320 CPU:100.0% MEM:39.5% DISK_USED:20%
[2026-12-17 12:49:04] PID:1320 CPU:72.6% MEM:52.8% DISK_USED:20%
[exit 0]
```

### 용량 관리와 보너스

새 줄을 쓰기 전에 10 MiB(10,485,760바이트)를 넘을지 계산한다. 넘으면 현재 파일 이름에 UTC 타임스탬프를 붙이고 새 파일에 쓴다. 일반·경고 각 계열에서 활성 1개와 회전·압축본을 합친 이전 파일 최대 9개를 유지한다. 파일 잠금으로 수동 실행, cron, 보존 작업 사이에서 회전과 쓰기가 겹치는 것을 막는다.

매일 00:12에 닫힌 지 7일 이상 된 로그를 `archive/`에 gzip으로 압축한다. 압축이 성공한 뒤 원본을 지우며, 압축 후 30일이 지난 파일을 정리한다. 아카이브가 없으면 만들고 대상이 없으면 성공으로 마친다. 로그 경로·쓰기 권한이 잘못되면 오류로 끝낸다. 활성 로그는 압축 대상에서 제외한다.

```text
Retention completed
$ ls -l monitor.log*
-rw-r----- 1 agent-admin agent-admin       65 Dec 17 12:50 monitor.log
-rw-r----- 1 agent-admin agent-admin 10485760 Dec 17 12:49 monitor.log.20261217T124955420835204
-rw-r----- 1 agent-admin agent-admin 10485760 Dec 17 12:49 monitor.log.20261217T124957727546841
-rw-r----- 1 agent-admin agent-admin 10485760 Dec 17 12:49 monitor.log.20261217T125000297947228
-rw-r----- 1 agent-admin agent-admin 10485760 Dec 17 12:50 monitor.log.20261217T125002421166261
-rw-r----- 1 agent-admin agent-admin 10485760 Dec 17 12:50 monitor.log.20261217T125005174546662
-rw-r----- 1 agent-admin agent-admin 10485760 Dec 17 12:50 monitor.log.20261217T125007607417298
-rw-r----- 1 agent-admin agent-admin 10485760 Dec 17 12:50 monitor.log.20261217T125009815920271
-rw-r----- 1 agent-admin agent-admin 10485760 Dec 17 12:50 monitor.log.20261217T125012403649546
-rw-r----- 1 agent-admin agent-admin 10485760 Dec 17 12:50 monitor.log.20261217T125014605514399
current + rotated files = 10
Retention completed
8-day-old closed file archived: archive/monitor.log.20261217T124955420835204.gz
Retention completed
31-day-old gzip removed
summary fixture (2 valid lines; 1 unrelated line)
metric samples mean_pct max_pct min_pct
CPU 2 3.00 5.0 1.0
MEM 2 5.00 8.0 2.0
DISK 2 6.00 9.0 3.0
```

[정상·실패·방화벽·CPU·cron 전체 출력](../evidence/session.txt)

<details>
<summary>정상·서비스 중지·방화벽 비활성·CPU 부하의 콘솔 출력</summary>

```text
$ sudo -u agent-admin "$M"
[HEALTH CHECK]
process agent-app-linux-x86 [OK] PID:1008
tcp/15034 LISTEN [OK]
firewall active
[RESOURCE MONITORING] CPU:37.5% MEM:35.3% DISK_USED:20%
[WARNING] CPU threshold exceeded (37.5% > 20%)
[WARNING] MEM threshold exceeded (35.3% > 10%)
[exit 0]
```

```text
$ bash /tmp/mission-kit/stop-normal.sh
[exit 0]

$ sudo -u agent-admin wc -l "$L/monitor.log"
1 /var/log/agent-app/monitor.log
[exit 0]

$ sudo -u agent-admin "$M"
[HEALTH CHECK]
[WARNING] process agent-app-linux-x86 absent
[WARNING] port 15034 is not listening
[exit 1]

$ sudo -u agent-admin wc -l "$L/monitor.log"; sudo -u agent-admin tail -2 "$L/monitor-warn.log"
1 /var/log/agent-app/monitor.log
[2026-12-17 12:47:50] [WARNING] process agent-app-linux-x86 absent
[2026-12-17 12:47:50] [WARNING] port 15034 is not listening
[exit 0]

$ bash /tmp/mission-kit/start-normal.sh
[exit 0]
```

```text
$ sudo ufw --force disable && sudo -u agent-admin "$M"
Firewall stopped and disabled on system startup
[HEALTH CHECK]
process agent-app-linux-x86 [OK] PID:1320
tcp/15034 LISTEN [OK]
[WARNING] firewall inactive
[RESOURCE MONITORING] CPU:35.5% MEM:31.7% DISK_USED:20%
[WARNING] CPU threshold exceeded (35.5% > 20%)
[WARNING] MEM threshold exceeded (31.7% > 10%)
[exit 0]

$ sudo ufw --force enable && sudo -u agent-admin sudo -n /usr/sbin/ufw status
Firewall is active and enabled on system startup
Status: active

To                         Action      From
--                         ------      ----
20022/tcp                  ALLOW       Anywhere
15034/tcp                  ALLOW       Anywhere
20022/tcp (v6)             ALLOW       Anywhere (v6)
15034/tcp (v6)             ALLOW       Anywhere (v6)

[exit 0]
```

```text
$ nproc
1
[exit 0]
$ timeout 7s sha256sum /dev/zero (single guest vCPU, output discarded)

$ sudo -u agent-admin "$M"
[HEALTH CHECK]
process agent-app-linux-x86 [OK] PID:1320
tcp/15034 LISTEN [OK]
firewall active
[RESOURCE MONITORING] CPU:100.0% MEM:39.5% DISK_USED:20%
[WARNING] CPU threshold exceeded (100.0% > 20%)
[WARNING] MEM threshold exceeded (39.5% > 10%)
[exit 0]

$ sudo -u agent-admin tail -5 "$L/monitor-warn.log"; sudo -u agent-admin tail -4 "$L/monitor.log"
[2026-12-17 12:47:56] [WARNING] firewall inactive
[2026-12-17 12:47:57] [WARNING] CPU threshold exceeded (35.5% > 20%)
[2026-12-17 12:47:57] [WARNING] MEM threshold exceeded (31.7% > 10%)
[2026-12-17 12:48:07] [WARNING] CPU threshold exceeded (100.0% > 20%)
[2026-12-17 12:48:07] [WARNING] MEM threshold exceeded (39.5% > 10%)
[2026-12-17 12:47:49] PID:1008 CPU:37.5% MEM:35.3% DISK_USED:20%
[2026-12-17 12:47:57] PID:1320 CPU:35.5% MEM:31.7% DISK_USED:20%
[2026-12-17 12:48:07] PID:1320 CPU:100.0% MEM:39.5% DISK_USED:20%
[exit 0]
```

</details>
