# Knife Sharpening Simulator 개발 지침

- 게임을 변경할 때마다 아래 절차로 Windows 64비트 릴리스 빌드를 갱신하고 실행 검증까지 마친다. 프로젝트 루트에서 Godot 4.5.1 콘솔 실행 파일과 같은 버전의 Windows 릴리스 템플릿을 사용한다.
- 실행 중인 게임은 저장 후 종료한 상태에서 빌드한다. `export_presets.cfg`의 Windows Desktop 프리셋으로 PCK를 포함한 `build/Edge.exe`를 덮어쓴다. 버전별 실행 파일, 별도 PCK, 새 바로가기를 만들지 않는다. 프로젝트 폴더의 기존 `날의 결 - 테스트 플레이.lnk`는 이 파일을 인수 없이 가리킨다.
- 기존 저장 데이터와 `user://workshop.json` 경로를 유지한다. 자동 테스트와 실행 검증에 `-- test`를 사용해 소리를 끄고 실제 저장 파일을 보호한다.
- 명령 순서

```powershell
New-Item -ItemType Directory -Force build
godot --headless --path . --editor --import
Start-Process -FilePath (Get-Command godot).Source -ArgumentList '--path . --fixed-fps 60 --script tests/play.gd --quit-after 1500 -- test' -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput build/play.out -RedirectStandardError build/play.err
godot --headless --path . --export-release "Windows Desktop" build/Edge.exe
Start-Process -FilePath (Resolve-Path build/Edge.exe) -ArgumentList '--headless --log-file build/smoke.log --quit-after 120 -- test' -WindowStyle Hidden -Wait -PassThru
```

- 테스트 로그에 오류가 없고 마지막 검증까지 통과했는지 확인한다. 테스트는 무음으로 백그라운드에서 실행하고 컴퓨터 사용 도구를 쓰지 않는다. 실제 장면의 입력과 캡처를 확인하고 새 실행 파일의 종료 코드와 로그를 점검한다. 연마는 누른 상태로 이동하는 동안 접촉한 구역에만 가공을 적용한다.
- 완료한 작업마다 소스, 테스트 및 관련 문서를 커밋하고 `hoja2nd/Knife-sharpening-Simulator`의 `main`에 푸시한다. `build/`는 로컬 빌드 출력 폴더다.
