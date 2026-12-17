# 접속 보안과 역할별 권한 수행 내역서

작업은 실습 계정 `labops`로 시작했다. 게스트 직렬 콘솔을 확보하고 복구 절차를 적은 뒤, 방화벽 허용 → 방화벽 활성화 → SSH 변경·문법 검사·재로딩 → 새 접속 → 역할 계정·ACL·경로 설정 → 일반 계정 앱 실행 순으로 확인했다. 마지막에는 UFW 두 규칙 및 테스터 ACL을 실제로 되돌렸다가 다시 적용했다. [사전 복구 절차와 명령 비교표](rollback.md)

| 항목 | 확인 명령어 | 결과 |
|---|---|---|
| SSH 설정과 리슨 | `sudo /usr/sbin/sshd -t`, `sudo /usr/sbin/sshd -T`, `ss -lntp sport = :20022` | 문법 정상, 유효값 `port 20022`, `permitrootlogin no`. 게스트 IPv4·IPv6 리슨과 새 일반 계정 연결 확인. |
| 인바운드 방화벽 | `sudo ufw status verbose`, `sudo ufw status numbered` | active, 기본 incoming deny. 허용은 TCP 20022·15034 두 포트. 포트마다 IPv4·IPv6 행이 있다. |
| 역할 그룹 | `id agent-admin`, `id agent-dev`, `id agent-test`, `id labops` | 세 역할은 `agent-common`. 관리자·개발자는 추가로 `agent-core`. 실습 운영 계정은 어느 역할 그룹에도 속하지 않는다. |
| 역할의 sudo 범위 | `sudo visudo -cf /etc/sudoers`, 역할 계정에서 `sudo -n /usr/sbin/ufw status` 및 `status verbose` | 정확히 허용한 상태 조회만 성공했다. 추가 인수가 붙은 호출은 비대화 모드에서 실패했다. |
| 공용 업로드 | `getfacl -p "$AGENT_UPLOAD_DIR"`, 개발자의 쓰기, 테스터의 읽기·쓰기 | 개발자가 만든 `team-note`를 테스터가 읽었다. 새 파일 생성과 기존 파일 덧쓰기는 모두 거절됐다. |
| 키·로그 디렉터리 | `stat -c "%a %U:%G %n"`, 테스터의 `ls`, 개발자의 로그 생성 | 두 디렉터리는 `2770 agent-admin:agent-core`, 키 파일은 `0640`. 개발자 접근 성공, 테스터는 두 디렉터리에서 거절됐다. |
| 새 셸 환경 | `sudo -iu agent-admin env`에서 `AGENT_` 항목 확인 | `AGENT_HOME=/home/agent-admin/agent-app`, `AGENT_PORT=15034`. 업로드·키 디렉터리와 로그 디렉터리 모두 절대 경로. |
| 일반 계정 실행과 리슨 | `ps -u agent-admin`, `ss -lntp sport = :15034`, 앱 표준 출력 | 5/5 OK, `Agent READY`, 같은 사용자로 실행된 런처·워커 2개와 `0.0.0.0:15034`를 확인했다. |
| 되돌리기 | `ufw status numbered`, `getfacl`, 테스터의 `touch` | 허용 규칙을 제거했다가 재등록했다. ACL 제거 후 성공했던 테스터의 생성 요청은 재적용 후 거절됐다. |

