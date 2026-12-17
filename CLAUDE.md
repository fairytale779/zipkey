# 집사 육성 일지

기준 문서는 `GAME_SPEC.md`. 작업 전에 항상 해당 섹션을 확인할 것. 특히 §0 작업 규칙과 §13 마일스톤.

- 엔진: Godot 4.x (GDScript), 기준 해상도 **360×640** 세로 (§2의 180×320에서 사용자 요청으로 변경, OPEN_QUESTIONS #14), 화면에 꽉 차는 배율(fractional, OPEN_QUESTIONS #80).
- 수치·대사·아이템은 `data/*.json`에서 읽는다. 코드에 하드코딩 금지.
- `scripts/core/`는 씬·오토로드에 의존하지 않는 순수 로직. `class_name` 대신 `preload`로 참조한다.
- 문서에 없는 결정은 `docs/OPEN_QUESTIONS.md`에 기록하고 가장 단순한 방식으로 임시 구현.
- Godot 4.8 (winget 설치). PATH 별칭이 없어서 전체 경로로 실행:
  `$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe`
- 테스트 실행: `<godot> --headless --path . -s res://tests/run_tests.gd`
- 화면 캡처: `<godot> --path . --write-movie <dir>\frame.png --fixed-fps 10 --quit-after 5`
- M1 E2E (2단계 = 앱 재시작 확인, `user://e2e_save.json` 사용):
  `<godot> --path . res://tests/e2e/m1_flow.tscn -- --phase=create` 후 `-- --phase=resume`
- M2 E2E (1일차 완주 + 결산 수치 확인): `<godot> --path . res://tests/e2e/m2_flow.tscn`
- M3 E2E (14일 완주 + 엔딩, 스크린샷은 선택): `<godot> --path . res://tests/e2e/m3_flow.tscn -- --shots=<폴더>`
- 낮 탐험은 점프 플랫포머가 아니라 동네 지도 + 장소 터치 탐색 (`scripts/explore/`, `data/maps/ch1_town.json`, 길 찾기는 `scripts/core/town.gd`). 사용자가 점프 방식을 불편해해서 바꿈.
- 하루 루프 계산은 `scripts/core/day_run.gd` (난수는 rng 하나, 테스트에서 시드 고정). 화면: morning(대사 → 오늘의 의뢰 카드) → 미니게임 의뢰가 있으면 hunt/interview → explore(14일차 배달은 explore 안에서 → 바로 settlement) → evening → night → settlement → home. 14일차 결산 뒤 ending.
- 퀘스트(기획서 §11): 정의 `data/quests/ch1_main.json`(14일 의뢰표)·`pool.json`(랜덤 30개), NPC `data/npcs.json`, 로직 `scripts/core/quests.gd`(순수). DayRun 이 줍기·도착·말 걸기·저녁 슬롯·밤 케어·미니게임·선택을 이벤트로 넘김. 수첩 화면 `scripts/ui/notebook.gd`.
- 직업별 이야기: `data/jobs.json`(ready·story·quests·endings·overlay) → `DayData.load_all(job)` 이 파일을 바꿔 읽고 overlay 로 일부만 덮어씀(id 가 같은 것끼리). 취준생은 기본 파일, 웹툰 지망생은 `data/jobs/webtoonist/`. 새 직업은 폴더를 만들고 ready 를 켜면 `tests/test_jobs.gd` 가 빠진 것을 검사함. 해금은 `scripts/core/profile.gd`. 완주 확인: M3 E2E 에 `--job=webtoonist`. 웹 미리보기 주소 `?jobs=all`(직업 전부 열림, 저장 따로)
- 소리: 오토로드 `scripts/audio/sound.gd` (`Sound.play("id")`), 정의 `data/audio.json`(효과음·화면별 음악·날씨 소리·크기 단계), 파일 `audio/` ← `node tools/make_audio.mjs`. 버튼 소리는 모든 버튼에 자동, 다른 소리를 내는 버튼은 `Sound.mute_button(b)`. 새 화면은 scenes 에 음악을 적을 것. 설정 화면 `scripts/ui/settings.gd`, 로직 `scripts/core/settings.gd`. 소리 녹음 확인: `--write-movie x.png` 를 쓰면 옆에 wav 가 생김
- 집 꾸미기: 정의 `data/decor.json`(칸별 배치 좌표 포함), 로직 `scripts/core/decor.gd`(save["home"]), 방 = 빈 방 그림 `art/room/` + 아이템 그림 `art/decor/` 겹치기(`scripts/ui/room_view.gd`). 원본 `art/bg/src/room_*.webp`·`decor_<칸>.webp`(마젠타 배경 시트) → import_art.gd 가 잘라 줌. 프롬프트 `docs/ART_PROMPTS_HOME.md`. 화면 `scripts/ui/decorate.gd`. 홈 대사·가구 누르기 반응 `data/home.json`(furniture). E2E: `<godot> --path . res://tests/e2e/home_flow.tscn -- --shots=<폴더>`
- 아트는 `scripts/art/`의 코드 생성 플레이스홀더. 실제 아트로 바꿀 때 `render()` 시그니처만 유지.
- 동네 배경 그림(기획서 부록 A): 원본 `art/bg/src/*.webp` → `<godot> --headless --path . -s res://tools/import_art.gd` 로 `art/bg/*.png`(340x604) 생성. 장소의 `art`·`spots` 좌표는 `data/maps/ch1_town.json` (170x230 논리 좌표, 화면 2배).
- 웹 빌드(임시 확인용): `<godot> --headless --path . --export-release "Web" build/web/index.html` → `node tools/serve_web.mjs` → `cloudflared tunnel --url http://localhost:8060` (임시 주소, 끄면 사라짐). 템플릿은 `.export_templates/` (git 제외).
- 안드로이드 APK: `<godot> --headless --path . --export-release "Android" build/android/zipkey.apk`. 프리셋(`export_presets.cfg`)·SDK·템플릿은 `.export_templates/` 로 모두 git 제외. 지금은 시험용 debug 키로 서명하고 arm64 만 넣음. 새로 줄 때마다 프리셋 version/code 를 올릴 것. 아이콘은 `tools/make_icon.gd`. 폰 뒤로 가기 규칙은 config `goBack`
- UI는 대부분 코드로 조립 (`scripts/ui/ui_kit.gd`, `screen_base.gd`). 문자열은 `data/strings.json`.
- UI 톤·팔레트는 `scripts/ui/ui_theme.gd` 한 곳에서 관리 (밝은 일지 톤: 크림 종이, 잉크 외곽선, 노랑/민트 포인트). 새 화면도 이 테마를 쓸 것.
- 폰트는 `data/ui.json` (퓨전 픽셀). UI 코드에서 글자 크기는 `UiTheme.apply_text(ctrl, size)`로만 지정 (픽셀 폰트 정수 크기로 맞춰줌).

## 진행 상황
- [x] M0 프로젝트 세팅
- [x] M1 캐릭터 생성 + 저장
- [x] M2 하루 루프 1회 완주 (E2E 통과. 사람 손 플레이 확인 전)
- [x] M3 챕터 1 + 엔딩 (14일 E2E 통과. 낮 탐험은 사용자 요청으로 동네 터치 탐색, OPEN_QUESTIONS #28)
- [x] M4 일상 모드 + 하루 제한 (M4-1 일상 모드·하루 3판 제한 완료: `scripts/core/daily.gd`, `data/daily.json`, 잠든 화면 `scripts/ui/sleep.gd`. M4-2 날씨 4종 완료: 규칙은 `data/maps/ch1_town.json` weather, 효과 `scripts/explore/weather_fx.gd`. M4-3 랜덤 의뢰 30개·체인·희귀 완료: 조건·보상 종류는 `data/quests/pool.json` note, 확률은 config quests.rareChance, 검사 `tests/test_pool.gd`. M4-4 일상 요소 완료: 이벤트(주말·감기·대청소) `data/events.json`·`scripts/core/events.gd`, 집사 일기 `data/diary.json`·`scripts/core/diary.gd`, 보물 완성도는 수첩 보물 탭, 테스트 `tests/test_events.gd`. 사람 손 플레이 확인 전)
- [ ] M5 출시 준비 (소리·설정 화면 완료. 남은 것: 구글 로그인·클라우드 저장, 광고, 내부 테스트)
