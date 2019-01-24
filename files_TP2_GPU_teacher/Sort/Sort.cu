/*
# Copyright (c) 2011-2012 NVIDIA CORPORATION. All Rights Reserved.
#
# NVIDIA CORPORATION and its licensors retain all intellectual property
# and proprietary rights in and to this software, related documentation
# and any modifications thereto. Any use, reproduction, disclosure or
# distribution of this software and related documentation without an express
# license agreement from NVIDIA CORPORATION is strictly prohibited.   
*/

#include <iostream>
#include <cuda_runtime_api.h>
#include <omp.h>
#include <thrust/sort.h>
#include "GpuTimer.h"
#include "CpuTimer.h"

#define CUDA_SAFE_CALL(call) \
{ \
  cudaError_t err_code = call; \
  if( err_code != cudaSuccess ) { \
    std::cerr << "Error (" << __FILE__ << ":" << __LINE__ << "): " << cudaGetErrorString(err_code) << std::endl; \
    return 1; \
  } \
}

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

// C P U   S O R T

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

static void cpu_radix_sort( int n, int *a, int *b )
{
  const int NUM_BITS     = 8;
  const int NUM_COUNTERS = 1 << NUM_BITS;

  // Static table to store counters.
  int *counters = new int[NUM_COUNTERS];

  // Pointers to swap.
  int *src = a;
  int *dst = b;
  
  // Iterate on blocks of NUM_BITS bits.
  for( int i = 0 ; i < 8*sizeof(int) ; i += NUM_BITS )
  {
    // Swap pointers (if needed).
    if( i != 0 )
    {
      int *tmp = src; 
      src = dst; 
      dst = tmp;
    }

    // Set counters to 0.
    for( int k = 0 ; k < NUM_COUNTERS ; ++k )
      counters[k] = 0;

    // The mask to extract bits.
    const int mask = ((1 << NUM_BITS) - 1) << i;

    // Count occurrences.
    for( int k = 0 ; k < n ; ++k )
    {
      int bits = (src[k] & mask) >> i;
      counters[bits]++;
    }

    // Scan the counters.
    int sum = 0;
    for( int k = 0 ; k < NUM_COUNTERS ; ++k )
    {
      int tmp = counters[k];
      counters[k] = sum;
      sum += tmp;
    }
    
    // Reorder elements.
    for( int k = 0 ; k < n ; ++k )
    {
      int bits = (src[k] & mask) >> i;
      dst[counters[bits]] = src[k];
      counters[bits]++;
    }
  }

  // Make sure the arrays are properly swapped.
  if( dst != a )
  {
    std::memcpy( a, b, n*sizeof(int) );
  }

  // Release memory.
  delete[] counters;
}


/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

// G P U   S C A N

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

template< int NUM_BITS >
__global__ 
void reduce_kernel( int n, const int *in_buffer, int *spine, const int2 *block_ranges, int ibit, int mask )
{
  const int NUM_COUNTERS = 1 << NUM_BITS;

  // Shared memory to store counters. Size is NUM_COUNTERS * blockDim.x.
  extern __shared__ int s_counters[];  

  // The range of data to work with.
  int2 range = block_ranges[blockIdx.x];

  // Initialize counters to 0.
  for( int i = 0 ; i < NUM_COUNTERS ; ++i )
    s_counters[i*blockDim.x + threadIdx.x] = 0;

  // Compute my set of counters.
  for( int idx = range.x + threadIdx.x ; idx < range.y ; idx += blockDim.x )
  {
    int item = in_buffer[idx];
    int bits = (item & mask) >> ibit;
    s_counters[bits*blockDim.x + threadIdx.x]++;
  }

  // Make sure all the threads have copied their values in shared memory.
  __syncthreads();

  // Compute the sums of counters inside the block.
  for( int offset = blockDim.x / 2 ; offset > 0 ; offset /= 2 )
  {
    for( int i = 0 ; i < NUM_COUNTERS ; ++i )
      if( threadIdx.x < offset )
        s_counters[i*blockDim.x + threadIdx.x] += s_counters[i*blockDim.x + threadIdx.x + offset];
    __syncthreads( );
  }

  // The first thread of the block stores its result.
  if( threadIdx.x == 0 )
  {
    for( int i = 0 ; i < NUM_COUNTERS ; ++i )
      spine[i*gridDim.x + blockIdx.x] = s_counters[i*blockDim.x];
  }
}

