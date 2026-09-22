# HL-FMA2026 · HL FMA 1/5 자율주행 경진대회

**RDDF 기반 미션 설계 · LiDAR 인지 및 장애물 회피 · 시스템 통합 검증**

Team STIER의 ROS Noetic 기반 1/5 자율주행 차량 프로젝트입니다.
이수현은 대회 요구사항을 구간별 입력·판단·출력으로 구체화하고,
State Manager를 중심으로 인지·경로·제어 코드가 요구사항에 맞게 동작하도록 검증하고 수정했습니다.

> **1차 시도 완주: 10분 26초 · 195점 중 32점 감점 → 163점**
> 대회 결과는 참가자 기록 기준입니다. 2차 시도는 약 2–3m의 GPS 위치 오차가 발생해 출발에 실패했습니다.

[설계·코드 근거 상세](docs/portfolio.md) · [시스템 아키텍처](docs/architecture.md) · [Arduino 펌웨어](src/sensor_drivers/arduino/firmware/BROON_T870_White_Car/README.md)

## 나의 기여

| 구분 | 이수현의 역할 |
|---|---|
| 요구사항 분석·통합 검증 | RDDF별 미션, 필요한 센서, 전환 조건과 차량 동작을 정의하고 코드 검증·수정 |
| State Manager 중심 구조 | 구간별 인지 결과를 미션 판단, 경로 선택, 속도·방향·정지 명령에 연결 |
| LiDAR Object Detector | 경로 기반 ROI와 DBSCAN 군집화로 주행에 필요한 장애물을 추출하는 기능 개발 |
| S자 정적 장애물 회피 | RDDF 횡방향 오프셋으로 가상 차선을 만들고 장애물 반대편 경로를 선택하는 방식 고안·적용 |
| T자·평행주차 / 동적 장애물 | 주차 후보 ROI의 점유를 이용한 경로 선택, 동적 장애물 구간의 전방 군집 감지와 E-Stop 로직 개발 |
| 차량 안정화·협업 | 이전 조향 기어 고장 경험을 토대로 팀원에게 Arduino 보호 설계를 요청하고 차량별 설계값 조정·반복 검증 |

Arduino 펌웨어는 팀원 구현과 협업한 영역입니다. 신호등 인식 모델은 직접 개발하지 않았습니다.
이 저장소의 전체 Localization·제어·센서 드라이버를 개인 단독 구현 실적으로 주장하지 않습니다.

## 요구사항을 주행 동작으로 연결한 방법

| 상황 / 요구사항 | 설계와 구현 |
|---|---|
| 미션에 따라 필요한 센서와 동작이 달라짐 | 13개 논리 구간·19개 RDDF 경로에 미션 정책을 연결. 현재 RDDF는 Localization이 판정하고 State Manager가 해당 구간의 행동을 결정 |
| S자 구간에서 주행 경로 밖의 물체까지 인지 | 진행할 RDDF 점을 중심으로 반경 **2m**의 ROI를 이어 구성하고, 내부 LiDAR 점만 군집화 |
| S자 정적 장애물을 피해 주행 | 장애물의 RDDF 기준 좌우 위치를 계산해 반대편으로 횡방향 오프셋 적용. 현재 설정은 **±0.7m**, 장애물이 없으면 기준경로 사용 |
| 라바콘으로 막힌 주차 후보 구분 | T자·평행주차 후보 ROI의 LiDAR 군집 점 수를 비교하고, 반복 관측으로 비어 있는 후보 RDDF 선택 |
| 직선 동적 장애물 구간에서 정지 | 전방 직사각형 ROI의 군집을 미션 판단에 연결해 E-Stop 요청. 대회 당시 전방 **3m** 적용; 현재 업로드 설정과의 차이는 상세 문서에 구분 |
| 경사로 정차 시 차량이 뒤로 밀림 | 상위 제어기의 경사로 유지 명령과 Arduino 엔코더 기반 PWM 보정을 연결 |
| 인식 실패로 미션이 끝없이 대기 | 신호 대기 **20초** 후 출발, 종료 분기 인식 실패 시 기본 경로 선택 등 대회용 fallback 구성 |

