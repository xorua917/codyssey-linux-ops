# 4-1 · 파일 삭제와 접근 권한

같은 일반 계정이 같은 이름의 `444` 파일을 두 번 삭제했다. 상위 디렉터리에서 쓰기 권한 하나를 바꾸자 첫 시도는 성공했고 두 번째는 `Permission denied`로 끝났다.

## 실행 방법

실습 VM에서 `whoami`와 `id`로 일반 계정을 확인한 뒤 점검표의 `USERS → UNLINK → GROUP → PROCESS` 순서를 따른다. 삭제 실험의 대상은 `/srv/practice/memo.txt`다.

## 검증

- [계정·권한 점검표와 rwx 대응표](docs/checklist.md)
- [읽기·실행·디렉터리 진입 실패와 복구](docs/failure-recovery.md)
- [명령·출력·종료 코드 전체 기록](evidence/session.txt)

## 보너스 · 세 계정의 접근 범위

<!-- G-001 -->
두 디렉터리에서 목록 읽기, 파일 생성, 진입 결과를 계정별로 정리했다. [6행 접근 범위 표](docs/bonus.md)
