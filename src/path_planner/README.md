# Path Planner

정적 장애물 구간에서 Selector에 전달할 `/path/local`을 생성합니다.
기본 실행은 Python RDDF 오프셋 노드이며, 대체 구현으로 Frenet C++14 코어를 포함합니다.

## 기본 실행: RDDF 오프셋

```bash
roslaunch path_planner path_planner.launch
```

`scripts/rddf_offset_planner_node.py`는 `/mission/state`, `/path/rddf`,
`/dbscan_clusters`를 구독합니다. 3번 구간의 LOCAL 요청과 RDDF 요청 ID·경로 이름이
일치하면 경로 주변의 가장 가까운 장애물을 찾아 반대쪽으로 경로를 이동합니다.
해당 장애물이 없으면 입력 RDDF를 사용합니다.

| 설정 (`config/rddf_offset.yaml`) | 현재 값 |
|---|---:|
| `offset_m` | 0.7 m |
| `obstacle_corridor_m` | 1.5 m |
| `obstacle_lookahead_m` | 10.0 m |

출력은 `planning_interfaces/PlannedPath`인 `/path/local`과
RViz용 `nav_msgs/Path`인 `/path/local_visualization`입니다.

## 대체 실행: Frenet C++

```bash
roslaunch path_planner path_planner.launch use_rddf_offset:=false
```

`src/path_planner_node.cpp`가 `path_planner_core` 라이브러리를 사용합니다.
`/route/map`, `/mission/state`, `/molit/localization/odometry`,
`/dbscan_clusters`를 입력으로 받고 `/path/local`, `/path_planner/status`를 발행합니다.

- `reference_path.cpp`: 기준선 보간과 진행거리·횡방향 투영
- `frenet_planner.cpp`: 5차 다항식 후보 생성·평가·선택
- `collision_checker.cpp`: 차체와 장애물 충돌 검사
- `boundary_checker.cpp`: 차체의 주행 경계 검사
- `obstacle_projection.cpp`: 장애물의 Frenet 투영
- `pose_jump_guard.cpp`: 위치·자세 연속성 검사

설정은 `config/path_planner.yaml`에 있습니다. 현재 launch의
`calibration_required` 기본값은 `false`입니다. `true`로 실행하면 진단은 유지하고
경로 출력은 억제합니다. 치수·경계·곡률 제한은 사용 차량과 주행 구간에 맞춰 관리합니다.
기본 Python 오프셋 노드는 이 C++ 코어의 충돌 검사나 상태 토픽을 사용하지 않습니다.

통합 실행에서는 `state_manager/mission.launch`가 계획기를 시작합니다.
전체 연결은 [시스템 아키텍처](../../docs/architecture.md)를 참고하세요.
