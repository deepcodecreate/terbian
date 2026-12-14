cmake_minimum_required(VERSION 3.10)
project(terbian_core LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_VISIBILITY_PRESET hidden)

add_library(terbian_core SHARED terbian_core.cpp terbian_core.h)
target_link_libraries(terbian_core PRIVATE util)
set_target_properties(terbian_core PROPERTIES
  POSITION_INDEPENDENT_CODE ON
  LIBRARY_OUTPUT_NAME terbian_core)
