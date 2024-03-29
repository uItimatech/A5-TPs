rng('shuffle');
A=single(rand(1024)); 
B=single(rand(1024));
addpath('./matrice_mul_mex_C/Release/');
addpath('./matrice_mul_mex_CUDA/Release/');
addpath('./matrice_mul_mex_CUBLAS/Release/');
%A=single(ones(1024)); 
%B=single(ones(1024));

tic;
C_matlab=A*B;
toc;

tic;
C_Cmex=matrice_mul_mex_C(A,B);
toc;

tic;
C_CUDAmex_kernel=matrice_mul_mex_CUDA(A,B);
toc;

tic;
C_CUDAmex_CUBLAS=matrice_mul_mex_CUBLAS(A,B);
toc;