2025 한국로봇종합학술대회 공동저자 논문인
*「Lidar ROI를 통한 장애물 인지판단 및 크루즈 모드 알고리즘 설계」*의
경로 기반 ROI·차선 선택 아이디어를 참고해 S자 구간의 가상 차선 회피에 적용했습니다.
현재 기본 실행은 RDDF 오프셋 방식이며, 저장소에 함께 있는 Frenet 계획기를 사용한 성과와 구분합니다.

## 대회 결과와 한계

| 시도 | 결과 | 세부 기록 |
|---|---|---|
| 1차 | **완주 · 10분 26초** | 차선 접촉 2회, 마지막 13구간 신호등·차량 인식 실패 10점, 평행주차 출차 중 라바콘 접촉 10점, 시간 초과 10점 감점 |
| 점수 | **163 / 195점** | 참가자 기록상 총 감점 32점. 위 세 항목 30점을 제외한 차선 접촉 합계는 2점으로 계산 |
| 2차 | 출발 실패 | 약 2–3m의 GPS 위치 오차 발생. 원인 진단 로그와 대회 당시 설정 파일은 별도 확보 필요 |

- **개인 담당 기능:** 참가자 설명에 따르면 1차 시도에서 담당 미션 로직은 정상 수행했습니다. 팀 전체 주행에는 위 감점이 발생했습니다.
- **신호등 인식:** 대회 환경에 맞춘 파인튜닝을 완료하지 못해 인식이 안정화되지 않았습니다. 실제 통과 시 허용 신호였다는 현장 경험을 인식 성능의 증거로 사용하지 않습니다.
- **반복 검증과 의사결정:** 완주를 중요한 목표로 두고 불필요하게 주행을 중단시키는 조건을 조정하는 한편, 필요한 보호 조건은 유지하거나 미션별 대체 동작을 마련했습니다.
- **적용 범위:** 20초 후 출발과 기본 종료 분기는 해당 경진대회를 위해 선택한 정책입니다. 일반 도로의 신호 준수나 보편적인 안전성을 입증하는 결과는 아닙니다.
- **근거 구분:** 개인 역할·대회 성적은 참가자 진술, 구현 동작은 업로드 코드 확인 기준입니다. 공식 채점표·주행 로그를 통한 독립 검증은 아직 하지 않았습니다.

## 기술 환경

ROS Noetic · Python / C++ · RDDF · LiDAR / DBSCAN · GPS / IMU / Encoder ·
Pure Pursuit · Arduino Uno / rosserial · BROON T870

아래 실행 안내와 패키지 문서는 팀 시스템 전체를 설명합니다.
개인 기여 및 코드와 대회 기록의 차이는 [포트폴리오 상세](docs/portfolio.md)를 기준으로 확인할 수 있습니다.

## 시스템 구조

```mermaid
flowchart LR
    MOTION[GPS / IMU / Encoder] --> LOC[Localization]
    CAMERA[Camera] --> TL[Traffic Light]
    LIDAR[LiDAR] --> OD[Object Detection]
    CSV[RDDF CSV] --> RP[Route Provider]
    LOC --> SM[State Manager]
    RP --> SM
    TL --> SM
    OD --> SM
    OD --> LP[Path Planner]
    SM -->|mission/state + path/rddf| LP
    SM -->|path/rddf| SEL[Selector]
    LP -->|path/local| SEL
    SM -->|mission/state| SEL
    SEL -->|path/final| CTRL[Control]
    SM -->|속도 / 방향 / 정지| CTRL
    LOC --> CTRL
    CTRL -->|erp42_serial/drive| CAR[Arduino / T870]
```

- **Localization**이 현재 RDDF 구간과 위치를 결정하고, **State Manager**가 미션·분기·목표 속도·방향을 결정합니다.
- **Path Planner**의 기본 실행은 3번 정적 장애물 구간의 RDDF 횡방향 오프셋 방식입니다. C++ Frenet 구현도 별도로 포함합니다.
- **Selector**가 요청과 일치하는 경로를 검증해 `/path/final`을 발행합니다.
- **Control**은 기본 Pure Pursuit로 경로를 추종하고 Arduino 명령을 직접 발행합니다.

## 저장소 구성

