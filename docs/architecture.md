# 시스템 아키텍처

2026-09-22 업로드 시점의 소스와 `stier_bringup/launch/full_vehicle.launch` 기준입니다.
상세 동작의 기준은 각 패키지 소스와 설정 파일입니다.

## 실행 구성과 소유권

`run.sh → stier_bringup/full_vehicle.launch`가 세 실행 그룹을 연결합니다.

1. `sensor_bringup/sensors.launch`: 물리 센서와 Arduino 직렬 포트를 소유합니다.
2. `mando_localization/bringup.launch`: IMU·엔코더·GPS 융합, 출력 승인, TF와 RDDF 위치 추적을 담당합니다. 통합 실행에서는 내부 물리 드라이버를 끕니다.
3. `state_manager/mission.launch`: Route Provider, State Manager, Object Detection, Path Planner, Traffic Light, Selector와 Control을 연결합니다.

```mermaid
flowchart TB
    subgraph INPUT[입력]
        GPS[GPS / IMU / Encoder]
        CAM[USB Camera]
        LIDAR[2D LiDAR]
        RDDF[RDDF CSV]
    end
    GPS --> LOC[Localization: 위치 / TF / RDDF 매치]
    CAM --> TL[Traffic Light: 신호 / DOWN·X]
    LIDAR --> OD[Object Detection: ROI / DBSCAN]
    LOC --> OD
    RDDF --> RP[RDDF Route Provider]
    RP -->|/route/map| SM[State Manager: Mission FSM]
    LOC -->|odometry / valid / rddf/current| SM
    TL -->|traffic_signal / lane_signals| SM
    OD -->|/dbscan_clusters| SM
    SM -->|/mission/rddf_successor| LOC
    SM -->|/mission/state + /path/rddf| OFFSET[RDDF Offset Planner: 기본]
    OD --> OFFSET
    OFFSET -->|/path/local| SEL[Selector]
    SM -->|/path/rddf + /mission/state| SEL
    SEL -->|/path/selector_status| SM
    SEL -->|/path/final| CTRL[Control: Pure Pursuit 기본]
    LOC --> CTRL
    SM -->|/mission/state| CTRL
    ESTOP[/vehicle/emergency_stop] --> CTRL
    CTRL -->|/erp42_serial/drive| CAR[Arduino / T870]
    CAR -->|/erp42_serial/feedback| CTRL
```

Localization이 현재 RDDF를 확정합니다. State Manager는 해당 구간의 진행거리로 경로를
잘라 내고 미션에 필요한 다음 분기를 요청합니다. 실제 RDDF 전환 위치와 연결 판정은
Localization이 담당합니다. Route Provider는 RDDF 파일을 ROS 메시지로 제공하는 역할입니다.

Selector는 경로를 생성하지 않습니다. 요청된 모드·`decision_id`·`route_name`·`direction`과
경로 시각·형상을 검증합니다. Control의 경로 입력은 Selector의 `/path/final`이며,
State Manager에서 Control로 직접 전달하는 메시지는 속도·방향·정지 조건입니다.
별도 차량 Safety Gate 노드 없이 Control이 최종 차량 명령을 발행합니다.

## 주요 토픽 계약

| 토픽 | 타입 | 발행 → 소비 |
|---|---|---|
| `/molit/localization/odometry` | `nav_msgs/Odometry` | Localization → 미션·인지·제어 |
| `/molit/localization/valid` | `std_msgs/Bool` | Localization → State Manager |
| `/molit/localization/rddf/current` | `mando_localization/RddfMatch` | Localization → State Manager |
| `/route/map` | `planning_interfaces/RouteMap` | Route Provider → State Manager, 대체 Frenet 계획기 |
| `/dbscan_clusters` | `visualization_msgs/MarkerArray` | Object Detection → State Manager·Path Planner |
| `/perception/traffic_signal` | `planning_interfaces/SignalObservation` | Traffic Light → State Manager |
| `/perception/lane_signals` | `planning_interfaces/LaneSignals` | Traffic Light → State Manager |
| `/mission/state` | `planning_interfaces/MissionState` | State Manager → Planner·Selector·Control·Traffic Light |
| `/mission/rddf_successor` | `std_msgs/String` | State Manager → Localization |
| `/path/rddf` | `planning_interfaces/PlannedPath` | State Manager → Selector·기본 오프셋 계획기 |
| `/path/rddf_prefetch` | `planning_interfaces/PlannedPath` | State Manager → Selector |
| `/path/rddf_prefetch_status` | `planning_interfaces/PathStatus` | Selector → State Manager |
| `/path/local` | `planning_interfaces/PlannedPath` | Planner → Selector |
| `/path/selector_status` | `planning_interfaces/PathStatus` | Selector → State Manager |
| `/path/final` | `nav_msgs/Path` | Selector → Control |
| `/erp42_serial/drive` | `erp42_msgs/DriveCmd` | Control → Arduino |
| `/erp42_serial/feedback` | `erp42_msgs/SerialFeedBack` | Arduino → 위치 추정·Control |

