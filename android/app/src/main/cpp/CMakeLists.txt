cmake_minimum_required(VERSION 3.18.1)

# Define the project name and native library
project("fuetime_app")

# Set the C++ standard
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
# Remove strict warning flags that treat warnings as errors
set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -Wall")

# Create and link the native library
add_library(
        fuetime_app
        SHARED
        native-lib.cpp
)

# Remove include directories reference since the directory doesn't exist
# include_directories(${CMAKE_SOURCE_DIR}/include)

# Link libraries
target_link_libraries(
        fuetime_app
        android
        log
        atomic
)
