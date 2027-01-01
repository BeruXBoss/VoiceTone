cmake_minimum_required(VERSION 3.20)
project(RVCNativeIOS LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib")
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")

add_library(rvcn STATIC
  src/rvcn_c.cpp
  src/rvcn_stream.cpp
)
target_include_directories(rvcn PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_compile_options(rvcn PRIVATE
  -O3
  -DNDEBUG
  -march=armv8-a
  -ffp-contract=off
  -stdlib=libc++
)
find_package(Threads REQUIRED)
target_link_libraries(rvcn PUBLIC Threads::Threads c++)
target_link_options(rvcn INTERFACE -stdlib=libc++)

if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/test_capi.c")
  add_executable(test_capi test_capi.c)
  target_link_libraries(test_capi PRIVATE rvcn)
endif()
