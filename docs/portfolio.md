# HL FMA 2026 1/5 · 시스템 요구사항 분석과 미션 통합

> **이수현 | 요구사항 분석·코드 검증 및 수정·LiDAR 인지·미션별 경로 선택**
>
> 대회 과제를 RDDF 구간별 행동으로 나누고, 필요한 센서와 제어 출력을 연결해 1차 시도 완주에 기여했습니다.

## 1. 문제와 목표

대회 차량은 경사로, 신호 교차로, S자 정적 장애물, T자·평행주차, 동적 장애물, 종료 분기를 하나의 시스템으로 수행해야 했습니다. 같은 LiDAR 데이터라도 S자 구간에서는 회피 경로를, 주차 구간에서는 빈 공간을, 직선 동적 장애물 구간에서는 정지 여부를 판단해야 했습니다.

완주가 큰 배점을 차지한다는 대회 목표를 기준으로, **각 구간에서 무엇을 감지하고 어떤 조건에서 움직이거나 멈출지**를 명시했습니다. 반복 검증을 통해 불필요한 중단 조건은 조정하고, 인식 실패 시 계속 대기하는 문제에는 미션별 대체 동작을 설계했습니다.

## 2. 개인 기여와 협업 범위

| 구분 | 역할 |
|---|---|
| 직접 담당 | 시스템 요구사항 분석, State Manager 중심 구간별 미션·센서 구조 설계, 코드 검증·수정 |
| 직접 개발·고안 | LiDAR Object Detector, RDDF 오프셋 기반 S자 회피, 주차 후보 ROI 점유 판단, 동적 장애물 E-Stop 연계 |
| 팀원과 협업 | 이전 ADC 범위 초과·조향 기어 고장 경험을 전달해 Arduino 보호 설계 요청, 차량별 값 조정과 실차 안정화 |
| 직접 개발하지 않은 부분 | 신호등 인식 모델. Arduino 펌웨어 전체는 팀원 구현과 협업한 영역 |
| 성과 구분 | 팀의 완주·성적과 개인 담당 기능을 구분. 저장소 전체를 개인 단독 구현으로 표현하지 않음 |

기존 차량 제작 기록에는 배선·임베디드·하드웨어 구성 참여도 포함되어 있습니다. 이 포트폴리오의 중심은 이번에 구체적으로 정리한 요구사항 분석, 미션 설계와 통합 검증입니다.

## 3. RDDF를 기준으로 미션을 분리한 구조

RDDF는 미리 기록한 주행 기준경로입니다. Localization이 현재 RDDF와 진행 위치를 제공하면 State Manager는 해당 구간의 정책에 따라 경로 모드, 분기, 주행 방향, 속도와 정지 요청을 결정합니다. 총 13개 논리 구간과 좌우·주차 분기를 포함한 19개 RDDF 경로를 연결합니다.

```mermaid
flowchart LR
    L["Localization: 현재 RDDF와 위치"] --> S["State Manager: 구간별 미션"]
    D["LiDAR: ROI와 군집"] --> S
    C["Camera: 신호·종료 표지"] --> S
    D --> P["S자 RDDF 오프셋 경로"]
    S --> P
    S --> X["Selector: RDDF 또는 로컬 경로"]
    P --> X
    X --> T["경로 추종 제어"]
    S --> T
    T --> A["Arduino: 구동·조향·경사로 유지"]
```

| 구간 | 필요한 정보 | 판단과 출력 |
|---|---|---|
| 1 | RDDF 진행 위치, 차량 상태 | 경사로 정차 위치 접근 → 유지 명령 → 재출발 |
| 2·4·7 | 정지선 위치, 신호 관측 | 신호 대기·출발. 4구간에서는 T자 주차 후보도 관측 |
| 3 | RDDF, LiDAR 군집 | S자 정적 장애물의 반대편 오프셋 경로 요청 |
| 5·6 | 선택된 T자 주차 RDDF, 차량 속도 | 후진 진입·정차·전진 출차 |
| 8 | 동적 구간 진행 위치, 전방 LiDAR 군집 | 경로 점유 판단 및 E-Stop |
| 9·10·11 | 주차 후보 ROI, RDDF·차량 속도 | 평행주차 후보 선택 및 전·후진 구간 수행 |
| 12·13 | 종료 표지, 분기 진행 위치 | 종료 경로 선택, 실패 시 기본 분기 적용 |

코드 근거: [MissionEngine](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/state_manager/src/stier_state_manager/mission.py) · [MissionRuntime](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/state_manager/src/stier_state_manager/runtime.py) · [구간별 설정](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/state_manager/config/missions.json).
각 센서를 물리적으로 켜고 끄는 구조라는 뜻이 아니라, 구간에 맞는 인지 결과를 판단과 제어에 사용하는 구조입니다.

