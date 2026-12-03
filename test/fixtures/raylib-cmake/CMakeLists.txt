# LiveNiro fixture: a C++ raylib project that downloads raylib itself, like raylib's own templates.
cmake_minimum_required(VERSION 3.16)
project(raylib_cmake CXX C)
set(CMAKE_CXX_STANDARD 17)

include(FetchContent)
set(BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
FetchContent_Declare(raylib
  GIT_REPOSITORY https://github.com/raysan5/raylib.git
  GIT_TAG 5.5
  GIT_SHALLOW TRUE)
FetchContent_MakeAvailable(raylib)

add_executable(starfield main.cpp)
target_link_libraries(starfield PRIVATE raylib)