| 경로 | 역할 / 안내서 |
|---|---|
| `run.sh` | 전체 실차 실행 진입점 |
| [`src/stier_bringup`](src/stier_bringup/README.md) | 센서·위치 추정·인지·미션·제어 통합 launch |
| [`src/sensor_drivers`](src/sensor_drivers/README.md) | LiDAR, USB Camera, u-blox GPS/NTRIP, Xsens IMU, Arduino |
| [`src/sensor_drivers/arduino/firmware`](src/sensor_drivers/arduino/firmware/BROON_T870_White_Car/README.md) | 하얀차 Arduino Uno 펌웨어·배선·빌드 안내 |
| [`src/interfaces`](src/interfaces/README.md) | 센서·인지·미션·경로·차량 통신 메시지 |
| [`src/localization`](src/localization/README.md) | ROS 패키지명 `mando_localization`; 센서 융합, TF, RDDF 초기화·추적 |
| [`src/object_detection`](src/object_detection/README.md) | RDDF ROI와 DBSCAN 장애물 군집 |
| [`src/traffic_light`](src/traffic_light/README.md) | YOLO 신호등·종료 분기 표지 인식 |
| [`src/state_manager`](src/state_manager/README.md) | 구간별 Mission FSM, 주차 분기, 신호·정지 판단 |
| [`src/path_planner`](src/path_planner/README.md) | 기본 RDDF 오프셋 노드와 대체 Frenet C++ 코어 |
| [`src/selector`](src/selector/README.md) | 경로 요청·시각·형상 검증과 최종 경로 선택 |
| [`src/control`](src/control/README.md) | Pure Pursuit / Stanley, 속도·기어·조향 명령 변환 |
| [`docs/architecture.md`](docs/architecture.md) | 실행 구성, 토픽 계약, 패키지 책임 |

## 설치 및 빌드

Ubuntu 20.04 / ROS Noetic / Python 3 / C++14 기준입니다.
ROS Noetic 설치와 `/opt/ros/noetic/setup.bash` 구성을 먼저 완료합니다.

```bash
git clone https://github.com/suhyeon-01004/HL-FMA2026.git
cd HL-FMA2026
source /opt/ros/noetic/setup.bash

sudo apt update
sudo apt install python3-rosdep python3-pip python3-serial libgeographic-dev v4l-utils
```

`rosdep`을 처음 사용하는 PC에서는 한 번만 `sudo rosdep init`을 실행합니다.

```bash
rosdep update
rosdep install --from-paths src --ignore-src -r -y
python3 -m pip install -r src/traffic_light/requirements.txt
catkin_make -DPYTHON_EXECUTABLE=/usr/bin/python3
source devel/setup.bash
```

GPU 추론을 사용하려면 해당 PC의 CUDA 환경에 맞는 PyTorch를 설치합니다.
신호등 모델은 `src/traffic_light/models/traffic_light_7class_best.pt`에 포함되어 있습니다.

## 장치 및 RTK 설정

센서별 udev 규칙을 설치하고 장치를 다시 연결합니다.

```bash
./src/sensor_drivers/lidar/scripts/install_udev_rules.sh
./src/sensor_drivers/cam/scripts/install_udev_rules.sh
./src/sensor_drivers/gps/scripts/install_udev_rules.sh
./src/sensor_drivers/imu/scripts/install_udev_rules.sh
ls -l /dev/lidar /dev/cam /dev/gps /dev/imu
```

NTRIP 계정은 저장소에 포함하지 않습니다. GPS를 실행하는 터미널에 설정합니다.
기본 caster는 `RTS1.ngii.go.kr`, mountpoint는 `VRS-RTCM31`입니다.

```bash
export NTRIP_USERNAME='본인 계정'
export NTRIP_PASSWORD='본인 비밀번호'
```

Arduino 포트·baud는 [`serial.yaml`](src/sensor_drivers/arduino/ros/config/serial.yaml)에서 설정하거나
실행 시 `arduino_port`·`arduino_baud`로 지정합니다.

## 실행

워크스페이스 루트에서 실행합니다. 센서, Arduino와 Control이 함께 시작되어 차량 명령을 발행합니다.

```bash
./run.sh
```