## 4. 경로 위의 물체에 집중하는 LiDAR 인지

### RDDF 반경 2m ROI

S자 구간에서는 직사각형 전방 ROI만으로 굽은 경로의 관심 영역을 표현하기 어렵습니다. 앞으로 주행할 RDDF의 점들을 중심으로 반경 2m 원형 ROI를 이어 구성하고, 그 안의 LiDAR 점만 장애물 군집화에 사용하도록 했습니다. 현재 설정의 경로 탐색 범위는 전방 30m·후방 2m이며, 2m는 전방 탐지 거리가 아니라 각 RDDF 점 주변의 반경입니다.

처리 흐름은 **LaserScan 좌표 변환 → 전방·차체 필터 → RDDF ROI → 다운샘플링 → DBSCAN → 군집 발행**입니다. 군집은 라바콘 등 물체의 공간적 점유를 나타내며, 학습 모델로 객체 종류나 이동 속도를 분류한 결과는 아닙니다.

코드 근거: [ROI 설정](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/object_detection/config/rddf_roi.yaml) · [LiDAR 인지 노드](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/object_detection/scripts/rddf_roi_detector_node).

### S자 구간의 가상 차선과 오프셋 회피

2025 한국로봇종합학술대회 공동저자 논문 *「Lidar ROI를 통한 장애물 인지판단 및 크루즈 모드 알고리즘 설계」*의 경로 기반 ROI·인접 차선 판단 아이디어를 참고했습니다. 이를 S자 기준경로의 좌우에 가상 차선을 만드는 방식으로 적용했습니다.

현재 구현은 군집 중심을 RDDF 선분에 투영해 전방의 장애물과 좌우 위치를 판단합니다. 장애물이 왼쪽이면 오른쪽, 오른쪽이면 왼쪽으로 경로를 옮기며, 장애물이 없으면 기준경로를 사용합니다. 현재 설정은 횡방향 오프셋 0.7m, 장애물 판단 통로 1.5m, 탐색 거리 10m입니다.

이는 여러 차선 후보를 비용함수로 최적화하는 방식이 아니라, 가장 앞선 장애물의 반대편으로 기준경로를 이동시키는 구현입니다. 별도 포함된 Frenet 계획기와 기본 실행되는 오프셋 노드를 구분합니다.

코드 근거: [nearest_obstacle_side / offset_path](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/path_planner/scripts/rddf_offset_planner_node.py) · [오프셋 설정](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/path_planner/config/rddf_offset.yaml).

논문에서의 이수현 역할은 공동저자이며, 현장 발표자는 이찬영으로 기록되어 있습니다. 논문 전체 알고리즘의 단독 개발 또는 직접 발표 실적으로 확장하지 않습니다.

## 5. 주차 후보 선택과 동적 장애물 정지

### T자·평행주차

주차할 RDDF의 진입 위치·방향을 기준으로 후보별 ROI를 만들고, 내부 LiDAR 군집 점 수로 막힌 쪽과 비어 있는 쪽을 구분했습니다. 한쪽은 점유되고 다른 쪽은 비어 있다는 관측이 반복되면 비어 있는 후보를 선택합니다.

현재 코드에서 T자 ROI는 후보 RDDF의 누적거리로 위치와 방향을 계산합니다. 평행주차는 같은 선택기를 재사용하되, 설정에 저장한 고정 map 좌표 ROI를 우선 사용합니다. 두 주차 모두 매 순간 RDDF에서 ROI를 재생성한다고 설명하지 않습니다.

현재 설정은 점유 5점 이상·빈 공간 2점 이하·동일 후보 5회 연속 관측입니다. T자 ROI는 2.4×0.6m, 평행주차는 2.8×0.8m입니다. 이후 선택된 RDDF와 전·후진 조건을 따라 미션을 수행합니다. 후보 선택 성공과 평행주차 출차 중 라바콘 접촉은 별개의 결과로 기록합니다.

코드 근거: [TParkingSelector](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/state_manager/src/stier_state_manager/t_parking.py) · [T자·평행주차 선택기 연결](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/state_manager/src/stier_state_manager/runtime.py) · [주차 ROI와 방향 전환 설정](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/state_manager/config/missions.json).

### 동적 장애물

직선 코스에 등장하는 장애물에 대응하기 위해 LiDAR 원점 기준 전방 직사각형 ROI를 적용하고, 군집 관측을 E-Stop 판단에 연결했습니다. 이동체 추적이나 속도 추정을 수행했다는 의미는 아닙니다.

