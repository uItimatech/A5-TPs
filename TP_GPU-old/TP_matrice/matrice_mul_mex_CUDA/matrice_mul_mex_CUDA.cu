#include "mex.h"
#include "matrixMul.h"
#include "matrixMul_kernel.cuh"


void mexFunction( int nlhs, mxArray *plhs[],
                  int nrhs, const mxArray *prhs[] )
{
  //double *A_double_h,*B_double_h,*C_double_h;
  float *A_float_h,*B_float_h,*C_float_h;
  unsigned int N = 1024;
  /* Check for proper number of arguments. */
  if(nrhs!=2) {
    mexErrMsgTxt("Two input required.");
  } else if(nlhs>2) {
    mexErrMsgTxt("Too many output arguments.");
  }
  
  /* The input must be a noncomplex scalar double.*/
  N = mxGetM(prhs[0]);
  
  /* Create matrix for the return argument. */
  plhs[0] = mxCreateNumericMatrix(N,N,mxSINGLE_CLASS,mxREAL);
//plhs[0] = mxCreateDoubleMatrix(N,N, mxREAL);
  
  /* Assign pointers to each input and output. */
 A_float_h =(float *) mxGetData(prhs[0]);
  B_float_h =(float *) mxGetData(prhs[1]);
  C_float_h =(float *) mxGetData(plhs[0]);

/* A_double_h = mxGetPr(prhs[0]);
  B_double_h = mxGetPr(prhs[1]);
  C_double_h = mxGetPr(plhs[0]);
  */

  //Convertion de A et B en float
/*  A_float_h=(float *)mxMalloc(sizeof(float)*N*N);
  B_float_h=(float *)mxMalloc(sizeof(float)*N*N);
  C_float_h=(float *)mxMalloc(sizeof(float)*N*N);

  int i;
  for (i=0;i<N*N;i++){
    A_float_h[i]=(float) A_double_h[i];
    B_float_h[i]=(float) B_double_h[i];
  }
*/
int argc=0;
 const char **argv=NULL;

findCudaDevice(argc,argv);


 // allocate device memory
    float* A_d;
    checkCudaErrors(cudaMalloc((void**) &A_d, N*N*sizeof(float)));
    float* B_d;
    checkCudaErrors(cudaMalloc((void**) &B_d, N*N*sizeof(float)));

    // allocate device memory for result
    float* C_d;
    checkCudaErrors(cudaMalloc((void**) &C_d, N*N*sizeof(float)));


     // copy host memory to device
    checkCudaErrors(cudaMemcpy(A_d, A_float_h,N*N*sizeof(float) ,
                              cudaMemcpyHostToDevice) );
    checkCudaErrors(cudaMemcpy(B_d, B_float_h,N*N*sizeof(float) ,
    cudaMemcpyHostToDevice) );

 // setup execution parameters
    dim3 threads(BLOCK_SIZE, BLOCK_SIZE);
    dim3 grid(N / threads.x, N / threads.y);

 // execute the kernel
    matrixMul_v1<<< grid, threads >>>(C_d, A_d, B_d, N, N);



    // synchronisation pour le timer
    checkCudaErrors(cudaDeviceSynchronize());



 // copy result from device to host
      checkCudaErrors(cudaMemcpy(C_float_h, C_d,N*N*sizeof(float) ,
      cudaMemcpyDeviceToHost) );


  //Convertion de C en double
  /* for (i=0;i<N*N;i++){
     C_double_h[i]=(double) C_float_h[i];
   }*/
  

 
   



 // clean up memory
   //mxFree(A_float);
   //mxFree(B_float);
   //mxFree(C_float);

}
