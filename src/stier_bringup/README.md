# Stier Bringup

센서·Arduino, Localization, 인지·미션·경로 선택·Control을 하나의 launch로 실행합니다.
워크스페이스 루트의 `./run.sh`가 이 진입점을 호출합니다.

```bash
source /opt/ros/noetic/setup.bash
source devel/setup.bash
roslaunch stier_bringup full_vehicle.launch
```

GPS 사용 시 실행 터미널에 `NTRIP_USERNAME`과 `NTRIP_PASSWORD`를 설정합니다.
설치와 장치 설정은 [루트 README](../../README.md)를 참고하세요.

## 주요 인자

| 인자 | 기본값 | 의미 |
|---|---|---|
| `enable_lidar`, `enable_camera`, `enable_gps`, `enable_imu`, `enable_arduino` | `true` | 물리 장치 실행 |
| `enable_gps_fusion` | `enable_gps` 값 | GPS 융합 |
| `start_rddf_initialization`, `start_rddf_tracking` | `true` | RDDF 초기화·추적 |
| `start_object_detection`, `start_local_planner`, `start_traffic_light`, `start_control` | `true` | 실행 패키지 선택 |
| `start_rviz`, `start_localization_rviz` | `true` | 미션·위치 추정 RViz 각각 실행 |
| `lateral_controller` | `pure_pursuit` | 대체값 `stanley` |
| `control_calibration_required` | `false` | Control 보정 요구 설정 |
| `traffic_light_device` | `auto` | `cpu` 또는 CUDA 장치 번호 지정 가능 |
| `arduino_port`, `arduino_baud` | 빈 값 | 비어 있으면 Arduino YAML 값 사용 |
| `mission_config` | `state_manager/config/missions.json` | 미션 설정 |
| `rddf_directory` | `mando_localization/rddf` | 주행 CSV 디렉터리 |
| `hongik_test`, `hongik_s_test`, `hongik_parallel_test` | `false` | 보존된 대체 코스 데이터 선택 |

`run.sh`는 세 `hongik_*` 옵션을 기본 `false`로 전달합니다. 대체 코스를 선택하려면
`roslaunch stier_bringup full_vehicle.launch hongik_parallel_test:=true`처럼 직접 실행합니다.
대체 코스의 미션·초기화·viewer 설정도 launch에서 함께 선택합니다.

```bash
./run.sh arduino_port:=/dev/ttyACM0
./run.sh enable_gps:=false enable_gps_fusion:=false
./run.sh start_rviz:=false start_localization_rviz:=false
```

`sensor_bringup`이 실제 장치를 소유하고 Localization 내부 드라이버는 비활성화합니다.
기본 센서 TF는 Localization이 소유하며 통합 실행에서 LiDAR 드라이버의 중복 정적 TF를 끕니다.
