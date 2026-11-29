	.file	"best_2level.cpp"
	.text
	.section	.rodata.str1.8,"aMS",@progbits,1
	.align 8
.LC0:
	.string	"generated kernel t2_b256x8_u1: levels=2 B1=256 B2=8 unroll=1 (explicit) omp=none"
	.text
	.p2align 4,,15
	.globl	hw5_kernel_description
	.type	hw5_kernel_description, @function
hw5_kernel_description:
.LFB1634:
	.cfi_startproc
	movl	$.LC0, %eax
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
	subq	$136, %rsp
	.cfi_offset 15, -24
	.cfi_offset 14, -32
	.cfi_offset 13, -40
	.cfi_offset 12, -48
	.cfi_offset 3, -56
	movq	%rdx, 128(%rsp)
	testq	%rdx, %rdx
	je	.L25
	movq	%rdi, %r12
	movq	%rdx, %rdi
	leaq	(%rdx,%rdx,2), %rax
	movq	%rdx, %r15
	salq	$11, %rdi
	salq	$5, %r15
	leaq	0(,%rax,8), %r13
	movq	$0, -88(%rsp)
	movq	%rdi, -80(%rsp)
	movq	%rdx, %rdi
	leaq	0(,%rdx,8), %r14
	movq	%r13, %rax
	salq	$8, %rdi
	movq	%r12, -72(%rsp)
	movq	%r15, %r13
	movq	%rax, %rbx
	movq	%rdi, -112(%rsp)
	movq	%rdx, %rdi
	movq	%r14, %r15
	movq	%r12, %r14
	movq	$0, -24(%rsp)
	salq	$6, %rdi
	movq	%rsi, %r12
	movq	%rdi, 8(%rsp)
.L18:
	movq	-24(%rsp), %rsi
	movq	128(%rsp), %rax
	leaq	256(%rsi), %rdi
	cmpq	%rax, %rdi
	movq	%rdi, -96(%rsp)
	cmovbe	%rdi, %rax
	movq	%rax, -40(%rsp)
	cmpq	%rsi, %rax
	jbe	.L5
	movq	-72(%rsp), %rax
	movq	%r12, -64(%rsp)
	movq	$0, -16(%rsp)
	movq	%rax, -56(%rsp)
.L17:
	movq	-16(%rsp), %rsi
	movq	128(%rsp), %rax
	leaq	256(%rsi), %rdi
	cmpq	%rax, %rdi
	movq	%rdi, -104(%rsp)
	cmovbe	%rdi, %rax
	movq	%rax, 40(%rsp)
	cmpq	%rsi, %rax
	jbe	.L6
	movq	-88(%rsp), %rax
	movq	%rax, -8(%rsp)
	movq	-56(%rsp), %rax
	movq	%rax, -48(%rsp)
	movq	-24(%rsp), %rax
	movq	%rax, (%rsp)
	movq	-64(%rsp), %rax
	subq	$64, %rax
	movq	%rax, -120(%rsp)
.L8:
	movq	(%rsp), %rsi
	movq	-40(%rsp), %rax
	leaq	8(%rsi), %rdi
	cmpq	%rax, %rdi
	movq	%rdi, -32(%rsp)
	cmovbe	%rdi, %rax
	movq	%rax, 96(%rsp)
	cmpq	%rax, %rsi
	jnb	.L10
	movq	-120(%rsp), %rax
	leaq	(%rax,%rdi,8), %rax
	movq	%rax, 24(%rsp)
	movq	-48(%rsp), %rax
	movq	%rax, 16(%rsp)
	movq	-16(%rsp), %rax
	.p2align 4,,10
	.p2align 3
