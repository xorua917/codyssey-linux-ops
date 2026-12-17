# 계정과 권한 점검표

Debian 13 VM에서 `labops`로 시작했다. `sudo`는 계정·그룹 생성, 시스템 경로 준비, 다른 실행 계정 선택에 사용했다. 파일 삭제와 세 가지 실패 시험은 일반 계정 권한으로 실행했다.

| 항목 | 확인 명령어 | 결과 |
|---|---|---|
| 그룹과 계정 전환 | `id devuser`, `id guestuser`, `sudo -u devuser whoami`, `sudo -u guestuser whoami` | `devuser`의 추가 그룹에 `devteam`이 있고 `guestuser`는 자기 그룹에만 속했다. 두 번의 `whoami`는 각각 선택한 계정 이름을 출력했다. |
| 첫 번째 삭제 | `stat -c "%a %U %n" . memo.txt`, `rm -f memo.txt`, `test ! -e memo.txt` | 부모 `755 labops`, 파일 `444 labops`. 종료 0, `memo.txt absent`. |
| 두 번째 삭제 | 같은 이름·권한으로 재생성 → `chmod 555 .` → `rm -f /srv/practice/memo.txt` → `test -f` | 종료 1, `rm: cannot remove '/srv/practice/memo.txt': Permission denied`. 파일이 남았다. 부모를 `755`로 복구했다. |
| 공유 자료 | `stat -c "%a %U:%G %n" /srv/practice/shared`, 각 계정의 `cat`·`touch` | `2770 root:devteam`. 구성원은 쓰고 `team-note`를 읽었다. 비구성원은 읽기와 생성이 모두 거절됐다. 맨 앞의 2는 새 파일이 디렉터리의 그룹을 물려받게 한다. |
| 실행 주체 | `ps -o user:20,pid,comm -p 514,518`; 일반 계정에서 `kill 518` | `labops 514 sleep`, `root 518 sleep`. 일반 사용자의 root 프로세스 종료 요청은 `Operation not permitted`였다. 두 실습 프로세스는 각각 소유자 권한으로 정리했다. |

| 대상 | r (4) | w (2) | x (1) | 실측 모드 |
|---|---|---|---|---|
| 파일 | 내용 읽기 | 내용 쓰기 | 경로를 명령으로 직접 실행 | `444`는 세 부류 모두 읽기만 가능. `run.sh`는 소유자 `600 → 700`에서 실행 성공. |
| 디렉터리 | 항목 이름 열람 | 진입권과 함께 이름 추가·삭제·변경 | 디렉터리 진입, 이름을 알고 있는 하위 경로 탐색 | `555`는 모두 열람·탐색, 쓰기 없음. `755`는 소유자에게 쓰기 추가. |

`rm`은 부모 디렉터리에서 이름을 지운다. 두 번 모두 파일 내용의 쓰기 권한은 없었고, 부모의 탐색 권한은 있었다. 같은 소유자에게 부모 쓰기까지 허용한 첫 번째 경우에만 이름이 없어졌다. [Linux unlink(2)](https://man7.org/linux/man-pages/man2/unlink.2.html)

```text
$ cd /srv/practice && touch memo.txt && chmod 444 memo.txt && stat -c "%a %U %n" . memo.txt && rm -f memo.txt && test ! -e memo.txt && echo "memo.txt absent"
755 labops .
444 labops memo.txt
memo.txt absent
[exit 0]

$ cd /srv/practice && touch memo.txt && chmod 444 memo.txt && chmod 555 . && stat -c "%a %U %n" . memo.txt
555 labops .
444 labops memo.txt
[exit 0]

$ rm -f /srv/practice/memo.txt
rm: cannot remove '/srv/practice/memo.txt': Permission denied
[exit 1]

$ test -f /srv/practice/memo.txt && echo "memo.txt present"; chmod 755 /srv/practice && stat -c "%a %n" /srv/practice
memo.txt present
755 /srv/practice
[exit 0]
```

계정 생성 명령, 실제 그룹 번호 및 공유 디렉터리의 읽기·쓰기 출력은 전체 기록의 `USERS`, `GROUP`, `PROCESS`에 있다. [실행 기록](../evidence/session.txt)

<details>
<summary>계정 전환·공유 디렉터리·프로세스 확인</summary>

```text
$ sudo groupadd devteam && sudo useradd -m -U -s /bin/bash -G devteam devuser && sudo useradd -m -U -s /bin/bash guestuser
[exit 0]

$ id labops; id devuser; id guestuser; sudo -u devuser whoami; sudo -u guestuser whoami
uid=1000(labops) gid=1000(labops) groups=1000(labops)
uid=1001(devuser) gid=1002(devuser) groups=1002(devuser),1001(devteam)
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
devuser
guestuser
[exit 0]

$ sudo mkdir /srv/practice && sudo chown labops:labops /srv/practice && chmod 755 /srv/practice
[exit 0]
```

```text
$ sudo install -d -o root -g devteam -m 2770 /srv/practice/shared; stat -c "%A %a %U:%G %n" /srv/practice/shared
drwxrws--- 2770 root:devteam /srv/practice/shared
[exit 0]

$ sudo -u devuser sh -c "echo team-note > /srv/practice/shared/note.txt && cat /srv/practice/shared/note.txt"
team-note
[exit 0]

$ sudo -u guestuser cat /srv/practice/shared/note.txt
cat: /srv/practice/shared/note.txt: Permission denied
[exit 1]

$ sudo -u guestuser touch /srv/practice/shared/guest.txt
touch: cannot touch '/srv/practice/shared/guest.txt': Permission denied
[exit 1]

$ sudo -u devuser ls -l /srv/practice/shared
total 4
-rw-rw-r-- 1 devuser devteam 10 Dec 17 12:44 note.txt
[exit 0]
```

```text
$ ps -o user:20,pid,comm -p 514,518
USER                   PID COMMAND
labops                 514 sleep
root                   518 sleep
[exit 0]

$ kill 518
bash: line 1: kill: (518) - Operation not permitted
[exit 1]

$ kill 514 && sudo kill 518
[exit 0]
```

</details>
