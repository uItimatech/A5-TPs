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
#include <thrust/scan.h>
#include <thrust/equal.h>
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

// G P U   S C A N

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

__global__ void reduce_kernel( int n, const int *a, int *spine, const int2 *block_ranges )
{
  extern __shared__ int s_mem[]; // Size is blockDim.x

  // The range of data to work with.
  int2 range = block_ranges[blockIdx.x];

  // Compute the sum of my elements.
  int my_sum = 0;
  for( int idx = range.x + threadIdx.x ; idx < range.y ; idx += blockDim.x )
    my_sum += a[idx];

  // Copy my sum in shared memory.
  s_mem[threadIdx.x] = my_sum;

  // Make sure all the threads have copied their value in shared memory.
  __syncthreads();

  // Compute the sum inside the block.
  for( int offset = blockDim.x / 2 ; offset > 0 ; offset /= 2 )
  {
    if( threadIdx.x < offset )
      s_mem[threadIdx.x] += s_mem[threadIdx.x + offset];
    __syncthreads( );
  }

  // The first thread of the block stores its result.
  if( threadIdx.x == 0 )
    spine[blockIdx.x] = s_mem[0];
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

__global__ void scan_spine_kernel( int n, int *spine )
{
  extern __shared__ int s_mem[]; // Size is 2*blockDim.x

  // Load my item.
  int item = threadIdx.x < n ? spine[threadIdx.x] : 0;

  // Compute the scan on the spine.
  int2 rank_total = scan_block( s_mem, item );
  
  // Store the partial sums.
  if( threadIdx.x < n )
    spine[threadIdx.x] = rank_total.x;
}

__global__ void scan_kernel( int n, const int *in_buffer, int *out_buffer, const int2 *block_ranges, const int *spine )
{
  extern __shared__ int s_mem[]; // Size is 2*blockDim.x

  // The range of data to work with.
  int2 range = block_ranges[blockIdx.x];

  // My local sum.
  int my_sum = spine[blockIdx.x];

  // Compute the scan per blocks.
  for( int idx = range.x + threadIdx.x ; __syncthreads_or( idx < range.y ) ; idx += blockDim.x )
  {
    // Load my element if I'm in the range.
    int item = idx < range.y ? in_buffer[idx] : 0;

    // Run the scan.
    int2 rank_total = scan_block( s_mem, item );

    // Write my result.
    if( idx < range.y )
    {
      out_buffer[idx] = my_sum + rank_total.x;
      my_sum += rank_total.y;
    }
  }
}

int scan_on_gpu( int n, const int *in_device, int *out_device, int block_dim )
{
  // Compute the size of the grid.
  const int grid_dim    = std::min( block_dim, (n + block_dim-1) / block_dim );
  const int num_threads = block_dim * grid_dim;

  // Compute the number of elements per block.
  const int elements_per_block = block_dim * ((n + num_threads - 1) / num_threads);

  // Allocate memory for temporary buffers.
  int  *spine = NULL;
  int2 *block_ranges = NULL;

  CUDA_SAFE_CALL( cudaMalloc( (void **) &spine, block_dim * sizeof(int) ) );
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

  // First round: Compute a partial sum for all blocks.
  reduce_kernel<<<grid_dim, block_dim, block_dim*sizeof(int)>>>( n, in_device, spine, block_ranges );
  CUDA_SAFE_CALL( cudaGetLastError() );

  // Second round: Scan the spine.
  scan_spine_kernel<<<1, block_dim, 2*block_dim*sizeof(int)>>>( grid_dim, spine );
  CUDA_SAFE_CALL( cudaGetLastError() );

  // Second round: Scan the complete array.
  scan_kernel<<<grid_dim, block_dim, 2*block_dim*sizeof(int)>>>( n, in_device, out_device, block_ranges, spine );
  CUDA_SAFE_CALL( cudaGetLastError() );

  // Free temporary memory.
  CUDA_SAFE_CALL( cudaFree( block_ranges ) );
  CUDA_SAFE_CALL( cudaFree( spine ) );

  return 0;
}

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

// G P U   S C A N :   O P T I M I Z E D   V E R S I O N

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

#define WARP_SIZE 32

template< int BLOCK_DIM > 
__global__ void reduce_kernel_optimized( int n, const int *in_buffer, int *spine, const int2 *__restrict block_ranges )
{
  // The number of warps in the block.
  const int NUM_WARPS = BLOCK_DIM / WARP_SIZE;

  // Allocate shared memory inside the block.
  __shared__ volatile int s_mem[BLOCK_DIM];

  // The range of data to work with.
  int2 range = block_ranges[blockIdx.x];

  // Warp/lane IDs.
  const int warp_id = threadIdx.x / 32;
  const int lane_id = threadIdx.x % 32;

  // Compute the sum of my elements.
  int my_sum = 0;
  for( int idx = range.x + threadIdx.x ; idx < range.y ; idx += BLOCK_DIM )
    my_sum += in_buffer[idx];

  // Copy my sum in shared memory.
  s_mem[threadIdx.x] = my_sum;

  // Compute the sum inside each warp.
  #pragma unroll
  for( int offset = 16 ; offset > 0 ; offset >>= 1 )
    if( lane_id < offset )
      s_mem[threadIdx.x] = my_sum += s_mem[threadIdx.x + offset];
  __syncthreads();
  
  // Each warp leader stores the result for the warp.
  if( lane_id == 0 )
    s_mem[warp_id] = my_sum;
  __syncthreads();

  // The 1st warp does the job.
  if( warp_id == 0 )
  {
    // Read my value from shared memory and store it in a register.
    my_sum = threadIdx.x < NUM_WARPS ? s_mem[lane_id] : 0;
  
    // Sum the results of the warps.
    #pragma unroll
    for( int offset = NUM_WARPS / 2 ; offset > 0 ; offset >>= 1 )
      if( threadIdx.x < offset )
        s_mem[threadIdx.x] = my_sum += s_mem[threadIdx.x + offset];
  }

  // The 1st thread stores the result of the block.
  if( threadIdx.x == 0 )
    spine[blockIdx.x] = my_sum;
}

template< int BLOCK_DIM >
__device__ __forceinline__ int2 scan_block_optimized( volatile int *s_mem, int item )
{
  // The number of warps in the block.
  const int NUM_WARPS = BLOCK_DIM / WARP_SIZE;
  
  // Warp/lane IDs.
  const int warp_id = threadIdx.x / WARP_SIZE;
  const int lane_id = threadIdx.x % WARP_SIZE;

  // Shared memory used by this warp.
  volatile int *warp_smem = &s_mem[2*WARP_SIZE*warp_id + lane_id + WARP_SIZE];

  // Copy item to shared memory.
  warp_smem[-WARP_SIZE] = 0;
  warp_smem[         0] = item;

  // Run the scan operation in all warps.
  int my_sum = item;
  #pragma unroll
  for( int offset = 1 ; offset < WARP_SIZE ; offset <<= 1 )
    warp_smem[0] = my_sum += warp_smem[-offset];
  my_sum = warp_smem[-1];

  // Make sure all warps have done their work.
  __syncthreads();
 
  // Some threads in the 1st warp scan the results of the other warps.
  if( warp_id == 0 )
  {
    // The sum of the lane_id-th warp.
    int total_sum = threadIdx.x < NUM_WARPS ? s_mem[2*WARP_SIZE*lane_id + (2*WARP_SIZE-1)] : 0;
    
    // Run the scan.
    warp_smem[0] = total_sum;
    #pragma unroll
    for( int offset = 1 ; offset < NUM_WARPS ; offset <<= 1 )
      warp_smem[0] = total_sum += warp_smem[-offset];
  }
  __syncthreads();

  // Each thread updates its partial scan with its warp sum (exclusive).
  my_sum += s_mem[WARP_SIZE + warp_id-1];
  // Read the total sum of warps total.
  int my_total = s_mem[WARP_SIZE + NUM_WARPS-1];

  // Make sure no one tries to write at my spot :)
  __syncthreads();

  // Return my partial sum and the total.
  return make_int2( my_sum, my_total );
}

template< int BLOCK_DIM >
__global__ void scan_spine_kernel_optimized( int n, int *spine )
{
  __shared__ volatile int s_mem[2*BLOCK_DIM];

  // Each thread reads its item.
  int item = threadIdx.x < n ? spine[threadIdx.x] : 0;

  // Compute the scan on the spine.
  int2 rank_total = scan_block_optimized<BLOCK_DIM>( s_mem, item );
  
  // Store the partial sums.
  if( threadIdx.x < n )
    spine[threadIdx.x] = rank_total.x;
}

template< int BLOCK_DIM >
__global__ void scan_kernel_optimized( int n, const int *in_buffer, int *out_buffer, const int2 *block_ranges, const int *spine )
{
  __shared__ volatile int s_mem[2*BLOCK_DIM];

  // The range of data to work with.
  int2 range = block_ranges[blockIdx.x];

  // My local sum.
  int my_sum = spine[blockIdx.x];

  // Compute the scan per blocks.
  for( int idx = range.x + threadIdx.x ; __syncthreads_or( idx < range.y ) ; idx += BLOCK_DIM )
  {
    // Load my element if I'm in the range.
    int item = idx < range.y ? in_buffer[idx] : 0;

    // Run the scan.
    int2 rank_total = scan_block_optimized<BLOCK_DIM>( s_mem, item );

    // Store my result.
    if( idx < range.y )
    {
      out_buffer[idx] = my_sum + rank_total.x;
      my_sum += rank_total.y;
    }
  }
}

template< int BLOCK_DIM >
int scan_on_gpu_optimized( int n, const int *in_device, int *out_device )
{
  // Compute the size of the grid.
  const int grid_dim    = std::min( BLOCK_DIM, (n + BLOCK_DIM-1) / BLOCK_DIM );
  const int num_threads = BLOCK_DIM * grid_dim;

  // Compute the number of elements per block.
  const int elements_per_block = BLOCK_DIM * ((n + num_threads - 1) / num_threads);

  // Allocate memory for temporary buffers.
  int  *spine = NULL;
  int2 *block_ranges = NULL;

  CUDA_SAFE_CALL( cudaMalloc( (void **) &spine, BLOCK_DIM * sizeof(int) ) );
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

  // First round: Compute a partial sum for all blocks.
  reduce_kernel_optimized<BLOCK_DIM><<<grid_dim, BLOCK_DIM>>>( n, in_device, spine, block_ranges );
  //reduce_kernel<block_dim><<<grid_dim, block_dim>>>( n, in_device, spine, block_ranges );
  CUDA_SAFE_CALL( cudaGetLastError() );

  // Second round: Scan the spine.
  scan_spine_kernel_optimized<BLOCK_DIM><<<1, BLOCK_DIM>>>( grid_dim, spine );
  CUDA_SAFE_CALL( cudaGetLastError() );

  // Second round: Scan the complete array.
  scan_kernel_optimized<BLOCK_DIM><<<grid_dim, BLOCK_DIM>>>( n, in_device, out_device, block_ranges, spine );
  CUDA_SAFE_CALL( cudaGetLastError() );

  // Free temporary memory.
  CUDA_SAFE_CALL( cudaFree( block_ranges ) );
  CUDA_SAFE_CALL( cudaFree( spine ) );

  return 0;
}

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

typedef thrust::device_ptr<int> Iterator;
typedef thrust::pair<Iterator, Iterator> Iterator_pair;

static void validate_results( int n, int *results, int *reference )
{
  std::cout << "Validating results: ";
  Iterator results_begin( results ), results_end( results + n ), reference_begin( reference );
  Iterator_pair res = thrust::mismatch( results_begin, results_end, reference_begin );
  if( res.first != results_end )
  {
    std::cout << std::endl;
    std::cout << "Invalid: value=" << res.first - results_begin << ": found=" << *res.first << " expected=" << *res.second << std::endl;
    return;
  }
  std::cout << "OK" << std::endl;
}

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

// M A I N

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

int main( int, char ** )
{
  const int BLOCK_DIM = 256;
  const int NUM_TESTS = 10;

  // The number of elements in the problem.
  const int N = 512 * 131072;

  std::cout << "Scan " << N << " elements" << std::endl;

  // X and Y on the host (CPU).
  int *a_host = new int[N];
  int *b_host = new int[N];

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Generate data

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  std::cout << "Filling with 1s" << std::endl;

  // Generate pseudo-random data.
  for( int i = 0 ; i < N ; ++i )
    a_host[i] = 1;
  
  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Compute on the CPU using 1 thread

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  std::cout << std::endl;
  std::cout << "Computing on the CPU using 1 CPU thread" << std::endl;
  
  CpuTimer cpu_timer;
  cpu_timer.Start();

  // Calculate the reference to compare with the device result.
  int sum = 0;
  for( int i_test = 0 ; i_test < NUM_TESTS ; ++i_test )
  {
    sum = 0;
    for( int i = 0 ; i < N ; ++i )
    {
      b_host[i] = sum;
      sum += a_host[i];
    }
  }

  cpu_timer.Stop();
  
  std::cout << "  Elapsed time: " << cpu_timer.Elapsed() / NUM_TESTS << "ms" << std::endl;
  
  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Compute on the GPU using Thrust

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // The copy of A on the device (GPU).
  int *a_device = NULL, *b_device = NULL, *c_device = NULL;

  // Allocate A on the device.
  CUDA_SAFE_CALL( cudaMalloc( (void **) &a_device, N*sizeof( int ) ) );
  CUDA_SAFE_CALL( cudaMalloc( (void **) &b_device, N*sizeof( int ) ) );
  CUDA_SAFE_CALL( cudaMalloc( (void **) &c_device, N*sizeof( int ) ) );

  // Copy A from host (CPU) to device (GPU).
  CUDA_SAFE_CALL( cudaMemcpy( a_device, a_host, N*sizeof( int ), cudaMemcpyHostToDevice ) );

  std::cout << std::endl;
  std::cout << "Computing on the GPU using Thrust (transfers excluded)" << std::endl;
  
  GpuTimer gpu_timer;
  gpu_timer.Start();

  // Launch the kernel on the GPU.
  for( int i_test = 0 ; i_test < NUM_TESTS ; ++i_test )
  {
    thrust::exclusive_scan( Iterator(a_device), Iterator(a_device+N), Iterator(b_device) );
  }

  cudaDeviceSynchronize();
  gpu_timer.Stop();
  
  std::cout << "  Elapsed time: " << gpu_timer.Elapsed() / NUM_TESTS << "ms" << std::endl;

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Compute on the GPU

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  std::cout << std::endl;
  std::cout << "Computing on the GPU (transfers excluded)" << std::endl;
  
  gpu_timer.Start();

  // Launch the kernel on the GPU.
  for( int i_test = 0 ; i_test < NUM_TESTS ; ++i_test )
  {
    scan_on_gpu( N, a_device, c_device, BLOCK_DIM );
  }

  gpu_timer.Stop();
  
  std::cout << "  Elapsed time: " << gpu_timer.Elapsed() / NUM_TESTS << "ms" << std::endl;

  // Make sure results are valid.
  validate_results( N, c_device, b_device );
  
  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  // Compute on the GPU (optimized version)

  /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  std::cout << std::endl;
  std::cout << "Computing on the GPU optimized (transfers excluded)" << std::endl;
  
  CUDA_SAFE_CALL( cudaMemset( c_device, 0, N*sizeof( int ) ) );

  gpu_timer.Start();

  // Launch the kernel on the GPU.
  for( int i_test = 0 ; i_test < NUM_TESTS ; ++i_test )
  {
    scan_on_gpu_optimized<BLOCK_DIM>( N, a_device, c_device );
  }

  gpu_timer.Stop();
  
  std::cout << "  Elapsed time: " << gpu_timer.Elapsed() / NUM_TESTS << "ms" << std::endl;

  // Make sure results are valid.
  validate_results( N, c_device, b_device );
  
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