- **대회 당시 회고:** 전방 3m. 사용자는 폭 0.65m를 좌우 각각의 반폭으로 기억한다고 보완했습니다.
- **현재 업로드본:** 인지 ROI 전방 4m·반폭 0.65m(전체 폭 1.30m).
- **별도의 미션 판단:** State Manager는 지정된 동적 구간에서 RDDF 전방 2m·반폭 0.65m와 군집의 겹침을 판단합니다. 인지 ROI와 정지 판단 범위는 같은 값이 아닙니다.
- **정지 유지:** 현재 설정은 E-Stop 4초 유지입니다. 코드에는 유지 완료 후 해제하는 로직이 있으므로, 장애물이 사라질 때까지 무조건 정지하는 방식으로 표현하지 않습니다.

코드 근거: [인지 ROI](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/object_detection/config/rddf_roi.yaml) · [_dynamic_obstacle 및 E-Stop 유지](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/state_manager/src/stier_state_manager/runtime.py) · [동적 미션 설정](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/state_manager/config/missions.json).
대회 당시 전체 설정 파일과 현재 업로드본이 동일한지는 주행 로그로 확정하지 않았습니다.

## 6. 조향 고장 경험을 반영한 Arduino 협업

이전 2026 국제 EV 대회에서 ADC 범위 초과와 조향 기어 고장을 경험했습니다. 이를 바탕으로 팀원에게 조향 한계와 구동 출력을 고려한 보호 설계를 요청했고, 차량에 맞게 설계값을 조정하며 안정화했습니다.

현재 펌웨어에는 다음이 구현되어 있습니다.

- 조향 명령 ADC 범위: 오른쪽 30·중앙 510·왼쪽 990.
- 조향 한계에 접근하면 PWM을 줄이고, 한계를 넘는 방향의 출력은 차단하며 복귀 방향은 제한된 PWM으로 허용.
- ADC 이상 샘플에서 출력 억제, 이상 상태의 지속시간과 정상 복귀 상태 확인.
- 목표 부근 정착·재구동 조건을 나눠 불필요한 조향 반전을 줄이는 처리.
- 현재 설정에서 조향 무진행·최대 연속 구동 시간 기반 fault는 0으로 비활성화. ADC·끝단 출력 가드가 함께 제거된 것은 아님.

마지막 항목은 현재 코드 상태를 설명합니다. 각 비활성화 항목의 개별 시험 이력이나 개선율까지 확보한 것은 아니므로, 특정 설정이 정량적으로 고장을 줄였다고 주장하지 않습니다.

코드 근거: [ControllerConfig](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/sensor_drivers/arduino/firmware/BROON_T870_White_Car/ControllerConfig.h) · [guardSteeringPwm / updateSteeringAdcGuard / stabilizeSteeringPwm](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/sensor_drivers/arduino/firmware/BROON_T870_White_Car/BroonT870Core.cpp).

### 경사로: 정지 명령과 실제 정지 유지의 차이

상위 제어기는 경사로 유지 시 **속도 0·전진 기어·brake 0·EStop 1**을 보냅니다. Arduino는 이 조합을 경사로 유지 요청으로 해석해 일반 출력 차단과 구분합니다. 엔코더가 뒤로 움직임을 검출하면 전진 PWM을 보정하고, 앞으로 움직이면 PWM을 0으로 낮춥니다.

현재 요청 PWM은 샘플 구간 엔코더 변화량 Δcount에 대해 다음과 같습니다.

- Δcount > 0: 요청 PWM = 0
- Δcount ≤ 0: 요청 PWM = min(200, 60 + 30 × (−Δcount))

엔코더 갱신 주기는 100ms입니다. 실제 모터 출력에는 이후 구동 출력 제한·램프·보호 조건도 적용됩니다. 여기서 EStop은 차량별 메시지 조합으로 경사로 유지 기능을 요청하는 데 사용되며, 모든 EStop 명령이 PWM 보정을 의미하는 것은 아닙니다.

코드 근거: [경사로 미션](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/state_manager/src/stier_state_manager/mission.py) · [경사로 차량 명령](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/control/src/node/control_node.cpp) · [hillHoldRequested와 PWM 보정](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/sensor_drivers/arduino/firmware/BROON_T870_White_Car/BROON_T870_White_Car.ino) · [유지 제어 상수](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/sensor_drivers/arduino/firmware/BROON_T870_White_Car/ControllerConfig.h).

## 7. 완주 목표와 미션별 fallback

