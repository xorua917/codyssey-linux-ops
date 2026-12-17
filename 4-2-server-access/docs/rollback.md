# 변경 전 작성한 복구 절차

실습 VM의 직렬 콘솔을 확보하고 현재 SSH 세션을 열어 둔다. 콘솔은 게스트의 방화벽을 통과하지 않는다. 모든 명령의 대상은 이 VM이다.

1. `sudo cp -p /etc/ssh/sshd_config /etc/ssh/sshd_config.lab-before`로 원본을 보존하고, 새 설정 파일 `/etc/ssh/sshd_config.d/20-station-lab.conf`가 아직 없는지 확인한다.
2. UFW에 `20022/tcp`와 `15034/tcp`를 먼저 허용한 뒤 활성화한다. SSH 변경 전후 모두 `sudo /usr/sbin/sshd -t`로 문법을 검사한다. 새 세션에서 일반 계정 로그인과 실제 포트를 확인한 뒤 기존 세션을 닫는다.
3. SSH 복구가 필요하면 콘솔에서 기존 포트 `sudo ufw allow 22/tcp`를 먼저 열고 이번에 추가한 드롭인만 `sudo mv /etc/ssh/sshd_config.d/20-station-lab.conf /etc/ssh/20-station-lab.disabled`로 비활성화한다. 백업에서 설정을 복구한 뒤 문법 검사와 `sudo kill -HUP "$(cat /run/sshd.pid)"`를 실행한다. `ss`와 일반 계정의 새 연결로 확인한다.

| 대상 | 되돌릴 때 | 다시 적용할 때 |
|---|---|---|
| UFW 허용 두 건 | `sudo ufw --force delete allow 20022/tcp`, `sudo ufw --force delete allow 15034/tcp` | `sudo ufw allow 20022/tcp`, `sudo ufw allow 15034/tcp` |
| 테스터의 현재·기본 ACL | `sudo setfacl -x u:agent-test,d:u:agent-test "$AGENT_UPLOAD_DIR"` | `sudo setfacl -m u:agent-test:rx,d:u:agent-test:rx "$AGENT_UPLOAD_DIR"` |

규칙 복구 전후에는 `sudo ufw status numbered`, ACL 복구 전후에는 `getfacl -p "$AGENT_UPLOAD_DIR"`와 테스터의 새 파일 생성 결과를 확인한다. 기본 ACL 변경은 변경 이후 생성하는 파일에 적용된다.
