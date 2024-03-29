#include "mex.h"

#include "matrixMul.h"
/*
 * timestwo.c - example found in API guide
 *
 * Computational function that takes a scalar and doubles it.
 *
 * This is a MEX-file for MATLAB.
 * Copyright 1984-2007 The MathWorks, Inc.
 */
 
/* $Revision: 1.8.6.3 $ */



void computeGold_bis( float*, const float*, const float*, unsigned int, unsigned int, unsigned int);

////////////////////////////////////////////////////////////////////////////////
//! Compute reference data set
//! MATRICE RANGE EN COLONNE
//! C = A * B
//! @param C          reference data, computed but preallocated
//! @param A          matrix A as provided to device
//! @param B          matrix B as provided to device
//! @param hA         height of matrix A
//! @param wB         width of matrix B
////////////////////////////////////////////////////////////////////////////////
#include <stdio.h>
#include <stdlib.h>
#include "matrixMul.h"
#include "cublas.h"






void
computeGold_bis(float* C, float *A, float* B, unsigned int N)
{
    for (unsigned int i = 0; i < N; ++i)
        for (unsigned int j = 0; j < N; ++j) {
            float sum = 0;
            for (unsigned int k = 0; k < N; ++k) {
                float a = A[i + k * N];
                float b = B[k  + j * N];
                sum += a * b;
            }
            C[j * N + i] = sum;
        }
}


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
  //plhs[0] = mxCreateDoubleMatrix(N,N, mxREAL);
   plhs[0] = mxCreateNumericMatrix(N,N,mxSINGLE_CLASS,mxREAL);

  /* Assign pointers to each input and output. */
 A_float_h =(float *) mxGetData(prhs[0]);
  B_float_h =(float *) mxGetData(prhs[1]);
  C_float_h =(float *) mxGetData(plhs[0]);

  /*A_double_h = mxGetPr(prhs[0]);
  B_double_h = mxGetPr(prhs[1]);
  C_double_h = mxGetPr(plhs[0]);*/
  

  //Convertion de A et B en float
  /*A_float_h=(float *)mxMalloc(sizeof(float)*N*N);
  B_float_h=(float *)mxMalloc(sizeof(float)*N*N);
  C_float_h=(float *)mxMalloc(sizeof(float)*N*N);

  int i;
  for (i=0;i<N*N;i++){
    A_float_h[i]=(float) A_double_h[i];
    B_float_h[i]=(float) B_double_h[i];
    }*/



 float alpha = 1.0f, beta = 0.0f;

  
 
  cublasInit();
  
  
  float* A_d;
  cublasAlloc(N*N, sizeof(float), (void **)&A_d);
  float* B_d;
  cublasAlloc(N*N, sizeof(float), (void **)&B_d);
  float* C_d;
  cublasAlloc(N*N, sizeof(float), (void **)&C_d);
  


  // copy host memory to device
  cublasSetMatrix(N,N, sizeof(float), A_float_h, N, A_d, N);
  cublasSetMatrix(N,N, sizeof(float), B_float_h, N, B_d, N);
  
 
  cublasSgemm('n', 'n', N, N, N, alpha, A_d, N,B_d, N, beta, C_d, N);


  cublasGetMatrix(N,N, sizeof(float), C_d,N, C_float_h, N);
  

  /* Call the timestwo subroutine. */
  //computeGold_bis(C_float_h,A_float_h,B_float_h,N);


  //Convertion de C en double
  /*  for (i=0;i<N*N;i++){
     C_double_h[i]=(double) C_float_h[i];
     }*/
  

 // compute reference solution
   // float* reference = (float*) malloc(N*N*sizeof(float));
   //computeGold_bis(reference, A_float_h, B_float_h, N);

  //  check result
   //CUTBoolean res = cutCompareL2fe(reference, C_float_h,N*N , 1e-6f);
   // printf("Test %s \n", (1 == res) ? "PASSED" : "FAILED");
    
    //if (res!=1) printDiff(reference, h_C, N, N);
   
 cublasShutdown();


 // clean up memory
   //mxFree(A_float);
   //mxFree(B_float);
   //mxFree(C_float);

}