__device__ __forceinline__ int2 scan_block( int *s_mem, int item )
{
  // Where to store my element.
  int my_idx = threadIdx.x;

  // Copy item to shared memory and make sure the block_dim first values are 0.
  s_mem[my_idx              ] = 0;
  s_mem[my_idx += blockDim.x] = item;

  // Make sure all threads have already written to shared memory.
  __syncthreads();

  // Run the scan operation.
  for( int offset = 1 ; offset < blockDim.x ; offset *= 2 )
  {
    // Read the other element to add.
    int other_item = s_mem[my_idx - offset];
    __syncthreads();

    // Update my element.
    s_mem[my_idx] += other_item;
    __syncthreads();
  }

  // My results.
  int2 results = make_int2( s_mem[my_idx-1], s_mem[2*blockDim.x-1] ); 

  // Make sure all threads have read their results before pushing forward.
   __syncthreads();

  // Return my partial sum and the total.
  return results;
}

template< int NUM_BITS >
__global__ 
void scan_spine_kernel( int n, int *spine, int stride )
{
  const int NUM_COUNTERS = 1 << NUM_BITS;

  // Shared memory to store counters.
  extern __shared__ int s_mem[]; // Size is 2*blockDim.x

  // Scan the counters.
  for( int i = 0 ; i < NUM_COUNTERS ; ++i )
  {
    // Load my item.
    int item = threadIdx.x < n ? spine[i*stride + threadIdx.x] : 0;

    // Compute the scan on the spine.
    int2 rank_total = scan_block( s_mem, item );
  
    // Store the partial sums.
    if( threadIdx.x < n )
      spine[i*stride + threadIdx.x] = rank_total.x;
  }
}

template< int NUM_BITS >
__global__ 
void sort_kernel( int n, const int *in_buffer, int *out_buffer, const int2 *block_ranges, const int *spine, int ibit, int mask )
{
  const int NUM_COUNTERS = 1 << NUM_BITS;

  // Shared memory to store counters.
  extern __shared__ int s_mem[]; // Size is 2*blockDim.x.

  // Counters.
  int counters[NUM_COUNTERS];

  // The range of data to work with.
  int2 range = block_ranges[blockIdx.x];

  // Initialize counters.
  #pragma unroll
  for( int i = 0 ; i < NUM_COUNTERS ; ++i )
    counters[i] = spine[i*gridDim.x + blockIdx.x];
  
  // Compute the scan per blocks.
  for( int idx = range.x + threadIdx.x ; __syncthreads_or( idx < range.y ) ; idx += blockDim.x )
  {
    // Load my element if I'm in the range.
    int item = idx < range.y ? in_buffer[idx] : 0;
    // Extract bits.
    int bits = (item & mask) >> ibit;

    // Run the scan.
    for( int i = 0 ; i < NUM_COUNTERS ; ++i )
    {
      // Compute the destination for my counter.
      int2 rank_total = scan_block( s_mem, bits == i ? 1 : 0 );

      // Write my result.
      if( bits == i )
        out_buffer[counters[i]+rank_total.x] = item;
      
      // Update the counter.
      counters[i] += rank_total.y;
    }
  }
}

