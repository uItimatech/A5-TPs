#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <math.h>
#include "opencv2/opencv.hpp"
// includes CUDA
#include <cuda_runtime.h>

using namespace cv;



int main(int, char**)
{
	cudaError_t error;
	float msecTotal = 0.0f;

	VideoCapture cap(0); // open the default camera
	if(!cap.isOpened())  // check if we succeeded
		return -1;

	/*Mat vol_in;
	Mat vol_out;*/

	namedWindow("input",WINDOW_AUTOSIZE);
	namedWindow("output",WINDOW_AUTOSIZE);

	//vol_in = imread("/home/gac/TP1_PARSEC/Image/ferrari.jpg");
	//vol_out.create(vol_in.rows,vol_in.cols,CV_8UC(3));


	cudaEvent_t start,stop,start_compute,stop_compute;
	error = cudaEventCreate(&start);
	error = cudaEventCreate(&stop);
	error = cudaEventCreate(&start_compute);
	error = cudaEventCreate(&stop_compute);

	for(;;)
	{
		Mat frame;
		// Record the start event
		error = cudaEventRecord(start, NULL);

		cap >> frame; // get a new frame from camera

		imshow("input", frame);
		// Record the start_compute event
		error = cudaEventRecord(start_compute, NULL);

		for (int i=0;i<frame.rows;i++){
			for (int j=0;j<frame.cols;j++){
				uchar r,v,b;

				b=frame.at<Vec3b>(i,j)[0];
				v=frame.at<Vec3b>(i,j)[1];
				r=frame.at<Vec3b>(i,j)[2];

				frame.at<Vec3b>(i,j)[0]=0;
				frame.at<Vec3b>(i,j)[1]=0;
				frame.at<Vec3b>(i,j)[2]=r;

			}
		}
		// Record the stop_compute event
		error = cudaEventRecord(stop_compute, NULL);
		//	// Wait for the stop event to complete
		error = cudaEventSynchronize(stop_compute);
		error = cudaEventElapsedTime(&msecTotal, start_compute, stop_compute);
		printf("Compute Time : %f msec\n",msecTotal);

		imshow("output", frame);

		// Record the stop event
		error = cudaEventRecord(stop, NULL);
		//	// Wait for the stop event to complete
		error = cudaEventSynchronize(stop);
		error = cudaEventElapsedTime(&msecTotal, start, stop);
		printf("Total Time : %f msec\n",msecTotal);

		if(waitKey(30) >= 0) break;

	}
	// the camera will be deinitialized automatically in VideoCapture destructor
	return 0;
}
