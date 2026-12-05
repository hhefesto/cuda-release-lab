// The GPU probe: one saxpy, built twice per toolkit by nix/gpu.nix:
//   sass  carries SASS for the GPUs we rent (sm_75..sm_89), no PTX;
//   ptx   carries only PTX (compute_75), so the driver must JIT-compile it.
// NVIDIA's rules (spec/Release.bend, R.compat) say what each does on a
// driver: full runs both, minor runs sass and refuses ptx (PTX newer than
// the driver), refused runs neither. The probe only reports; `crl gpu`
// (Bend) compares. Output: one "key<TAB>value" per line.
#include <cstdio>
#include <cuda_runtime.h>

#ifndef VARIANT
#define VARIANT "unknown"
#endif

__global__ void saxpy(int n, float a, const float *x, float *y) {
  int i = blockIdx.x * blockDim.x + threadIdx.x;
  if (i < n) y[i] = a * x[i] + y[i];
}

static int report(const char *step, cudaError_t e) {
  printf("step\t%s\t%d\t%s\n", step, (int)e, cudaGetErrorName(e));
  return e == cudaSuccess;
}

int main() {
  int rt = 0, dv = 0, n = 0;
  cudaRuntimeGetVersion(&rt);
  cudaDriverGetVersion(&dv);
  printf("variant\t%s\n", VARIANT);
  printf("cudart\t%d\n", rt);
  printf("driver_api\t%d\n", dv);
  if (!report("count", cudaGetDeviceCount(&n))) { printf("result\trefused\n"); return 0; }
  printf("devices\t%d\n", n);
  if (n == 0) { printf("result\tno-gpu\n"); return 0; }
  cudaDeviceProp p;
  cudaGetDeviceProperties(&p, 0);
  printf("gpu\t%s\n", p.name);
  printf("sm\t%d%d\n", p.major, p.minor);

  const int N = 1 << 20;
  float *x, *y;
  if (!report("malloc", cudaMallocManaged(&x, N * sizeof(float)))) { printf("result\trefused\n"); return 0; }
  cudaMallocManaged(&y, N * sizeof(float));
  for (int i = 0; i < N; i++) { x[i] = (float)i; y[i] = 1.0f; }
  saxpy<<<(N + 255) / 256, 256>>>(N, 2.0f, x, y);
  if (!report("launch", cudaGetLastError())) { printf("result\tlaunch-refused\n"); return 0; }
  if (!report("sync", cudaDeviceSynchronize())) { printf("result\tlaunch-refused\n"); return 0; }
  int bad = 0;
  for (int i = 0; i < N; i++) if (y[i] != 2.0f * (float)i + 1.0f) bad++;
  printf("wrong\t%d\n", bad);
  printf("result\t%s\n", bad == 0 ? "ran" : "wrong");
  return 0;
}
