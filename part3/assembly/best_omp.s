	.file	"best_omp.cpp"
	.text
	.p2align 4,,15
	.type	_Z9transposePKdPdm._omp_fn.0, @function
_Z9transposePKdPdm._omp_fn.0:
.LFB2089:
	.cfi_startproc
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset 6, -16
	movq	%rsp, %rbp
	.cfi_def_cfa_register 6
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	pushq	%rbx
	andq	$-32, %rsp
	subq	$256, %rsp
	.cfi_offset 15, -24
	.cfi_offset 14, -32
	.cfi_offset 13, -40
	.cfi_offset 12, -48
	.cfi_offset 3, -56
	movq	16(%rdi), %rax
	movq	(%rax), %rax
	movq	%rax, 216(%rsp)
	testq	%rax, %rax
	je	.L32
	movq	%rdi, %rbx
	leaq	7(%rax), %r13
	call	omp_get_num_threads
	shrq	$3, %r13
	movslq	%eax, %r12
	call	omp_get_thread_num
	xorl	%edx, %edx
	movslq	%eax, %rcx
	movq	%r13, %rax
	imulq	%r13, %rax
	divq	%r12
	movq	%rax, %rsi
	cmpq	%rdx, %rcx
	jb	.L3
.L18:
	imulq	%rsi, %rcx
	leaq	(%rcx,%rdx), %rax
	leaq	(%rsi,%rax), %rdx
	cmpq	%rdx, %rax
	jnb	.L32
	xorl	%edx, %edx
	movq	8(%rbx), %r11
	movq	(%rbx), %r14
	movq	$0, 48(%rsp)
	divq	%r13
	vmovdqa	.LC0(%rip), %ymm8
	vmovdqa	.LC1(%rip), %ymm6
	salq	$3, %rdx
	leaq	0(,%rax,8), %rcx
	leaq	-1(%rsi), %rax
	movq	%rdx, 184(%rsp)
	movq	216(%rsp), %rdx
	movq	%rax, 24(%rsp)
	leaq	0(,%rdx,8), %rax
	movq	%rdx, %r8
	movq	%rcx, 32(%rsp)
	movq	%rax, 168(%rsp)
	leaq	(%rdx,%rdx,2), %rax
	salq	$4, %rax
	movq	%rax, %rbx
	xorl	%eax, %eax
	salq	$4, %r8
	movq	%rax, %rsi
	cmovs	%rbx, %rax
	cmovns	%rbx, %rsi
	salq	$6, %rdx
	movq	%rax, 192(%rsp)
	leaq	8(%rcx), %rax
	movq	%rdx, %r12
	movq	%rax, 40(%rsp)
	movq	%rsi, 96(%rsp)
	movq	184(%rsp), %rsi
	.p2align 4,,10
	.p2align 3
