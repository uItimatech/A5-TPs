################################################################################
# Automatically-generated file. Do not edit!
################################################################################

# Add inputs and outputs from these tool invocations to the build variables 
CPP_SRCS += \
../matrixMul.cpp 

CU_SRCS += \
../matrixMul_CUBLAS.cu \
../matrixMul_cuda.cu 

CU_DEPS += \
./matrixMul_CUBLAS.d \
./matrixMul_cuda.d 

OBJS += \
./matrixMul.o \
./matrixMul_CUBLAS.o \
./matrixMul_cuda.o 

CPP_DEPS += \
./matrixMul.d 


# Each subdirectory must supply rules for building sources it contributes
%.o: ../%.cpp
	@echo 'Building file: $<'
	@echo 'Invoking: NVCC Compiler'
	/usr/local/cuda-8.0/bin/nvcc -I/usr/local/cuda/samples/common/inc -O3 -Xcompiler -fPIC -gencode arch=compute_30,code=sm_30  -odir "." -M -o "$(@:%.o=%.d)" "$<"
	/usr/local/cuda-8.0/bin/nvcc -I/usr/local/cuda/samples/common/inc -O3 -Xcompiler -fPIC --compile  -x c++ -o  "$@" "$<"
	@echo 'Finished building: $<'
	@echo ' '

%.o: ../%.cu
	@echo 'Building file: $<'
	@echo 'Invoking: NVCC Compiler'
	/usr/local/cuda-8.0/bin/nvcc -I/usr/local/cuda/samples/common/inc -O3 -Xcompiler -fPIC -gencode arch=compute_30,code=sm_30  -odir "." -M -o "$(@:%.o=%.d)" "$<"
	/usr/local/cuda-8.0/bin/nvcc -I/usr/local/cuda/samples/common/inc -O3 -Xcompiler -fPIC --compile --relocatable-device-code=false -gencode arch=compute_30,code=compute_30 -gencode arch=compute_30,code=sm_30  -x cu -o  "$@" "$<"
	@echo 'Finished building: $<'
	@echo ' '


