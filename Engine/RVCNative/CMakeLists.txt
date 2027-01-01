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
  -ffp-contract=off
)
if(CMAKE_SYSTEM_NAME STREQUAL "iOS")
  target_compile_options(rvcn PRIVATE -march=armv8-a -stdlib=libc++)
elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "aarch64|arm64|ARM64")
  target_compile_options(rvcn PRIVATE -march=armv8-a)
elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "x86_64|AMD64")
  target_compile_options(rvcn PRIVATE -mavx2 -mfma -mf16c)
endif()
find_package(Threads REQUIRED)
if(APPLE)
  target_link_libraries(rvcn PUBLIC Threads::Threads c++)
  target_link_options(rvcn INTERFACE -stdlib=libc++)
else()
  target_link_libraries(rvcn PUBLIC Threads::Threads stdc++)
endif()

option(RVCN_BUILD_TESTS "Build native API host tests" ON)
if(RVCN_BUILD_TESTS AND NOT CMAKE_SYSTEM_NAME STREQUAL "iOS")
  add_executable(rvcn_api_test tests/rvcn_api_test.c)
  target_link_libraries(rvcn_api_test PRIVATE rvcn)
  enable_testing()
  add_test(NAME rvcn_api_test COMMAND rvcn_api_test)
endif()