.L5:
	movq	216(%rsp), %r10
	movq	40(%rsp), %rcx
	movq	32(%rsp), %r13
	cmpq	%r10, %rcx
	movq	%r10, %rax
	movq	%r10, %r9
	cmovbe	%rcx, %rax
	leaq	8(%rsi), %rcx
	cmpq	%r10, %rcx
	movq	%rcx, 56(%rsp)
	cmovbe	%rcx, %r9
	movq	%rax, 160(%rsp)
	movq	%r9, 232(%rsp)
	cmpq	%rax, %r13
	jnb	.L6
	movq	168(%rsp), %rdi
	leaq	2(%rsi), %rax
	movq	%r13, %r15
	vpbroadcastq	184(%rsp), %ymm7
	movq	%rax, 176(%rsp)
	imulq	%r10, %r15
	imulq	%r13, %rdi
	vpaddq	%ymm8, %ymm7, %ymm7
	leaq	(%rsi,%r15), %rdx
	leaq	(%rdi,%r14), %rax
	leaq	(%r14,%rdx,8), %rdx
	movl	$0, %edi
	movq	%rax, 224(%rsp)
	leaq	1(%rsi), %rax
	imulq	%r10, %rax
	movq	%rdx, 240(%rsp)
	leaq	0(%r13,%rax), %rcx
	subq	%r10, %rax
	leaq	(%rax,%r13), %rdx
	movq	$-2, %rax
	salq	$3, %rcx
	subq	%rsi, %rax
	movq	%r8, %rsi
	salq	$3, %rdx
	addq	%r9, %rax
	movq	%rax, 128(%rsp)
	shrq	%rax
	imulq	%rax, %rsi
	testq	%r8, %r8
	cmovs	%rsi, %rdi
	movq	%rdi, 200(%rsp)
	movl	$0, %edi
	cmovs	%rdi, %rsi
	leaq	1(%rax), %rdi
	leaq	1(%rax,%rax), %rax
	movq	%rdi, 88(%rsp)
	movq	%rsi, 208(%rsp)
	movq	%rdi, %rsi
	andq	$-4, %rdi
	shrq	$2, %rsi
	movq	%rdi, 80(%rsp)
	movq	%rsi, 248(%rsp)
	leaq	(%rdi,%rdi), %rsi
	movq	184(%rsp), %rdi
	movq	%rax, 120(%rsp)
	leaq	2(%r9), %rax
	addq	%rsi, %rdi
	movq	%rax, 112(%rsp)
	addq	176(%rsp), %rsi
	movq	%rdi, 72(%rsp)
	movq	72(%rsp), %rax
	movq	%rsi, %rdi
	leaq	2(%rdi), %r9
	movq	%rsi, 152(%rsp)
	movq	%r13, %rsi
	imulq	%r10, %rax
	movq	%r9, 144(%rsp)
	movq	%rax, 64(%rsp)
	movq	%r10, %rax
	imulq	%r9, %r10
	imulq	%rdi, %rax
	movq	224(%rsp), %rdi
	movq	%r10, 104(%rsp)
	movq	%rax, 136(%rsp)
	.p2align 4,,10
	.p2align 3
.L11:
	movq	176(%rsp), %r9
	cmpq	%r9, 232(%rsp)
	jb	.L35
	movq	96(%rsp), %r13
	movq	192(%rsp), %r9
	movq	184(%rsp), %rax
	leaq	0(%r13,%rcx), %r10
	addq	%rdx, %r9
	addq	%r15, %rax
	addq	120(%rsp), %rax
	cmpq	%r9, %r10
	movq	192(%rsp), %r10
	setl	%r9b
	addq	%rdx, %r13
	leaq	(%r14,%rax,8), %rax
	addq	%rcx, %r10
	movq	%rax, 224(%rsp)
	movq	240(%rsp), %rax
	cmpq	%r10, %r13
	setl	%r10b
	orl	%r10d, %r9d
	cmpq	$1, 112(%rsp)
	seta	%r10b
	cmpq	$15, 128(%rsp)
	seta	%r13b
	andl	%r13d, %r10d
	movq	200(%rsp), %r13
	andl	%r10d, %r9d
	movq	208(%rsp), %r10
	addq	%rcx, %r10
	addq	%r11, %r10
	cmpq	%r10, %rax
	seta	%r10b
	addq	%rcx, %r13
	addq	%r11, %r13
	cmpq	%r13, 224(%rsp)
	setb	%r13b
	orl	%r13d, %r10d
	testb	%r10b, %r9b
	je	.L13
	movq	200(%rsp), %r9
	addq	%rdx, %r9
	addq	%r11, %r9
	cmpq	%r9, 224(%rsp)
	movq	208(%rsp), %r9
	setb	%r10b
	addq	%rdx, %r9
	addq	%r11, %r9
	cmpq	%r9, %rax
	seta	%r9b
	orb	%r9b, %r10b
	je	.L13
	vmovdqa	%ymm7, %ymm4
	leaq	(%rdx,%r11), %r10
	leaq	(%rcx,%r11), %r9
	xorl	%r13d, %r13d
	jmp	.L14
	.p2align 4,,10
	.p2align 3
.L20:
	vmovdqa	%ymm5, %ymm4
