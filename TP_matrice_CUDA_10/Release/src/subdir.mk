################################################################################
# Automatically-generated file. Do not edit!
################################################################################

# Add inputs and outputs from these tool invocations to the build variables 
CU_SRCS += \
../src/matrixMul_CUBLAS.cu \
../src/matrixMul_cuda.cu \
../src/matrixMul_main.cu 

CPP_SRCS += \
../src/matrixMul_C.cpp 

OBJS += \
./src/matrixMul_C.o \
./src/matrixMul_CUBLAS.o \
./src/matrixMul_cuda.o \
./src/matrixMul_main.o 

CU_DEPS += \
./src/matrixMul_CUBLAS.d \
./src/matrixMul_cuda.d \
./src/matrixMul_main.d 

CPP_DEPS += \
./src/matrixMul_C.d 


# Each subdirectory must supply rules for building sources it contributes
src/%.o: ../src/%.cpp
	@echo 'Building file: $<'
	@echo 'Invoking: NVCC Compiler'
	/usr/local/cuda-10.1/bin/nvcc -I/usr/local/cuda/samples/common/inc -I"/home/gac/L2S_Programmation/TP_GPU/TP_matrice_CUDA_10/src" -O3 -Xcompiler -fPIC -gencode arch=compute_52,code=sm_52  -odir "src" -M -o "$(@:%.o=%.d)" "$<"
	/usr/local/cuda-10.1/bin/nvcc -I/usr/local/cuda/samples/common/inc -I"/home/gac/L2S_Programmation/TP_GPU/TP_matrice_CUDA_10/src" -O3 -Xcompiler -fPIC --compile  -x c++ -o  "$@" "$<"
	@echo 'Finished building: $<'
	@echo ' '

src/%.o: ../src/%.cu
	@echo 'Building file: $<'
	@echo 'Invoking: NVCC Compiler'
	/usr/local/cuda-10.1/bin/nvcc -I/usr/local/cuda/samples/common/inc -I"/home/gac/L2S_Programmation/TP_GPU/TP_matrice_CUDA_10/src" -O3 -Xcompiler -fPIC -gencode arch=compute_52,code=sm_52  -odir "src" -M -o "$(@:%.o=%.d)" "$<"
	/usr/local/cuda-10.1/bin/nvcc -I/usr/local/cuda/samples/common/inc -I"/home/gac/L2S_Programmation/TP_GPU/TP_matrice_CUDA_10/src" -O3 -Xcompiler -fPIC --compile --relocatable-device-code=false -gencode arch=compute_52,code=compute_52 -gencode arch=compute_52,code=sm_52  -x cu -o  "$@" "$<"
	@echo 'Finished building: $<'
	@echo ' '