기본 경로는 `src/localization/rddf`, 미션 설정은 `src/state_manager/config/missions.json`입니다.
`run.sh`의 추가 인자는 그대로 `full_vehicle.launch`에 전달됩니다.

```bash
# Arduino 포트 지정, 두 RViz 창 비활성화
./run.sh arduino_port:=/dev/ttyACM0 start_rviz:=false start_localization_rviz:=false

# GPS 없이 IMU·엔코더와 수동 초기위치 사용
./run.sh enable_gps:=false enable_gps_fusion:=false

# 장치 연결 상태에 맞춰 카메라·신호등 인식 비활성화
./run.sh enable_camera:=false start_traffic_light:=false
```

개별 실행이나 옵션은 [통합 bringup](src/stier_bringup/README.md)을 참고하세요.
위치 초기화 절차는 [RDDF 시작 위치 선택](src/localization/docs/rddf_startup.md)에 정리되어 있습니다.

## 주요 설정

| 설정 | 내용 |
|---|---|
| [`stier_bringup/config/vehicle.yaml`](src/stier_bringup/config/vehicle.yaml) | 공통 차체 치수와 후륜축 기준점 |
| [`localization/config/tf_configuration.yaml`](src/localization/config/tf_configuration.yaml) | 센서 장착 위치·자세와 TF 소유권 |
| [`localization/config/rddf_initialization.yaml`](src/localization/config/rddf_initialization.yaml) | RDDF 원점과 초기 위치 선택 |
| [`localization/rddf`](src/localization/rddf/README.md) | 기본 주행 CSV, 지도 원점, 미션 landmark |
| [`state_manager/config/missions.json`](src/state_manager/config/missions.json) | 구간 정책, 속도, 정지선, 주차 ROI·기어 전환거리 |
| [`path_planner/config/rddf_offset.yaml`](src/path_planner/config/rddf_offset.yaml) | 기본 장애물 회피 오프셋·탐색 거리 |
| [`path_planner/config/path_planner.yaml`](src/path_planner/config/path_planner.yaml) | 대체 Frenet 계획기 설정 |
| [`control/config/t870_path_tracking.yaml`](src/control/config/t870_path_tracking.yaml) | 추종 제어와 차량 명령 매핑 |
| [`traffic_light/config/detector.yaml`](src/traffic_light/config/detector.yaml) | 추론 confidence·입력 크기·모델 SHA-256 |

좌표·거리·속도·각도의 기본 단위는 m, m/s, rad입니다. `base_link`는 후륜축 중심이며
+x 전방, +y 왼쪽, +z 위쪽입니다. 차량 명령의 속도 단위 변환은 Control에서 수행합니다.
현장 값은 위 설정 파일을 기준으로 관리하며 README의 예시는 실차 보정 결과를 대신하지 않습니다.

## 포함·제외 기준

- **포함:** 실행 소스, ROS 메시지, launch/config, 기본 RDDF, 추론 모델, 센서 드라이버, 하얀차 Arduino 펌웨어와 원본 라이선스.
- **유지한 데이터:** `localization/test_data`의 대체 주행 코스는 `hongik_*` launch 옵션이 참조하는 RDDF·설정 데이터입니다.
- **제외:** 단위·통합 테스트 코드, 합성 미션 재생 예제, 시험 전용 launch·CI, rosbag, 빌드·로그·캐시, 문서 화면 검증 이미지와 자동 검증 보고서.
- 테스트 등록과 테스트 전용 의존성도 제거하여 일반 `catkin_make`로 빌드할 수 있게 구성했습니다.
- 과거 개발 이력을 복사하지 않은 현재 워크스페이스 기준의 첫 스냅샷입니다.

## 기존 업로드본 검증 기록

기존 업로드 문서에 기록된 검증: 2026-09-22 ROS Noetic 환경에서 전체 `catkin_make`와 `catkin_make install`을 통과했습니다.
통합 launch의 36개 노드 구성을 실행 없이 해석했고, Python·XML·JSON 구문과
Markdown 내부 링크, 모델 해시를 확인했습니다. 실차 노드 실행과 주행 검증은 수행하지 않았습니다.


이번 포트폴리오 정리는 문서 변경입니다. 코드·설정·펌웨어 동작을 변경하거나 실차를 재시험하지 않았습니다.