.L14:
	vmovupd	(%rax), %ymm1
	vmovupd	32(%rax), %ymm0
	vpaddq	%ymm6, %ymm4, %ymm5
	incq	%r13
	addq	$64, %rax
	vmovlpd	%xmm1, (%r10)
	vmovapd	%xmm1, %xmm3
	vextractf128	$0x1, %ymm1, %xmm1
	vmovapd	%xmm0, %xmm2
	vmovlpd	%xmm1, (%r10,%r8)
	vmovlpd	%xmm0, (%r10,%r8,2)
	vextractf128	$0x1, %ymm0, %xmm0
	vmovlpd	%xmm0, (%r10,%rbx)
	addq	%r12, %r10
	vmovhpd	%xmm3, (%r9)
	vmovhpd	%xmm1, (%r9,%r8)
	vmovhpd	%xmm2, (%r9,%r8,2)
	vmovhpd	%xmm0, (%r9,%rbx)
	addq	%r12, %r9
	cmpq	%r13, 248(%rsp)
	ja	.L20
	vextracti128	$0x1, %ymm4, %xmm4
	movq	80(%rsp), %r10
	vpextrq	$1, %xmm4, %rax
	cmpq	%r10, 88(%rsp)
	je	.L7
	movq	72(%rsp), %rax
	movq	64(%rsp), %r10
	movq	232(%rsp), %r13
	addq	%r15, %rax
	leaq	(%r10,%rsi), %r9
	vmovsd	(%r14,%rax,8), %xmm0
	vmovsd	%xmm0, (%r11,%r9,8)
	vmovsd	8(%r14,%rax,8), %xmm0
	movq	216(%rsp), %rax
	leaq	(%rax,%rsi), %r9
	leaq	(%r9,%r10), %rax
	vmovsd	%xmm0, (%r11,%rax,8)
	movq	144(%rsp), %rax
	cmpq	%rax, %r13
	jb	.L21
	movq	152(%rsp), %r10
	leaq	(%r10,%r15), %rax
	movq	136(%rsp), %r10
	vmovsd	(%r14,%rax,8), %xmm0
	addq	%rsi, %r10
	vmovsd	%xmm0, (%r11,%r10,8)
	vmovsd	8(%r14,%rax,8), %xmm0
	movq	136(%rsp), %rax
	movq	152(%rsp), %r10
	addq	%r9, %rax
	vmovsd	%xmm0, (%r11,%rax,8)
	leaq	4(%r10), %rax
	cmpq	%rax, %r13
	jb	.L22
	movq	144(%rsp), %r10
	movq	104(%rsp), %r13
	addq	104(%rsp), %r9
	addq	%r15, %r10
	addq	%rsi, %r13
	vmovsd	(%r14,%r10,8), %xmm0
	vmovsd	%xmm0, (%r11,%r13,8)
	vmovsd	8(%r14,%r10,8), %xmm0
	vmovsd	%xmm0, (%r11,%r9,8)
.L7:
	cmpq	%rax, 232(%rsp)
	jbe	.L12
	movq	216(%rsp), %r13
	leaq	(%rax,%r15), %r10
	vmovsd	(%r14,%r10,8), %xmm0
	movq	%r13, %r9
	imulq	%rax, %r9
	incq	%rax
	leaq	(%r9,%rsi), %r10
	vmovsd	%xmm0, (%r11,%r10,8)
	cmpq	%rax, 232(%rsp)
	jbe	.L12
	addq	%r15, %rax
	vmovsd	(%r14,%rax,8), %xmm0
	leaq	0(%r13,%rsi), %rax
	addq	%rax, %r9
	vmovsd	%xmm0, (%r11,%r9,8)
.L12:
	movq	168(%rsp), %rax
	incq	%rsi
	addq	$8, %rcx
	addq	$8, %rdx
	addq	216(%rsp), %r15
	addq	%rax, 240(%rsp)
	addq	%rax, %rdi
	cmpq	160(%rsp), %rsi
	jne	.L11
