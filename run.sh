#!/usr/bin/env bash

if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then
  bash "${BASH_SOURCE[0]}" "$@"
  return $?
fi

set -Eeo pipefail

readonly STIER_WORKSPACE_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! -f /opt/ros/noetic/setup.bash ]]; then
  echo "[bringup] ROS Noetic is not installed at /opt/ros/noetic" >&2
  exit 1
fi
if [[ ! -f "${STIER_WORKSPACE_ROOT}/devel/setup.bash" ]]; then
  echo "[bringup] workspace is not built; run catkin_make first" >&2
  exit 1
fi

source /opt/ros/noetic/setup.bash
source "${STIER_WORKSPACE_ROOT}/devel/setup.bash"

# 용인운전면허시험장 전체 RDDF와 State Manager 기본 미션 설정으로 실행한다.
exec roslaunch stier_bringup full_vehicle.launch \
  hongik_test:=false \
  hongik_s_test:=false \
  hongik_parallel_test:=false \
  start_rviz:=true \
  "$@"
