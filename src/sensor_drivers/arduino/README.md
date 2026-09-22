# Arduino 차량 연동

BROON T870의 PC 측 rosserial 실행과 하얀차 Arduino Uno 펌웨어를 함께 관리합니다.

| 경로 | 역할 |
|---|---|
| [`ros/`](ros/) | PC 측 Catkin 패키지 `vehicle_interface_bringup`, launch·직렬 설정 |
| [`firmware/BROON_T870_White_Car/`](firmware/BROON_T870_White_Car/README.md) | 하얀차 Uno 스케치·제어 코어·차량 설정·ROS 브리지 |

펌웨어는 Arduino 도구로 별도 컴파일하며 `catkin_make`는 보드에 펌웨어를 업로드하지 않습니다.
ROS 메시지는 `src/interfaces/vehicle_interface/erp42_msgs`에서 관리합니다.

## 포트 설정

기본 연결값은 [`ros/config/serial.yaml`](ros/config/serial.yaml)에서 변경한다.

```yaml
port: /dev/arduino
baud: 57600
```

`port`에는 `/dev/ttyACM0`, `/dev/ttyUSB0` 또는 안정적인
`/dev/serial/by-id/...` 경로를 지정할 수 있다. 실제 장치 경로는 다음 명령으로 확인한다.

```bash
ls -l /dev/serial/by-id/
find /dev -maxdepth 1 \( -name 'ttyACM*' -o -name 'ttyUSB*' \) -print
```

설정 파일의 기본값으로 실행한다.

```bash
roslaunch vehicle_interface_bringup arduino.launch
```

파일을 수정하지 않고 이번 실행에만 포트나 baud를 덮어쓸 수도 있다.

```bash
roslaunch vehicle_interface_bringup arduino.launch \
  port:=/dev/ttyUSB0 baud:=57600

roslaunch sensor_bringup sensors.launch \
  enable_arduino:=true arduino_port:=/dev/serial/by-id/usb-DEVICE_ID
```

다른 설정 파일을 사용하려면 `config:=/absolute/path/serial.yaml` 또는 통합 launch의
`arduino_config:=/absolute/path/serial.yaml`을 지정한다.
