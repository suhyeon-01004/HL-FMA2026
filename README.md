# HL-FMA2026

HL Mando Future Mobility Award 2026을 위한 Team Stier의 ROS Noetic 자율주행 워크스페이스입니다.
GPS·IMU·엔코더 기반 위치 추정, RDDF 경로 추종, LiDAR 장애물 인식, 신호등 인식,
미션 판단과 T870 차량 제어를 통합합니다.

현재 워크스페이스의 소스·설정·RDDF·추론 모델을 담은 실행용 저장소입니다.
전체 구조는 [아키텍처](docs/architecture.md), 패키지별 실행 방법은 아래 안내서를 참고하세요.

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

## 업로드본 검증

2026-09-22 ROS Noetic 환경에서 전체 `catkin_make`와 `catkin_make install`을 통과했습니다.
통합 launch의 36개 노드 구성을 실행 없이 해석했고, Python·XML·JSON 구문과
Markdown 내부 링크, 모델 해시를 확인했습니다. 실차 노드 실행과 주행 검증은 수행하지 않았습니다.