| 문제 | 적용한 정책 | 현재 코드에서 확인한 범위 |
|---|---|---|
| 신호 인식 실패로 무기한 대기 | 신호 대기 20초 후 출발 | 정지선 대기 상태에서 타이머를 시작하고, 설정 시간이 지난 뒤 정차 조건을 만족하면 출발 허가 |
| 종료 분기 인식 실패 | 기본 종료 경로 사용 | 설정된 판단 위치까지 선택되지 않으면 기본값 right 적용 |
| 경사로 단순 정지 시 밀림 | E-Stop 기반 유지 요청과 PWM 보정 | 상위 미션부터 Arduino 엔코더 보정까지 연결 |

신호 인식 모델 자체는 직접 개발하지 않았습니다. 파인튜닝 미완료로 인식 안정화에 실패했고, 실제 신호 구간 통과 시 허용 신호였다는 참가자 경험을 모델 성능의 증거로 삼지 않습니다. 이러한 fallback은 경진대회 상황에 맞춘 판단이며, 일반 도로의 주행 정책으로 일반화하지 않습니다.

코드 근거: [_traffic / _finish_approach](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/state_manager/src/stier_state_manager/mission.py) · [20초 대기·기본 분기 설정](https://github.com/suhyeon-01004/HL-FMA2026/blob/05a8f6720515e4e0087934545e36a4941e84972d/src/state_manager/config/missions.json).

## 8. 대회 결과

| 항목 | 기록 |
|---|---|
| 1차 주행 | 10분 26초 완주 |
| 차선 접촉 | 2회. 총 감점에서 다른 항목을 제외하면 합계 2점 |
| 마지막 13구간 신호등·차량 인식 실패 | 1회, 10점 감점. 참가자가 설명한 항목명이며 공식 채점 명칭은 별도 확인 필요 |
| 평행주차 출차 | 라바콘 접촉, 10점 감점 |
| 시간 초과 | 기준 8분 대비 2분 26초 초과, 참가자 기록상 10점 감점 |
| 합계 | 195 − 32 = 163점 |
| 2차 주행 | 약 2–3m GPS 위치 오차 발생, 출발 실패 |

참가자는 1차에서 본인이 맡은 기능은 모두 정상 수행했다고 설명했습니다. 이는 팀 전체가 무감점으로 모든 미션을 성공했다는 의미와 구분합니다. 순위나 수상 여부는 전달받지 않아 기재하지 않습니다.

## 9. 검증 근거와 남은 한계

| 근거 | 확인 가능한 내용 | 확인하지 못한 내용 |
|---|---|---|
| 2026-09-22 참가자 설명 | 개인 담당, 설계 배경, 반복 검증 경험, 대회 결과 | 공식 채점표·로그에 의한 독립 확인 |
| 업로드 코드 05a8f67 | 미션 분기·ROI·오프셋·Arduino 보호 및 유지 동작 | 해당 소스·설정이 대회 당시 실행본과 완전히 동일한지 |
| 기존 노션 학회 기록 | 논문 주제, 경로 ROI·차선 선택 개념, 공동저자 구분 | 과거 논문의 모든 모듈에 대한 개인 구현 범위 |
| 기존 빌드 안내 | 등록 당시 ROS·Arduino 컴파일 검증 기록 | 이번 문서 정리에서의 재빌드·실차 재시험 |

- 2차 시도의 GPS 오차 원인은 로그로 분석하지 않았습니다. 안테나, RTK, 좌표변환 등의 특정 원인을 임의로 단정하지 않습니다.
- 평행주차 출차 접촉과 차선 접촉은 완주와 별개로 남은 주행 품질 문제입니다.
- 설정과 구현의 최신 근거는 위 고정 커밋의 코드입니다. 일부 패키지 README에는 개발 초기 미통합·미검증 설명이 남아 있어 대회 결과와 구분해 읽어야 합니다.
- 공식 채점표, 주행 영상, 당시 파라미터·rosbag이 확보되면 결과와 원인 분석을 보강할 수 있습니다.

## 10. 포트폴리오 소개 문장

2026 HL FMA 1/5 자율주행 경진대회에서 시스템 요구사항을 분석하고 State Manager를 중심으로 RDDF 구간별 미션·센서·차량 동작을 설계했습니다. LiDAR Object Detector와 경로 기반 ROI, RDDF 오프셋 회피, 주차 후보 선택 및 동적 장애물 정지 로직을 개발했습니다. 이전 조향 기어 고장 경험을 토대로 팀원에게 Arduino 보호 설계를 요청하고 차량별 설계값을 조정했으며, 인식 실패 시 대기하는 문제와 경사로 밀림에 대응하는 동작을 통합 검증했습니다. 팀은 1차 시도에서 10분 26초에 완주했고, 참가자 기록 기준 195점 중 32점 감점인 163점을 기록했습니다. 2차 시도는 GPS 위치 오차로 출발하지 못했습니다.

