# 외부 에셋

아래 에셋은 모두 [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/)로 제공됩니다. 상업적 사용, 수정, 게임 내 재배포가 가능하며 출처 표시는 의무가 아닙니다. 제작자와 원본 링크를 함께 기록합니다.

## Poly Haven

[공식 라이선스](https://polyhaven.com/license) · [원본 에셋 정보](https://api.polyhaven.com/assets)

| 원본 | 제작자 | 적용 위치와 가공 |
| --- | --- | --- |
| [Potted Plant 02](https://polyhaven.com/a/potted_plant_02) | Rico Cilliers | 공방 화분 |
| [Desk Lamp Arm 01](https://polyhaven.com/a/desk_lamp_arm_01) | Kuutti Siitonen, Yann Kervran | 연마 작업등 |
| [Wooden Stool 01](https://polyhaven.com/a/wooden_stool_01) | Kuutti Siitonen | 작업대 의자 |
| [Cardboard Box 01](https://polyhaven.com/a/cardboard_box_01) | Rahul Chaudhary | 포장 상자 |
| [Food Apple 01](https://polyhaven.com/a/food_apple_01) | Oliver Harries | 진열 및 절삭용 사과. 모델을 두 조각으로 분할하고 절단면 추가 |
| [Jug 01](https://polyhaven.com/a/jug_01) | Kuutti Siitonen | 물 주전자 |
| [Wall Clock](https://polyhaven.com/a/wall_clock) | PierreB3D | 공방 벽시계 |
| [Sofa 02](https://polyhaven.com/a/sofa_02) | Kirill Sannikov | 거실 소파 |
| [Modern Coffee Table 01](https://polyhaven.com/a/modern_coffee_table_01) | Amin | 이동 가능한 거실 탁자 |
| [Ceramic Vase 02](https://polyhaven.com/a/ceramic_vase_02) | James Ray Cock | 거실 꽃병 |
| [Vintage Electric Kettle](https://polyhaven.com/a/vintage_electric_kettle) | SV Garip | 주방 전기 주전자 |
| [Brass Pan 01](https://polyhaven.com/a/brass_pan_01) | Rico Cilliers | 주방 프라이팬 |
| [Wood Floor](https://polyhaven.com/a/wood_floor) | Dimitrios Savva | 바닥, `floor_*` |
| [Oak Veneer 02](https://polyhaven.com/a/oak_veneer_02) | Jenelle van Heerden | 가구와 칼 손잡이, `oak_*` |
| [White Plaster 02](https://polyhaven.com/a/white_plaster_02) | Rob Tuytel | 벽, `plaster_*` |
| [Brushed Concrete](https://polyhaven.com/a/brushed_concrete) | Dario Barresi, Dimitrios Savva | 숫돌 표면, `stone_*` |
| [Denim Fabric](https://polyhaven.com/a/denim_fabric) | Rob Tuytel | 작업 매트, 천, 밧줄, `cloth_*` |
| [Chinese Garden](https://polyhaven.com/a/chinese_garden) | Andreas Mischok | 창밖 풍경, 톤 매핑된 파노라마를 4096×2048로 축소 |

모델은 GLB로 묶고 텍스처를 512×512로 축소했습니다. 표면 재질은 목재 1024×1024, 기타 512×512로 조정하고 필요한 색상, 노멀, 거칠기 채널을 사용했습니다. 숫돌과 천의 색상 맵은 회색조로 변환해 게임에서 색을 적용합니다.

## ambientCG

[공식 라이선스](https://docs.ambientcg.com/license/) · [Metal 032](https://ambientcg.com/view?id=Metal032) · CC0 1.0

칼날, 받침대, 선반과 금속 부품에 사용합니다. 원본 1K JPG의 색상, OpenGL 노멀과 거칠기 맵을 512×512로 축소했습니다. 프로젝트 파일은 `assets/metal_*`입니다.

## Grab3D

손님 인체 모델과 보행 애니메이션은 Grab3D의 CC0 1.0 리깅 GLB입니다. 상업적 사용 및 재배포에 출처 표기 의무가 없습니다. 원본의 30만 삼각형을 약 4만 개로 줄이고 텍스처는 1024×1024로 축소했습니다. 게임에서 손에 의뢰품 가방을 추가했습니다.

- [Man in T-Shirt and Jeans](https://grab3d.com/models/characters/man-in-t-shirt/) — `assets/customer.glb`
- [Farmer Woman](https://grab3d.com/models/characters/farmer-woman/) — `assets/farmer.glb`

게임 효과음은 `effects.gd`에서 합성합니다. 한글 글꼴은 Windows에 설치된 맑은 고딕을 우선 사용합니다.
