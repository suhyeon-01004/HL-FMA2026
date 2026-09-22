cmake_minimum_required(VERSION 3.0.2)
project(control)

add_compile_options(-Wall -Wextra -Wpedantic)

find_package(catkin REQUIRED COMPONENTS
  erp42_msgs
  geometry_msgs
  nav_msgs
  planning_interfaces
  roscpp
  std_msgs
  tf2
  tf2_geometry_msgs
)

catkin_package(
  INCLUDE_DIRS include
  LIBRARIES
    control_lateral
    control_longitudinal
    control_vehicle
  CATKIN_DEPENDS
    erp42_msgs
    geometry_msgs
    nav_msgs
    planning_interfaces
    roscpp
    std_msgs
    tf2
    tf2_geometry_msgs
)

include_directories(
  include
  ${catkin_INCLUDE_DIRS}
)

add_library(control_lateral
  src/lateral/pure_pursuit.cpp
  src/lateral/stanley_controller.cpp
)
target_compile_features(control_lateral PUBLIC cxx_std_14)

add_library(control_longitudinal
  src/longitudinal/fixed_speed_controller.cpp
)
target_compile_features(control_longitudinal PUBLIC cxx_std_14)

add_library(control_vehicle
  src/vehicle/t870_command_mapper.cpp
)
target_compile_features(control_vehicle PUBLIC cxx_std_14)

add_executable(control_node src/node/control_node.cpp)
target_compile_features(control_node PUBLIC cxx_std_14)
target_link_libraries(control_node
  control_lateral
  control_longitudinal
  control_vehicle
  ${catkin_LIBRARIES}
)
add_dependencies(control_node ${catkin_EXPORTED_TARGETS})


install(TARGETS
  control_lateral
  control_longitudinal
  control_vehicle
  control_node
  ARCHIVE DESTINATION ${CATKIN_PACKAGE_LIB_DESTINATION}
  LIBRARY DESTINATION ${CATKIN_PACKAGE_LIB_DESTINATION}
  RUNTIME DESTINATION ${CATKIN_PACKAGE_BIN_DESTINATION}
)

install(DIRECTORY include/${PROJECT_NAME}/
  DESTINATION ${CATKIN_PACKAGE_INCLUDE_DESTINATION}
)

install(DIRECTORY config launch
  DESTINATION ${CATKIN_PACKAGE_SHARE_DESTINATION}
)

install(FILES README.md
  DESTINATION ${CATKIN_PACKAGE_SHARE_DESTINATION}
)
