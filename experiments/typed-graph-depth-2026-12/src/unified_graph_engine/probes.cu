#include <cuda_runtime.h>

// Each row is [start, first operand, second operand] in units of one ULP
// immediately below 2^24. Do not contract or reassociate the additions.
__global__ void serial_pair(const int* inputs, int* output, int n) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= n) return;
    const int* p = inputs + 3*i;
    float a = __fadd_rn(float(p[0]),float(p[1]));
    output[i] = __float2int_rn(__fadd_rn(a,float(p[2])));
}

extern "C" int serial(const int* x, int* out, int n, cudaStream_t stream) {
    serial_pair<<<(n+255)/256,256,0,stream>>>(x,out,n);
    return int(cudaGetLastError());
}

// Integer multiplication for path counts, Walsh transforms and sparse widths.
// The host checks the signed 32-bit bound before launch.
__global__ void product(const int* a, const int* b, int* out, int m, int k, int n) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= m*n) return;
    int total=0;
    for (int j=0; j<k; ++j) total += a[(i/n)*k+j] * b[j*n+i%n];
    out[i]=total;
}
extern "C" int exact(const int* a,const int* b,int* out,int m,int k,int n,cudaStream_t stream) {
    product<<<(m*n+255)/256,256,0,stream>>>(a,b,out,m,k,n);
    return int(cudaGetLastError());
}
