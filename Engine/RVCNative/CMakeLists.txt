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
  add_executable(voicetone_ring_buffer_test tests/ring_buffer_test.cpp)
  target_include_directories(voicetone_ring_buffer_test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/../..")
  add_executable(voicetone_female_voice_test tests/female_voice_test.cpp)
  enable_testing()
  add_test(NAME voicetone_female_voice_test COMMAND voicetone_female_voice_test)
  add_test(NAME rvcn_api_test COMMAND rvcn_api_test)
  add_test(NAME voicetone_ring_buffer_test COMMAND voicetone_ring_buffer_test)

  if(APPLE)
    enable_language(OBJC OBJCXX)
    set(VOICETONE_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../..")

    add_executable(voicetone_worker_lifecycle_test
      tests/worker_lifecycle_test.mm
      "${VOICETONE_ROOT}/VoiceTone/Audio/VCARingBuffer.mm"
      "${VOICETONE_ROOT}/VoiceTone/Audio/VCARVCWorker.mm"
    )
    target_include_directories(voicetone_worker_lifecycle_test PRIVATE
      "${VOICETONE_ROOT}"
      "${CMAKE_CURRENT_SOURCE_DIR}/include"
    )
    target_compile_options(voicetone_worker_lifecycle_test PRIVATE -fobjc-arc)
    target_link_libraries(voicetone_worker_lifecycle_test PRIVATE "-framework Foundation")
    add_test(NAME voicetone_worker_lifecycle_test COMMAND voicetone_worker_lifecycle_test)

    add_executable(voicetone_model_dependency_selection_test
      tests/model_dependency_selection_test.mm
    )
    target_include_directories(voicetone_model_dependency_selection_test PRIVATE "${VOICETONE_ROOT}")
    target_compile_options(voicetone_model_dependency_selection_test PRIVATE -fobjc-arc)
    target_link_libraries(voicetone_model_dependency_selection_test PRIVATE "-framework Foundation")
    add_test(NAME voicetone_model_dependency_selection_test COMMAND voicetone_model_dependency_selection_test)

    add_executable(voicetone_settings_regression_test
      tests/settings_regression_test.mm
      "${VOICETONE_ROOT}/Preferences/VoiceTonePrefs.bundle/VCASettings.m"
    )
    target_include_directories(voicetone_settings_regression_test PRIVATE "${VOICETONE_ROOT}")
    target_compile_options(voicetone_settings_regression_test PRIVATE -fobjc-arc)
    target_link_libraries(voicetone_settings_regression_test PRIVATE "-framework Foundation")
    add_test(NAME voicetone_settings_regression_test COMMAND voicetone_settings_regression_test)

    add_executable(voicetone_model_import_test
      tests/model_import_test.mm
      "${VOICETONE_ROOT}/VoiceTone/ModelManager/VCAModelManager.mm"
      "${VOICETONE_ROOT}/VoiceTone/ModelManager/VCAModelMetadata.mm"
      "${VOICETONE_ROOT}/VoiceTone/ModelManager/VCAPathHelper.mm"
      "${VOICETONE_ROOT}/Live/VCARVCAdapter.mm"
    )
    target_include_directories(voicetone_model_import_test PRIVATE
      "${VOICETONE_ROOT}"
      "${CMAKE_CURRENT_SOURCE_DIR}/include"
    )
    target_compile_options(voicetone_model_import_test PRIVATE -fobjc-arc)
    target_link_libraries(voicetone_model_import_test PRIVATE rvcn "-framework Foundation")
    add_test(NAME voicetone_model_import_test COMMAND voicetone_model_import_test)
  endif()
endif()
