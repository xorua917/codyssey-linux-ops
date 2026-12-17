# 같은 거부 문구에서 원인 찾기

먼저 `id`로 유효한 사용자·그룹을 확인한다. `namei -l`로 경로의 각 디렉터리에 탐색권이 있는지 확인한 뒤 `stat`로 마지막 대상의 종류·소유자·모드를 읽는다. 일반 모드 비트에서는 소유자, 일치하는 그룹, 기타 사용자 순으로 적용할 부류를 정한다. 소유자 비트에서 거부됐다고 다른 부류의 비트로 다시 시도하지 않는다.

| 실행한 동작 | 차단한 권한 | 최소 복구 | 재시도 |
|---|---|---|---|
| 파일 내용을 `cat` | 소유자 읽기 없음, `200` | 파일에 `chmod u+r` | 내용 출력, 종료 0 |
| `run.sh` 직접 실행 | 소유자 실행 없음, `600` | 파일에 `chmod u+x` | `labops` 출력, 종료 0 |
| `cd room` | 디렉터리 소유자 탐색 없음, `600` | 디렉터리에 `chmod u+x` | `pwd`로 진입 확인, 종료 0 |

### 읽기

```text
$ cd /srv/practice && printf "recovered note\n" > read.txt && chmod 200 read.txt && id && stat -c "%A %a %U:%G %n" read.txt
uid=1000(labops) gid=1000(labops) groups=1000(labops)
--w------- 200 labops:labops read.txt
[exit 0]

$ cat /srv/practice/read.txt
cat: /srv/practice/read.txt: Permission denied
[exit 1]

$ chmod u+r /srv/practice/read.txt && cat /srv/practice/read.txt
recovered note
[exit 0]
```

### 직접 실행

```text
$ cd /srv/practice && printf "#!/bin/sh\nwhoami\n" > run.sh && chmod 700 run.sh && ./run.sh && chmod u-x run.sh && stat -c "%A %a %U:%G %n" run.sh
labops
-rw------- 600 labops:labops run.sh
[exit 0]

$ /srv/practice/run.sh
bash: line 1: /srv/practice/run.sh: Permission denied
[exit 126]

$ chmod u+x /srv/practice/run.sh && /srv/practice/run.sh
labops
[exit 0]
```

### 디렉터리 진입

```text
$ cd /srv/practice && mkdir room && chmod 600 room && namei -l /srv/practice/room && stat -c "%a %n" room
f: /srv/practice/room
drwxr-xr-x root   root   /
drwxr-xr-x root   root   srv
drwxr-xr-x labops labops practice
drw------- labops labops room
600 room
[exit 0]

$ cd /srv/practice/room
bash: line 1: cd: /srv/practice/room: Permission denied
[exit 1]

$ chmod u+x /srv/practice/room && cd /srv/practice/room && pwd
/srv/practice/room
[exit 0]
```

실행 파일의 126은 셸이 경로에 있는 명령을 실행하지 못했다는 단서다. 다른 두 실패는 모두 1이어서 수행한 동작과 권한 비트를 같이 봐야 구분할 수 있다.
