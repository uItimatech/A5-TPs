################################################################################
# Automatically-generated file. Do not edit!
################################################################################

# Add inputs and outputs from these tool invocations to the build variables 
CU_SRCS += \
../matrice_mul_mex_CUDA.cu 

OBJS += \
./matrice_mul_mex_CUDA.o 

CU_DEPS += \
./matrice_mul_mex_CUDA.d 


# Each subdirectory must supply rules for building sources it contributes
%.o: ../%.cu
	@echo 'Building file: $<'
	@echo 'Invoking: NVCC Compiler'
	/usr/local/cuda-8.0/bin/nvcc -I../../matrice_mul/ -I/opt/cuda/samples/common/inc -I$(MATLAB)/extern/include/ -O0 -Xcompiler -fPIC -std=c++11 -gencode arch=compute_30,code=sm_30  -odir "." -M -o "$(@:%.o=%.d)" "$<"
	/usr/local/cuda-8.0/bin/nvcc -I../../matrice_mul/ -I/opt/cuda/samples/common/inc -I$(MATLAB)/extern/include/ -O0 -Xcompiler -fPIC -std=c++11 --compile --relocatable-device-code=false -gencode arch=compute_30,code=compute_30 -gencode arch=compute_30,code=sm_30  -x cu -o  "$@" "$<"
	@echo 'Finished building: $<'
	@echo ' '