.L11:
	movq	40(%rsp), %r11
	leaq	8(%rax), %rdi
	movq	%rdi, 32(%rsp)
	cmpq	%r11, %rdi
	cmovbe	%rdi, %r11
	cmpq	%r11, %rax
	jnb	.L15
	movq	%rax, %rdx
	movq	%r11, %rsi
	movq	16(%rsp), %r8
	movq	24(%rsp), %r9
	subq	%rax, %rsi
	notq	%rdx
	leaq	(%rdx,%r11), %rdi
	movq	%rsi, %rdx
	movq	%rsi, 104(%rsp)
	andq	$-4, %rsi
	shrq	$2, %rdx
	movq	%rsi, 112(%rsp)
	salq	$5, %rdx
	cmpq	$2, %rdi
	movq	%rdi, 120(%rsp)
	movq	%rdx, 88(%rsp)
	leaq	(%rsi,%rax), %rdx
	cmova	%rdx, %rax
	movq	%rax, %rsi
	movq	%rax, 72(%rsp)
	movq	128(%rsp), %rax
	leaq	1(%rsi), %r10
	movq	%rax, %rdi
	imulq	%rsi, %rdi
	addq	$2, %rsi
	movq	%rsi, 56(%rsp)
	movq	(%rsp), %rsi
	movq	%rdi, 80(%rsp)
	addq	%rax, %rdi
	addq	%rdi, %rax
	movq	%rdi, 64(%rsp)
	movq	-8(%rsp), %rdi
	movq	%rax, 48(%rsp)
	.p2align 4,,10
	.p2align 3
.L16:
	cmpq	$2, 120(%rsp)
	jbe	.L12
	movq	88(%rsp), %rax
	movq	%r8, %rdx
	leaq	(%rax,%r8), %rcx
	movq	%r9, %rax
	.p2align 4,,10
	.p2align 3
.L13:
	vmovupd	(%rdx), %ymm0
	addq	$32, %rdx
	vmovlpd	%xmm0, (%rax)
	vmovhpd	%xmm0, (%rax,%r15)
	vextractf128	$0x1, %ymm0, %xmm0
	vmovlpd	%xmm0, (%rax,%r15,2)
	vmovhpd	%xmm0, (%rax,%rbx)
	addq	%r13, %rax
	cmpq	%rcx, %rdx
	jne	.L13
	movq	104(%rsp), %rcx
	cmpq	%rcx, 112(%rsp)
	je	.L14
.L12:
	movq	72(%rsp), %rcx
	movq	80(%rsp), %rax
	leaq	(%rcx,%rdi), %rdx
	addq	%rsi, %rax
	vmovsd	(%r14,%rdx,8), %xmm0
	vmovsd	%xmm0, (%r12,%rax,8)
	cmpq	%r11, %r10
	jnb	.L14
	movq	64(%rsp), %rax
	leaq	(%r10,%rdi), %rdx
	movq	56(%rsp), %rcx
	vmovsd	(%r14,%rdx,8), %xmm0
	addq	%rsi, %rax
	vmovsd	%xmm0, (%r12,%rax,8)
	cmpq	%rcx, %r11
	jbe	.L14
	movq	48(%rsp), %rax
	leaq	(%rcx,%rdi), %rdx
	vmovsd	(%r14,%rdx,8), %xmm0
	addq	%rsi, %rax
	vmovsd	%xmm0, (%r12,%rax,8)
.L14:
	incq	%rsi
	addq	128(%rsp), %rdi
	addq	$8, %r9
	addq	%r15, %r8
	cmpq	96(%rsp), %rsi
	jne	.L16
.L15:
	movq	8(%rsp), %rdi
	addq	$64, 16(%rsp)
	addq	%rdi, 24(%rsp)
	movq	32(%rsp), %rax
	cmpq	40(%rsp), %rax
	jb	.L11
.L10:
	movq	8(%rsp), %rdi
	movq	-32(%rsp), %rax
	addq	%rdi, -48(%rsp)
	movq	-40(%rsp), %rdi
	addq	%r15, -8(%rsp)
	movq	%rax, (%rsp)
	cmpq	%rdi, %rax
	jb	.L8
.L6:
	movq	-80(%rsp), %rdi
	movq	-104(%rsp), %rax
	addq	%rdi, -64(%rsp)
	movq	128(%rsp), %rdi
	addq	$2048, -56(%rsp)
	movq	%rax, -16(%rsp)
	cmpq	%rdi, %rax
	jb	.L17
.L5:
	movq	-80(%rsp), %rdi
	movq	-96(%rsp), %rax
	addq	%rdi, -72(%rsp)
	movq	128(%rsp), %rdi
	movq	-112(%rsp), %rsi
	movq	%rax, -24(%rsp)
	addq	%rsi, -88(%rsp)
	cmpq	%rdi, %rax
	jb	.L18
	vzeroupper
.L25:
	leaq	-40(%rbp), %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	.cfi_def_cfa 7, 8
	ret
	.cfi_endproc
.LFE1635:
	.size	_Z9transposePKdPdm, .-_Z9transposePKdPdm
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