int sort_on_gpu( int n, int *in_device, int *out_device, int block_dim )
{
  const int NUM_BITS = 2;
  const int NUM_COUNTERS = 1 << NUM_BITS;

  // Compute the size of the grid.
  const int grid_dim    = std::min( block_dim, (n + block_dim-1) / block_dim );
  const int num_threads = block_dim * grid_dim;

  // Compute the number of elements per block.
  const int elements_per_block = block_dim * ((n + num_threads - 1) / num_threads);

  // Allocate memory for temporary buffers.
  int  *spine = NULL;
  int2 *block_ranges = NULL;

  CUDA_SAFE_CALL( cudaMalloc( (void **) &spine, NUM_COUNTERS * block_dim * sizeof(int) ) );
  CUDA_SAFE_CALL( cudaMalloc( (void **) &block_ranges, grid_dim * sizeof(int2) ) );

  // Compute the ranges for the blocks.
  int sum = 0;
  int2 *block_ranges_on_host = new int2[grid_dim];
  for( int block_idx = 0 ; block_idx < grid_dim ; ++block_idx )
  {
    block_ranges_on_host[block_idx].x = sum;
    block_ranges_on_host[block_idx].y = std::min( sum += elements_per_block, n );
  }
  CUDA_SAFE_CALL( cudaMemcpy( block_ranges, block_ranges_on_host, grid_dim * sizeof(int2), cudaMemcpyHostToDevice ) );
  delete[] block_ranges_on_host;

  // Pointers.
  int *src = in_device;
  int *dst = out_device;

  // Iterate.
  for( int i = 0 ; i < 8*sizeof(int) ; i += NUM_BITS )
  {
    const int mask = ((1 << NUM_BITS)-1) >> i;

    // Swap pointers (if needed).
    if( i != 0 )
    {
      int *tmp = src;
      src = dst;
      dst = tmp;
    }

    // First round: Compute a partial sum for all blocks.
    size_t sz = NUM_COUNTERS*block_dim*sizeof(int);
    reduce_kernel<NUM_BITS><<<grid_dim, block_dim, sz>>>( n, in_device, spine, block_ranges, i, mask );
    CUDA_SAFE_CALL( cudaGetLastError() );

    // Second round: Scan the spine.
    sz = 2*block_dim*sizeof(int);
    scan_spine_kernel<NUM_BITS><<<1, block_dim, sz>>>( grid_dim, spine, block_dim );
    CUDA_SAFE_CALL( cudaGetLastError() );

    // Second round: Scan the complete array.
    sort_kernel<NUM_BITS><<<grid_dim, block_dim, sz>>>( n, in_device, out_device, block_ranges, spine, i, mask );
    CUDA_SAFE_CALL( cudaGetLastError() );
  }

  // Copy if needed.
  if( dst != out_device )
  {
    CUDA_SAFE_CALL( cudaMemcpy( out_device, dst, n*sizeof(int), cudaMemcpyDeviceToDevice) );
  }

  // Free temporary memory.
  CUDA_SAFE_CALL( cudaFree( block_ranges ) );
  CUDA_SAFE_CALL( cudaFree( spine ) );

  return 0;
}

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

// M A I N

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

