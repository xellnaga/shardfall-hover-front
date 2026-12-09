# Shardfall: Hover Front (초벌)

> 부서진 얼음 위성에서 호버 전차를 몰며 싸우는 **차량 FPS + 실시간 전략** 로블록스 게임 프로토타입

![게임플레이 프리뷰](docs/gameplay_view.png)

두 진영 **Tide**와 **Ember**가 위성에 떨어진 보랏빛 샤드 결정을 두고 싸웁니다. 플레이어는 오픈 콕핏 호버 전차를 직접 몰고 전선에 나섭니다. 동시에 하베스터로 샤드를 캐고, 그 샤드로 드론과 포탑을 생산해 지휘합니다. 상대 진영의 본진인 **포지**를 먼저 파괴하는 쪽이 이깁니다.

![맵 프리뷰](docs/map_overview.png)

> 위 이미지는 `MapGen.lua`와 같은 알고리즘을 Python으로 옮겨 렌더한 **프리뷰**이며, 실제 Roblox 인게임 캡처가 아닙니다 (`tools/render_preview.py`). Roblox의 `math.noise`와 구현이 달라 세부 지형은 실제 맵과 다를 수 있습니다.

FPS와 RTS를 섞은 호버 전차전입니다. 플레이어가 직접 전차를 몰고 싸우면서 자원을 모으고 유닛을 생산합니다.
특정 게임의 **장르 구조만** 참고했고, 이름·세계관·유닛·외형은 모두 새로 만들었습니다.

## 세계관 (오리지널)
- 무대: 부서진 얼음 위성. 소금 평원, 현무암, 빙하 능선, 지열 균열(용암 틈)과 얼음 첨탑이 있습니다.
- 자원: 운석과 함께 떨어진 보랏빛 **샤드(Shard)** 결정.
- 진영: **Tide**(청록)와 **Ember**(주황). 각 진영 본진은 **포지(Forge)**입니다.

## 게임 구조
| 장르 요소 | 이 프로젝트에서 |
|---|---|
| 1인칭/3인칭 차량 전투 | 오픈 콕핏 호버 전차, 마우스 선회, A/D 스트레이프, 점프, 부스트 |
| 자원 수집 | 하베스터가 광맥을 자동 채굴, 격파 잔해(샤드 조각)는 호버로 직접 회수 |
| 기지 생산 | 키 1·2·3으로 하베스터, 드론, 포탑 생산 (팀 공용 샤드 소모) |
| 지휘 | C 키로 탑다운 지휘 모드에 들어가 클릭으로 드론 이동, Q 키로 집결 |
| 승리 조건 | 상대 포지 파괴 (15초 뒤 라운드 리셋) |

## 설치
**방법 A: Rojo (권장)**
1. Rojo 플러그인과 CLI를 설치합니다.
2. 이 폴더에서 `rojo serve`를 실행한 뒤 Studio에서 Connect를 누릅니다.

**방법 B: 수동 복사**
| 파일 | Studio 위치 | 종류 |
|---|---|---|
| `src/shared/Config.lua` | ReplicatedStorage › **Shared**(Folder) › Config | ModuleScript |
| `src/server/Main.server.lua` | ServerScriptService › Main | Script |
| `src/server/Modules/*.lua` | ServerScriptService › **Modules**(Folder) › (파일명) | ModuleScript |
| `src/client/HoverClient.client.lua` | StarterPlayer › StarterPlayerScripts › HoverClient | LocalScript |

빈 Baseplate로 시작합니다. 기존 Baseplate는 지우는 것이 좋습니다. 맵은 서버가 시작될 때 생성되므로 처음 몇 초간 로딩이 있습니다.

## 조작
- 이동: W/S 전후, A/D 스트레이프, 마우스로 선회와 조준
- 사격: 좌클릭 / 부스트: Shift / 점프: Space
- 생산: 1 하베스터, 2 드론, 3 포탑 (포탑은 내 전차 앞에 바로 설치)
- 지휘: C로 지휘 모드를 켜고 끄며, 지휘 모드에서 클릭한 곳으로 드론이 이동합니다. Q를 누르면 드론이 내 전차로 다시 모입니다.

## 구조
```
src/shared/Config.lua          밸런스 수치 전부
src/server/Main.server.lua     팀/기지/스폰/원격이벤트/승패
src/server/Modules/MapGen      복셀 지형 생성(대칭), 광맥/첨탑, 조명
src/server/Modules/Builders    파트 조립 플레이스홀더 모델
src/server/Modules/Combat      히트스캔 사격, 데미지, 격파 이벤트
src/server/Modules/UnitAI      하베스터/드론/포탑 AI
src/server/Modules/Economy     팀 샤드 자원
src/client/HoverClient         조종, 카메라, 입력, HUD
```

## 다음 단계 제안
1. 플레이스홀더 파트를 오리지널 메시 모델로 교체합니다 (`Builders.lua`만 수정하면 됩니다).
2. 하차 후 보병 전투와 빈 차량 탈취, 무기 슬롯(기관포, 유도탄, 지뢰)을 추가합니다.
3. 건물 배치 시스템(정제소, 방어탑)과 테크 트리를 만듭니다.
4. 모바일 입력(가상 스틱, 사격 버튼)을 추가합니다.
5. 사격 투사체화와 서버 측 랙 보정을 적용합니다.
6. 지열 균열 위에서 지속 피해를 받도록 하고, 미니맵을 추가합니다.

## IP 주의
- 게임 제목, 설명, 썸네일, 태그에 원작 게임 이름을 쓰지 마세요 ("~풍", "~ 리메이크" 같은 표현 포함).
- 원작의 진영명, 유닛명, 건물명, 로고, 사운드, UI 레이아웃, 맵 지형은 가져오지 마세요.
- 장르 메커니즘(차량 FPS + RTS 생산 구조) 자체는 일반적으로 보호 대상이 아니지만, 최종 공개 전에는 직접 확인하시길 권합니다. (법률 자문은 아닙니다.)