메시지 정의는 `src/interfaces`에서 관리합니다. Localization 전용 RDDF 메시지는
`src/localization/msg`에 있습니다. `state_manager`가 `selector.core`를 공유하는 Python
의존성과 bringup의 실행 의존성을 제외하면 패키지 간 실행 데이터는 ROS 토픽으로 전달합니다.

## 경로 계획과 제어

| 구현 | 현재 선택 | 역할 |
|---|---|---|
| RDDF Offset Planner | 기본 `use_rddf_offset:=true` | 3번 LOCAL 구간에서 가장 가까운 장애물의 반대쪽으로 RDDF 이동 |
| Frenet C++ Planner | `use_rddf_offset:=false` | RDDF 기준 후보 생성, 차체 충돌·경계·곡률 검사 |
| Pure Pursuit | 기본 `lateral_controller:=pure_pursuit` | 최종 경로 횡방향 추종 |
| Stanley | `lateral_controller:=stanley` | 대체 횡방향 제어 |

기본 오프셋은 `rddf_offset.yaml` 기준 0.7 m이고 탐색 거리는 10 m입니다.
오프셋 노드는 `/mission/state`, `/path/rddf`, `/dbscan_clusters`를 사용합니다.
Frenet 노드의 입력은 `/route/map`, `/mission/state`, Odometry, DBSCAN이며
`/path_planner/status`도 발행합니다. 두 구현의 검사와 진단 기능은 같지 않습니다.

일반 구간과 주차 구간은 RDDF 모드, 3번 정적 장애물 구간은 LOCAL 모드입니다.
T자·평행주차는 기록된 RDDF를 사용하고, 설정된 거리에서 방향과 기어를 전환합니다.

## 구간별 미션

| 구간 | 주요 동작 |
|---|---|
| 1 | 경사로 정지구역 정차; 현재 `hill_hold_s=3.5` |
| 2, 4 | 직진 신호와 정지선 판단 |
| 3 | RDDF 오프셋 기반 정적 장애물 회피 |
| 4 → 5, 6 | T자 주차 ROI 관측으로 분기 선택, 기록 경로 입·출차 |
| 7 | 좌회전 신호와 정지선 판단 |
| 8 | 설정된 dynamic 구간·거리 범위에서 DBSCAN 장애물 E-Stop 판단 |
| 9 → 10, 11 | 평행주차 ROI 관측으로 분기 선택, 경로별 기어 프로파일 적용 |
| 12 → 13 | DOWN/X 종료 표지로 분기 선택, 설정된 종료 연장거리 끝에서 정지 |

주차 관측 범위·연속 프레임 수·기본 분기·신호 판단·속도는
`state_manager/config/missions.json`이 기준입니다. 코드의 기본값보다 JSON 설정이 우선합니다.

## 좌표와 설정

`base_link`는 후륜축 중심이며 +x 전방, +y 왼쪽, +z 위쪽을 사용합니다.
`map`은 RDDF 원점에 맞춘 지역 좌표계이고 기본 동적 TF는 `map → odom → base_link`입니다.
센서 정적 TF의 활성 여부와 장착값은 `localization/config/tf_configuration.yaml`을 따릅니다.

공통 차체 치수는 `stier_bringup/config/vehicle.yaml`, 미션은 `missions.json`,
제어는 `t870_path_tracking.yaml`에서 관리합니다. 기본 주행 데이터는 `localization/rddf`가
소유합니다. `localization/test_data`는 대체 코스 선택에 필요한 데이터로 유지합니다.

## 문서 범위

패키지별 README는 해당 패키지의 상세 설명입니다. Localization의 HTML 탐색기와
설계 문서는 이전 개발 단계의 참고 자료이며, 전체 통합의 현재 기본 실행 구성은 이 문서와
실제 launch를 기준으로 합니다. 테스트 코드·시험 전용 launch·자동 검증 산출물은
업로드본에서 제외했으며 개발 워크스페이스에 보존되어 있습니다.

## Arduino 하위 제어기

하얀차 펌웨어는 [`BROON_T870_White_Car`](../src/sensor_drivers/arduino/firmware/BROON_T870_White_Car/README.md)에 있습니다.
PC 측 Control이 `/erp42_serial/drive`를 발행하면 `RosBridge.h`가 Uno 명령으로
변환하고, 하위 제어기가 구동 PWM·속도 PI·조향·엔코더를 처리합니다.
피드백은 `/erp42_serial/feedback`으로 전달됩니다. 펌웨어 빌드는 Catkin 빌드와 분리됩니다.
