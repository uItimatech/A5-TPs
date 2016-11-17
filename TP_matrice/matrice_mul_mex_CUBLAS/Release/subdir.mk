################################################################################
# Automatically-generated file. Do not edit!
################################################################################

# Add inputs and outputs from these tool invocations to the build variables 
CPP_SRCS += \
../matrice_mul_mex_CUBLAS.cpp 

OBJS += \
./matrice_mul_mex_CUBLAS.o 

CPP_DEPS += \
./matrice_mul_mex_CUBLAS.d 


# Each subdirectory must supply rules for building sources it contributes
%.o: ../%.cpp
	@echo 'Building file: $<'
	@echo 'Invoking: NVCC Compiler'
	/usr/local/cuda-8.0/bin/nvcc -I../../matrice_mul/ -I/opt/cuda/samples/common/inc -I$(MATLAB)/extern/include/ -O0 -Xcompiler -fPIC -std=c++11 -gencode arch=compute_30,code=sm_30  -odir "." -M -o "$(@:%.o=%.d)" "$<"
	/usr/local/cuda-8.0/bin/nvcc -I../../matrice_mul/ -I/opt/cuda/samples/common/inc -I$(MATLAB)/extern/include/ -O0 -Xcompiler -fPIC -std=c++11 --compile  -x c++ -o  "$@" "$<"
	@echo 'Finished building: $<'
	@echo ' '


