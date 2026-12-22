cmake_minimum_required(VERSION 3.20)
project(firmador LANGUAGES CXX)

# Las mediciones de tiempo solo tienen sentido con optimización.
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "" FORCE)
endif()

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

if(WIN32 AND NOT OPENSSL_ROOT_DIR AND EXISTS "C:/Program Files/OpenSSL-Win64")
  set(OPENSSL_ROOT_DIR "C:/Program Files/OpenSSL-Win64")
endif()
# FindOpenSSL solo busca en lib/VC/x64/MD cuando MSVC es verdadero; clang++
# (front-end estilo GNU con ABI MSVC) no lo activa, así que se indica a mano.
if(WIN32 AND NOT MSVC AND NOT MINGW
   AND EXISTS "${OPENSSL_ROOT_DIR}/lib/VC/x64/MD/libcrypto.lib")
  set(LIB_EAY "${OPENSSL_ROOT_DIR}/lib/VC/x64/MD/libcrypto.lib"
      CACHE FILEPATH "libcrypto import library")
endif()
find_package(OpenSSL 3.5 REQUIRED COMPONENTS Crypto)

add_executable(firmador src/main.cpp src/slh.cpp src/xmss.cpp)
find_package(Threads REQUIRED)
target_link_libraries(firmador PRIVATE OpenSSL::Crypto Threads::Threads)

if(MSVC)
  target_compile_options(firmador PRIVATE /W4 /utf-8)
else()
  target_compile_options(firmador PRIVATE -Wall -Wextra)
endif()

# En Windows, copiar la DLL de libcrypto junto al ejecutable.
if(WIN32)
  get_filename_component(OPENSSL_PREFIX "${OPENSSL_INCLUDE_DIR}" DIRECTORY)
  file(GLOB OPENSSL_DLLS "${OPENSSL_PREFIX}/bin/libcrypto-*.dll")
  add_custom_command(TARGET firmador POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_if_different ${OPENSSL_DLLS} $<TARGET_FILE_DIR:firmador>)
endif()
