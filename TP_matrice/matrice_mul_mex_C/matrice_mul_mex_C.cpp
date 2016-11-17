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



void mexFunction( int nlhs, mxArray *plhs[],
                  int nrhs, const mxArray *prhs[] )
{
  // double *A_double,*B_double,*C_double;
  float *A_float,*B_float,*C_float;
  unsigned int N;
  mxArray *tmp;
  double entier1,float1;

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
 

  /* Assign pointers to each input and output. */
  A_float =(float *) mxGetData(prhs[0]);
  B_float =(float *) mxGetData(prhs[1]);
  C_float =(float *) mxGetData(plhs[0]);
  

  //Convertion de A et B en float
  // A_float=(float *)mxMalloc(sizeof(float)*N*N);
  //B_float=(float *)mxMalloc(sizeof(float)*N*N);
  //C_float=(float *)mxMalloc(sizeof(float)*N*N);

  /*int i;
  for (i=0;i<N*N;i++){
    A_float[i]=(float) A_double[i];
    B_float[i]=(float) B_double[i];
    }*/


  /* Call the timestwo subroutine. */
  computeGold(C_float,A_float,B_float,N,N,N);


  //Convertion de C en double
  /* for (i=0;i<N*N;i++){
     C_double[i]=(double) C_float[i];
     }*/
  

   /*  mxFree(A_float);
   mxFree(B_float);
   mxFree(C_float);*/

}
