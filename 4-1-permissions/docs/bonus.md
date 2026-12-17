# 세 계정의 접근 범위

각 계정으로 `ls -1`, `touch`, `cd ... && pwd`를 독립적으로 실행했다. 다음 표의 오류는 해당 계정에서 나온 원문이다.

| 계정 | 디렉터리 | 목록 읽기 | 파일 만들기 | 진입 |
|---|---|---|---|---|
| labops | `/srv/practice` | 됨 | 됨 | 됨 |
| labops | `/srv/practice/shared` | `ls: cannot open directory '/srv/practice/shared': Permission denied` | `touch: cannot touch '/srv/practice/shared/probe-labops': Permission denied` | `bash: line 1: cd: /srv/practice/shared: Permission denied` |
| devuser | `/srv/practice` | 됨 | `touch: cannot touch '/srv/practice/probe-devuser': Permission denied` | 됨 |
| devuser | `/srv/practice/shared` | 됨 | 됨 | 됨 |
| guestuser | `/srv/practice` | 됨 | `touch: cannot touch '/srv/practice/probe-guestuser': Permission denied` | 됨 |
| guestuser | `/srv/practice/shared` | `ls: cannot open directory '/srv/practice/shared': Permission denied` | `touch: cannot touch '/srv/practice/shared/probe-guestuser': Permission denied` | `bash: line 1: cd: /srv/practice/shared: Permission denied` |

`labops`는 `/srv/practice`의 소유자다. 하위 `shared`의 소유자는 root이고 그룹은 `devteam`이어서 이곳에서는 `labops`도 기타 사용자 비트 `---`를 적용받았다. [명령과 종료 코드](../evidence/session.txt)