UFW를 선택한 이유는 이 실습 정책을 기본 차단과 두 TCP 허용 규칙으로 표현하고 일반 계정에 상태 조회 한 동작만 위임할 수 있기 때문이다. 포트를 바꾼 뒤에도 인증은 계속 필요하다. 원격 root 로그인을 막으면 관리 작업을 일반 사용자로 시작해 필요한 명령에서만 승격할 수 있다. [OpenSSH 설정 설명](https://man.openbsd.org/sshd_config.5)

`agent-dev`와 `agent-test`는 같은 공용 그룹을 쓰므로 그룹 비트 하나로 양쪽의 쓰기를 다르게 설정할 수 없다. 테스터의 이름 있는 ACL은 디렉터리에서 `r-x`를 주고, 기본 ACL은 새 일반 파일에도 쓰기 제한을 넘겨 준다. 기존 파일에는 그 파일의 ACL이 계속 적용된다. [Linux acl(5)](https://man7.org/linux/man-pages/man5/acl.5.html)

`AGENT_KEY_PATH`는 키 파일이 들어 있는 디렉터리다. 절대 경로를 쓰면 로그인 셸과 cron의 시작 위치가 달라도 같은 자료를 연다. 시험 값도 로그와 Git 이력에 복제하면 회수가 어렵다. 경로·모드 및 앱의 파일 검증 성공만 기록했다.

## 부팅과 실제 리슨

```text
$ sudo install -m 0755 /tmp/mission-kit/agent-app-linux-x86 "$H/agent-app-linux-x86"; sudo install -m 0755 /tmp/mission-kit/agent-app-leak "$H/agent-app-leak"; uname -m; sha256sum "$H/agent-app-linux-x86" "$H/agent-app-leak"
x86_64
cdbae8c066e734916b7cd25dc9e651818acf63b2e6817125ede5e85a4de0ff5a  /home/agent-admin/agent-app/agent-app-linux-x86
1b9da209c08133fb672cc83c5d635a18f9e3380d249f10824f9f83076962d44d  /home/agent-admin/agent-app/agent-app-leak
[exit 0]

$ sudo -u agent-admin cat /var/log/agent-app/normal-boot.out
>>> Starting Agent Boot Sequence...
[1/5] Checking User Account               [OK]
   ... Running as service user 'agent-admin' (uid=1003)
[2/5] Verifying Environment Variables     [OK]
   ... All required Envs correct
[3/5] Checking Required Files             [OK]
   ... Verified 'secret.key' with correct key string.
[4/5] Checking Port Availability          [OK]
   ... Port 15034 is available.
[5/5] Verifying Log Permission            [OK]
   ... Log directory is writable: /var/log/agent-app
------------------------------------------------------------
All Boot Checks Passed!
Agent READY
2026-12-17 12:47:39,679 [INFO] [SafetyGuard] Process priority lowered (nice=10).
2026-12-17 12:47:39,684 [INFO] Agent listening at port 15034
2026-12-17 12:47:39,685 [INFO] === Agent Worker Started ===
2026-12-17 12:47:39,686 [INFO]    > Cycle: 0 -> 256MB/Lv10 -> 0
2026-12-17 12:47:39,687 [INFO] --- Step Info: Mode=UP, CPU Lv=1, Mem=0MB ---
2026-12-17 12:47:39,756 [INFO] [Memory] Increasing... (+25 MB) Total: 25 MB
2026-12-17 12:47:39,759 [INFO] [CPU] Occupy core for 1s (Level 1)
[exit 0]

$ ps -u agent-admin -o user:14,pid,ppid,comm,args | awk "NR==1 || \$4 ~ /^agent-app/"; sudo ss -H -lntp sport = :15034
USER             PID  PPID COMMAND         COMMAND
agent-admin     1006  1002 agent-app-linux /home/agent-admin/agent-app/agent-app-linux-x86
agent-admin     1008  1006 agent-app-linux /home/agent-admin/agent-app/agent-app-linux-x86
LISTEN 0      1      0.0.0.0:15034 0.0.0.0:* users:(("agent-app-linux",pid=1008,fd=4))
[exit 0]
```

## 권한 검증 중 발견한 점

첫 조회에서는 공용 디렉터리에 진입할 권한이 없는 운영 계정으로 하위 파일의 ACL을 읽어 거절됐다. 같은 파일을 개발자 계정으로 다시 읽어 기본 ACL의 상속을 확인했다. 초기 VM은 호스트 이름이 로컬 주소에 등록되지 않아 일부 `sudo` 호출에 이름 확인 경고도 출력했다. 게스트의 로컬 이름을 등록한 뒤 검사를 계속했고, 원문에는 당시 경고가 남아 있다. [초기 출력](../evidence/setup.txt) · [재검증과 복구 출력](../evidence/verification.txt)

<details>
<summary>SSH·방화벽·역할 설정 출력</summary>

```text
$ sudo ufw default deny incoming && sudo ufw default allow outgoing && sudo ufw allow 20022/tcp && sudo ufw allow 15034/tcp && sudo ufw --force enable && sudo ufw status verbose
Default incoming policy changed to 'deny'
(be sure to update your rules accordingly)
Default outgoing policy changed to 'allow'
(be sure to update your rules accordingly)
Rules updated
Rules updated (v6)
Rules updated
Rules updated (v6)
Firewall is active and enabled on system startup
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)
New profiles: skip

To                         Action      From
--                         ------      ----
20022/tcp                  ALLOW IN    Anywhere
15034/tcp                  ALLOW IN    Anywhere
20022/tcp (v6)             ALLOW IN    Anywhere (v6)
15034/tcp (v6)             ALLOW IN    Anywhere (v6)

[exit 0]
```

```text
$ printf "Port 20022\nPermitRootLogin no\n" | sudo tee /etc/ssh/sshd_config.d/20-station-lab.conf && sudo /usr/sbin/sshd -t && sudo kill -HUP "$(cat /run/sshd.pid)"
Port 20022
PermitRootLogin no
[exit 0]

$ sudo /usr/sbin/sshd -T | grep -E "^(port|permitrootlogin) "; sudo ss -H -lntp sport = :20022
port 20022
permitrootlogin no
LISTEN 0      128    0.0.0.0:20022 0.0.0.0:* users:(("sshd",pid=382,fd=6))
LISTEN 0      128       [::]:20022    [::]:* users:(("sshd",pid=382,fd=7))
[exit 0]
```

```text
$ sudo groupadd agent-common && sudo groupadd agent-core && sudo useradd -m -U -s /bin/bash -G agent-common,agent-core agent-admin && sudo useradd -m -U -s /bin/bash -G agent-common,agent-core agent-dev && sudo useradd -m -U -s /bin/bash -G agent-common agent-test
[exit 0]

$ id agent-admin; id agent-dev; id agent-test; id labops
uid=1003(agent-admin) gid=1006(agent-admin) groups=1006(agent-admin),1004(agent-common),1005(agent-core)
uid=1004(agent-dev) gid=1007(agent-dev) groups=1007(agent-dev),1004(agent-common),1005(agent-core)
uid=1005(agent-test) gid=1008(agent-test) groups=1008(agent-test),1004(agent-common)
uid=1000(labops) gid=1000(labops) groups=1000(labops)
[exit 0]

$ echo "agent-admin ALL=(root) NOPASSWD: /usr/sbin/ufw status" | sudo tee /etc/sudoers.d/agent-firewall && sudo chmod 0440 /etc/sudoers.d/agent-firewall && sudo visudo -cf /etc/sudoers && sudo -u agent-admin sudo -n /usr/sbin/ufw status
agent-admin ALL=(root) NOPASSWD: /usr/sbin/ufw status
/etc/sudoers: parsed OK
/etc/sudoers.d/README: parsed OK
/etc/sudoers.d/agent-firewall: parsed OK
/etc/sudoers.d/labops: parsed OK
Status: active

To                         Action      From
--                         ------      ----
20022/tcp                  ALLOW       Anywhere
15034/tcp                  ALLOW       Anywhere
20022/tcp (v6)             ALLOW       Anywhere (v6)
15034/tcp (v6)             ALLOW       Anywhere (v6)

[exit 0]

$ sudo -u agent-admin sudo -n /usr/sbin/ufw status verbose
sudo: a password is required
[exit 1]
```

</details>

<details>
<summary>기본 ACL 상속과 키·로그 경계</summary>

```text
$ sudo -u agent-dev sh -c "echo public-fixture > $U/team-note" && sudo -u agent-test cat "$U/team-note" && sudo -u agent-dev getfacl -p "$U/team-note"
public-fixture
# file: /home/agent-admin/agent-app/upload_files/team-note
# owner: agent-dev
# group: agent-common
user::rw-
user:agent-test:r-x	#effective:r--
group::rwx	#effective:rw-
mask::rw-
other::---

[exit 0]

$ sudo -u agent-test touch "$U/test-write"
touch: cannot touch '/home/agent-admin/agent-app/upload_files/test-write': Permission denied
[exit 1]

$ sudo -u agent-test sh -c "echo denied >> $U/team-note"
sh: 1: cannot create /home/agent-admin/agent-app/upload_files/team-note: Permission denied
[exit 2]

$ sudo -u agent-test ls "$K"
ls: cannot open directory '/home/agent-admin/agent-app/api_keys': Permission denied
[exit 2]

$ sudo -u agent-test ls "$L"
ls: cannot open directory '/var/log/agent-app': Permission denied
[exit 2]
```

```text
$ sudo install -m 0644 /tmp/mission-kit/agent-env.sh /etc/profile.d/agent-env.sh && sudo -iu agent-admin env | grep "^AGENT_" | sort
AGENT_HOME=/home/agent-admin/agent-app
AGENT_KEY_PATH=/home/agent-admin/agent-app/api_keys
AGENT_LOG_DIR=/var/log/agent-app
AGENT_PORT=15034
AGENT_UPLOAD_DIR=/home/agent-admin/agent-app/upload_files
[exit 0]

$ sudo install -o agent-admin -g agent-core -m 0640 /tmp/mission-kit/fixture-value "$K/secret.key" && sudo stat -c "%a %U:%G %n" "$U" "$K" "$K/secret.key" "$L"
2770 agent-admin:agent-common /home/agent-admin/agent-app/upload_files
2770 agent-admin:agent-core /home/agent-admin/agent-app/api_keys
640 agent-admin:agent-core /home/agent-admin/agent-app/api_keys/secret.key
2770 agent-admin:agent-core /var/log/agent-app
[exit 0]

$ sudo -u agent-dev test -r "$K/secret.key" && echo "core read OK"; sudo -u agent-dev touch "$L/dev-check"
core read OK
[exit 0]

$ sudo -u agent-test head -c 0 "$K/secret.key"
head: cannot open '/home/agent-admin/agent-app/api_keys/secret.key' for reading: Permission denied
[exit 1]
```

</details>

<details>
<summary>되돌리기 전후 명령과 결과</summary>

```text
$ sudo ufw --force delete allow 20022/tcp && sudo ufw --force delete allow 15034/tcp && sudo ufw status numbered
Rule deleted
Rule deleted (v6)
Rule deleted
Rule deleted (v6)
Status: active
[exit 0]

$ sudo ufw allow 20022/tcp && sudo ufw allow 15034/tcp && sudo ufw status numbered
Rule added
Rule added (v6)
Rule added
Rule added (v6)
Status: active

     To                         Action      From
     --                         ------      ----
[ 1] 20022/tcp                  ALLOW IN    Anywhere
[ 2] 15034/tcp                  ALLOW IN    Anywhere
[ 3] 20022/tcp (v6)             ALLOW IN    Anywhere (v6)
[ 4] 15034/tcp (v6)             ALLOW IN    Anywhere (v6)

[exit 0]

$ sudo setfacl -x u:agent-test,d:u:agent-test "$U" && getfacl -p "$U" && sudo -u agent-test touch "$U/rollback-check"
# file: /home/agent-admin/agent-app/upload_files
# owner: agent-admin
# group: agent-common
# flags: -s-
user::rwx
group::rwx
mask::rwx
other::---
default:user::rwx
default:group::rwx
default:mask::rwx
default:other::---

[exit 0]

$ sudo setfacl -m u:agent-test:rx,d:u:agent-test:rx "$U" && getfacl -p "$U"
# file: /home/agent-admin/agent-app/upload_files
# owner: agent-admin
# group: agent-common
# flags: -s-
user::rwx
user:agent-test:r-x
group::rwx
mask::rwx
other::---
default:user::rwx
default:user:agent-test:r-x
default:group::rwx
default:mask::rwx
default:other::---

[exit 0]

$ sudo -u agent-test touch "$U/after-restore"
touch: cannot touch '/home/agent-admin/agent-app/upload_files/after-restore': Permission denied
[exit 1]
```

</details>
