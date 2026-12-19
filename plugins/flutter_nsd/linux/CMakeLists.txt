cmake_minimum_required(VERSION 3.13)

project(flutter_nsd LANGUAGES CXX)

set(PLUGIN_NAME "flutter_nsd_plugin")


list(APPEND PLUGIN_SOURCES
  "flutter_nsd_plugin.cc"
)

add_library(${PLUGIN_NAME} SHARED
  ${PLUGIN_SOURCES}
)

apply_standard_settings(${PLUGIN_NAME})

set_target_properties(${PLUGIN_NAME} PROPERTIES
  CXX_VISIBILITY_PRESET hidden)

target_compile_definitions(${PLUGIN_NAME} PRIVATE FLUTTER_PLUGIN_IMPL)

target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include"
)

target_link_libraries(${PLUGIN_NAME} PRIVATE flutter)
target_link_libraries(${PLUGIN_NAME} PRIVATE PkgConfig::GTK)

#target_link_libraries(${PLUGIN_NAME} PRIVATE flutter flutter_wrapper_plugin)

# Avahi
find_package(PkgConfig REQUIRED)

pkg_check_modules(AVAHI REQUIRED
  avahi-client
  #avahi-common
  avahi-glib
)

target_include_directories(${PLUGIN_NAME} PRIVATE
  ${AVAHI_INCLUDE_DIRS}
)

target_link_libraries(${PLUGIN_NAME} PRIVATE
  ${AVAHI_LIBRARIES}
)

set(flutter_nsd_bundled_libraries
  ""
  PARENT_SCOPE
)