#cmake -DCMAKE_CUDA_FLAGS=”-arch=sm_30” ..
cmake_minimum_required(VERSION 3.8)

project(TomoBayes_lib LANGUAGES CXX CUDA)

set(CMAKE_CUDA_SEPARABLE_COMPILATION ON)
set(CMAKE_VERBOSE_MAKEFILE TRUE)

set(ROOT_DIR "${CMAKE_CURRENT_SOURCE_DIR}/src/TomoBayes_lib")
set(EXE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/src/TomoBayes_exe")

list(APPEND HEADER_REP ${ROOT_DIR}/inc ${ROOT_DIR}/inc/Config "${ROOT_DIR}/inc/GPUConstant" "${ROOT_DIR}inc/Regularizer" "${ROOT_DIR}/inc/CUDABackProjector" "${ROOT_DIR}/inc/Convolution" "${ROOT_DIR}/inc/Image3D_GPU" "${ROOT_DIR}/inc/Projector" "${ROOT_DIR}/inc/Regularizer" "${ROOT_DIR}/inc/Sinogram3D_GPU" "${ROOT_DIR}/inc/Segmentation" ${CMAKE_CUDA_TOOLKIT_INCLUDE_DIRECTORIES} "/usr/local/cuda/samples/common/inc/" "${CMAKE_CUDA_TOOLKIT_INCLUDE_DIRECTORIES}/../samples/common/inc"  ${ROOT_DIR}/src/CUDA/BackProjector ${ROOT_DIR}/src/CUDA/Convolution ${ROOT_DIR}/src/CUDA/Image3D_GPU ${ROOT_DIR}/src/CUDA/Projector ${ROOT_DIR}/src/CUDA/Regularizer ${ROOT_DIR}/src/CUDA/Segmentation ${ROOT_DIR}/src/CUDA/Sinogram3D_GPU)
#list(APPEND HEADER_FILES ${ROOT_DIR}/inc/Acquisition.hpp)
#list(APPEND CPP_FILES ${ROOT_DIR}/src/CPP/Acquisition.cpp)

file(GLOB CPP_FILES ${ROOT_DIR}/src/CPP/*.cpp ${ROOT_DIR}/src/CPP/Config/*.cpp)# ${ROOT_DIR}/src/CPP/src/Config/*.cpp)
file(GLOB CU_FILES ${ROOT_DIR}/src/CPP/*.cu)
file(GLOB_RECURSE HEADER_FILES ${ROOT_DIR}/src/CPP/*.h)

set(CMAKE_CUDA_FLAGS "${CMAKE_CUDA_FLAGS} --use_fast_math")

add_library(TomoBayes ${CPP_FILES} ${CU_FILES} ${HEADER_FILES})

set_target_properties(TomoBayes PROPERTIES POSITION_INDEPENDENT_CODE ON)
target_compile_features(TomoBayes PUBLIC cxx_std_11)
target_include_directories(TomoBayes PUBLIC "${HEADER_REP}")

add_executable(TomoBayes_exe "${EXE_DIR}/TomoBayes_exe.cu")
target_link_libraries(TomoBayes_exe PUBLIC TomoBayes)