int main( int, char ** )
{
  const int BLOCK_DIM = 256;
  const int NUM_TESTS = 10;

  // The number of elements in the problem.
  const int N = 512 * 32768 /*131072*/;

  std::cout << "Sort " << N << " elements" << std::endl;

  // X and Y on the host (CPU).
  int *a_host = new int[N];
  int *b_host = new int[N];

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Generate data

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  std::cout << "Filling with random numbers" << std::endl;

  // Generate pseudo-random data.
  for( int i = 0 ; i < N ; ++i )
    a_host[i] = rand();
  
  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Compute on the CPU using 1 thread

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  std::cout << std::endl;
  std::cout << "Computing on the CPU using 1 CPU thread" << std::endl;
  
  CpuTimer cpu_timer;
  cpu_timer.Start();

  // Calculate the reference to compare with the device result.
  for( int i_test = 0 ; i_test < NUM_TESTS ; ++i_test )
  {
    cpu_radix_sort( N, a_host, b_host );
  }

  cpu_timer.Stop();
  std::cout << "  Elapsed time: " << cpu_timer.Elapsed() / NUM_TESTS << "ms" << std::endl;

  // Validate the results.
  bool ok = true;
  std::cout << "Validating results: ";
  for( int i = 1 ; ok && i < N ; ++i )
  {
    if( a_host[i-1] > b_host[i] )
    {
      std::cout << "a[" << i-1 << "]=" << a_host[i-1] << " > a[" << i << "]=" << a_host[i] << ": INVALID!!!" << std::endl;
      ok = false;
    }
  }
  if( ok )
    std::cout << "OK" << std::endl;


  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Compute on the CPU using Quicksort

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  std::cout << std::endl;
  std::cout << "Computing on the CPU using std::sort" << std::endl;

  std::memcpy( b_host, a_host, N*sizeof(int) );
  cpu_timer.Start();
  std::sort( b_host, b_host+N );
  cpu_timer.Stop();
  std::cout << "  Elapsed time: " << cpu_timer.Elapsed() << "ms" << std::endl;
  
  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Compute on the GPU using Thrust

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // The copy of A on the device (GPU).
  int *a_device = NULL, *b_device = NULL;

  // Allocate A on the device.
  CUDA_SAFE_CALL( cudaMalloc( (void **) &a_device, N*sizeof( int ) ) );
  CUDA_SAFE_CALL( cudaMalloc( (void **) &b_device, N*sizeof( int ) ) );

  // Copy A from host (CPU) to device (GPU).
  CUDA_SAFE_CALL( cudaMemcpy( a_device, a_host, N*sizeof( int ), cudaMemcpyHostToDevice ) );

  std::cout << std::endl;
  std::cout << "Computing on the GPU using Thrust (transfers excluded)" << std::endl;
  
  GpuTimer gpu_timer;
  gpu_timer.Start();

  typedef thrust::device_ptr<int> Iterator;

  // Launch the kernel on the GPU.
  thrust::sort( Iterator(a_device), Iterator(a_device+N) );
  gpu_timer.Stop();
  std::cout << "  Elapsed time: " << gpu_timer.Elapsed() << "ms" << std::endl;

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Compute on the GPU

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  std::cout << std::endl;
  std::cout << "Computing on the GPU (transfers excluded)" << std::endl;

  // Reset a.
  CUDA_SAFE_CALL( cudaMemcpy( a_device, a_host, N*sizeof( int ), cudaMemcpyHostToDevice ) );
  
  gpu_timer.Start();

  // Launch the kernel on the GPU.
  for( int i_test = 0 ; i_test < NUM_TESTS ; ++i_test )
  {
    sort_on_gpu( N, a_device, b_device, BLOCK_DIM );
  }

  gpu_timer.Stop();
  std::cout << "  Elapsed time: " << gpu_timer.Elapsed() / NUM_TESTS << "ms" << std::endl;

  // Make sure results are valid.
  CUDA_SAFE_CALL( cudaMemcpy( b_host, b_device, N*sizeof( int ), cudaMemcpyDeviceToHost ) );

  // Validate the results.
  ok = true;
  std::cout << "Validating results: ";
  for( int i = 1 ; ok && i < N ; ++i )
  {
    if( a_host[i-1] > b_host[i] )
    {
      std::cout << "a[" << i-1 << "]=" << b_host[i-1] << " > a[" << i << "]=" << b_host[i] << ": INVALID!!!" << std::endl;
      ok = false;
    }
  }
  if( ok )
    std::cout << "OK" << std::endl;
    
  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Clean memory

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Free device memory.
  CUDA_SAFE_CALL( cudaFree( b_device ) );
  CUDA_SAFE_CALL( cudaFree( a_device ) );
  
  // Free host memory.
  delete[] b_host;
  delete[] a_host;

  return 0;
}

