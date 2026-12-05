// The lab's sample: a kernel, compiled to SASS for one GPU (sm_90) and
// linked against cudart. With no GPU and no driver here it can't launch the
// kernel; it reports what the runtime sees and exits 0.
#include <cstdio>
#include <cuda_runtime.h>

__global__ void saxpy(int n, float a, const float *x, float *y) {
  int i = blockIdx.x * blockDim.x + threadIdx.x;
  if (i < n) y[i] = a * x[i] + y[i];
}

int main() {
  int runtime = 0, driver = 0, devices = 0;
  cudaRuntimeGetVersion(&runtime);
  cudaDriverGetVersion(&driver);
  cudaError_t e = cudaGetDeviceCount(&devices);
  printf("cudart %d, driver %d, devices %d: %s\n", runtime, driver, devices,
         cudaGetErrorString(e));
  return 0;
}