.L6:
	movq	24(%rsp), %rdx
	cmpq	%rdx, 48(%rsp)
	je	.L31
	movq	56(%rsp), %rcx
	cmpq	%rcx, 216(%rsp)
	jbe	.L36
.L9:
	movq	56(%rsp), %rax
	incq	48(%rsp)
	movq	%rax, 184(%rsp)
	movq	%rax, %rsi
	jmp	.L5
.L31:
	vzeroupper
.L32:
	leaq	-40(%rbp), %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	.cfi_remember_state
	.cfi_def_cfa 7, 8
	ret
	.p2align 4,,10
	.p2align 3
.L13:
	.cfi_restore_state
	leaq	(%r11,%rdx), %r9
	movq	%rdx, 224(%rsp)
	movq	176(%rsp), %rax
	movq	216(%rsp), %r13
	movq	232(%rsp), %rdx
	jmp	.L17
	.p2align 4,,10
	.p2align 3
.L37:
	movq	%r10, %rax
.L17:
	vmovsd	-16(%rdi,%rax,8), %xmm0
	leaq	2(%rax), %r10
	vmovsd	%xmm0, (%r9)
	vmovsd	-8(%rdi,%rax,8), %xmm0
	vmovsd	%xmm0, (%r9,%r13,8)
	addq	%r8, %r9
	cmpq	%r10, %rdx
	jnb	.L37
	movq	224(%rsp), %rdx
	jmp	.L7
	.p2align 4,,10
	.p2align 3
.L35:
	movq	184(%rsp), %rax
	jmp	.L7
.L21:
	movq	152(%rsp), %rax
	jmp	.L7
.L22:
	movq	144(%rsp), %rax
	jmp	.L7
.L36:
	movq	$0, 56(%rsp)
	movq	40(%rsp), %rax
	movq	%rax, 32(%rsp)
	addq	$8, %rax
	movq	%rax, 40(%rsp)
	jmp	.L9
.L3:
	incq	%rsi
	xorl	%edx, %edx
	jmp	.L18
	.cfi_endproc
.LFE2089:
	.size	_Z9transposePKdPdm._omp_fn.0, .-_Z9transposePKdPdm._omp_fn.0
	.section	.rodata.str1.8,"aMS",@progbits,1
	.align 8
.LC2:
	.string	"generated kernel t1_b8_u2_ompcollapse: levels=1 B1=8 unroll=2 (explicit) omp=collapse"
	.text
	.p2align 4,,15
	.globl	hw5_kernel_description
	.type	hw5_kernel_description, @function
hw5_kernel_description:
.LFB1634:
	.cfi_startproc
	movl	$.LC2, %eax
	ret
	.cfi_endproc
.LFE1634:
	.size	hw5_kernel_description, .-hw5_kernel_description
	.p2align 4,,15
	.globl	_Z9transposePKdPdm
	.type	_Z9transposePKdPdm, @function
_Z9transposePKdPdm:
.LFB1635:
	.cfi_startproc
	subq	$56, %rsp
	.cfi_def_cfa_offset 64
	vmovq	%rdi, %xmm1
	xorl	%ecx, %ecx
	movl	$_Z9transposePKdPdm._omp_fn.0, %edi
	movq	%rdx, 8(%rsp)
	vpinsrq	$1, %rsi, %xmm1, %xmm0
	leaq	8(%rsp), %rax
	xorl	%edx, %edx
	leaq	16(%rsp), %rsi
	vmovaps	%xmm0, 16(%rsp)
	movq	%rax, 32(%rsp)
	call	GOMP_parallel
	addq	$56, %rsp
	.cfi_def_cfa_offset 8
	ret
	.cfi_endproc
.LFE1635:
	.size	_Z9transposePKdPdm, .-_Z9transposePKdPdm
	.section	.rodata.cst32,"aM",@progbits,32
	.align 32
.LC0:
	.quad	2
	.quad	4
	.quad	6
	.quad	8
	.align 32
.LC1:
	.quad	8
	.quad	8
	.quad	8
	.quad	8
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
