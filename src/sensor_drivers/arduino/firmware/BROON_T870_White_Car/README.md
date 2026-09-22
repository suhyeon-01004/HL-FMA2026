# 하얀차 BROON T870 펌웨어

Arduino Uno (`arduino:avr:uno`)용 하위 제어기입니다.
2026-09-22에 로컬 `~/Arduino/BROON_T870_White_Car`의 현재 소스 6개를 변경 없이 가져왔습니다.
시험·벤치 스케치와 과거 백업은 포함하지 않습니다.

스케치 폴더와 `.ino` 이름은 Arduino 규칙에 맞춰 `BROON_T870_White_Car`로 유지합니다.

## 파일 구성

| 파일 | 역할 |
|---|---|
| `BROON_T870_White_Car.ino` | 초기화, RC/ROS 모드, 제어 루프, 모터 출력·엔코더 처리 |
| `BroonT870Core.h`, `BroonT870Core.cpp` | 명령 변환, 구동·조향·상태 판단 코어 |
| `BuildOptions.h` | 펌웨어 ID와 ROS·출력·시리얼 빌드 설정 |
| `ControllerConfig.h` | 핀맵, 조향 보정, 엔코더, 제어 상수 |
| `RosBridge.h` | rosserial 명령 수신과 차량 피드백 발행 |

현재 ID는 `WHITE-ROS-DIRECT-ARM`입니다. `BROON_ENABLE_ROS=1`,
`BROON_ENABLE_ACTUATOR_OUTPUTS=1`, `BROON_STEERING_CALIBRATION_CONFIRMED=1`,
`BROON_ENABLE_HUMAN_SERIAL=0`으로, 차량 출력이 활성화된 기존 설정을 그대로 포함합니다.

## 현재 배선·설정

| 기능 | Uno 핀 |
|---|---|
| 전륜 엔코더 A/B | D2 / D3 |
| 전륜 구동 PWM / 방향 | D9 / D8 |
| 후륜 구동 PWM / 방향 | D6 / D7 |
| 조향 PWM / 방향 | D5 / D4 |
| 조향 ADC | A3 |
| RC 조향 / 스로틀 / AUX | A0 / A1 / A2 |
| 상태 LED | D13 |

`ControllerConfig.h` 기준 조향 명령 범위는 왼쪽 ADC 990, 중앙 510, 오른쪽 30입니다.
전륜 엔코더는 300 count/rev, 바퀴 둘레는 0.84823 m로 설정되어 있습니다.
차량별 보정값과 기존 정지·보호 동작은 해당 소스가 기준입니다.

## ROS 연결

| 방향 | 토픽 | 메시지 |
|---|---|---|
| PC → Uno | `/erp42_serial/drive` | `erp42_msgs/DriveCmd` |
| Uno → PC | `/erp42_serial/feedback` | `erp42_msgs/SerialFeedBack` |

명령 속도 `KPH`는 km/h, 조향 `Deg`는 degree입니다. 피드백 `speed`는 m/s,
`steer`는 ADC, `encoder`는 샘플 구간의 카운트 변화량입니다.
기본 rosserial baud는 57600이며 PC 설정은 [`ros/config/serial.yaml`](../../ros/config/serial.yaml)을 따릅니다.

## 라이브러리 준비

워크스페이스를 빌드한 다음, 같은 메시지 정의로 Arduino용 `ros_lib`를 생성합니다.
아래 명령은 워크스페이스 루트에서 실행합니다. 출력 디렉터리는 새 Arduino 라이브러리 폴더입니다.

```bash
source /opt/ros/noetic/setup.bash
source devel/setup.bash
mkdir -p /tmp/hl-fma2026-arduino-libraries
rosrun rosserial_arduino make_libraries.py /tmp/hl-fma2026-arduino-libraries erp42_msgs std_msgs
```

생성된 `ros_lib`는 빌드 의존성이므로 Git에는 포함하지 않습니다.
`erp42_msgs/DriveCmd.h`와 `erp42_msgs/SerialFeedBack.h`는 이 저장소의 메시지 정의와 일치해야 합니다.

## 빌드

Arduino CLI와 `arduino:avr` 코어가 설치된 환경에서는 다음처럼 컴파일합니다.

```bash
arduino-cli compile --fqbn arduino:avr:uno \
  --libraries /tmp/hl-fma2026-arduino-libraries \
  src/sensor_drivers/arduino/firmware/BROON_T870_White_Car
```

Arduino IDE에서는 `BROON_T870_White_Car.ino`를 열고 Arduino Uno 보드를 선택합니다.
IDE의 sketchbook `libraries`에도 같은 `ros_lib`가 필요합니다.
보드 업로드는 별도 작업이며, 현재 소스의 출력 활성화 설정을 확인한 뒤 수행합니다.

PC에서 rosserial 연결만 실행하려면:

```bash
roslaunch vehicle_interface_bringup arduino.launch port:=/dev/arduino baud:=57600
```

전체 차량 실행 시에는 `./run.sh`가 Arduino 연결도 시작합니다.

## 등록 시 검증

2026-09-22 Arduino AVR 코어 1.8.8과 AVR GCC 7.3.0으로 Uno용 소스 컴파일·링크를
확인했습니다. 프로그램 22,698 bytes, 전역 데이터 1,523 bytes이며 저장소 메시지와
생성된 `ros_lib`의 MD5가 일치합니다. 보드 업로드와 실차 동작 시험은 수행하지 않았습니다.
