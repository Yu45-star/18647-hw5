	.file	"best_1level.cpp"
	.text
	.section	.rodata.str1.8,"aMS",@progbits,1
	.align 8
.LC0:
	.string	"generated kernel t1_b8_u1: levels=1 B1=8 unroll=1 (explicit) omp=none"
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
	testq	%rdx, %rdx
	je	.L21
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset 6, -16
	movq	%rdx, %rax
	salq	$6, %rax
	movq	%rsp, %rbp
	.cfi_def_cfa_register 6
	pushq	%r15
	pushq	%r14
	.cfi_offset 15, -24
	.cfi_offset 14, -32
	movq	%rdx, %r14
	pushq	%r13
	salq	$5, %r14
	pushq	%r12
	.cfi_offset 13, -40
	.cfi_offset 12, -48
	leaq	0(,%rdx,8), %r12
	pushq	%rbx
	movq	%r12, %r15
	movq	%rsi, %r12
	andq	$-32, %rsp
	subq	$40, %rsp
	.cfi_offset 3, -56
	movq	%rax, -80(%rsp)
	leaq	(%rdx,%rdx,2), %rax
	movq	%rdi, -104(%rsp)
	leaq	0(,%rax,8), %r13
	movq	%rsi, -112(%rsp)
	movq	%r13, %rbx
	movq	%r14, %r13
	movq	%rdi, %r14
	movq	$0, -96(%rsp)
	movq	$0, -88(%rsp)
	movq	%rdx, 32(%rsp)
.L12:
	movq	-88(%rsp), %rdi
	movq	32(%rsp), %rax
	leaq	8(%rdi), %rsi
	cmpq	%rax, %rsi
	movq	%rsi, -120(%rsp)
	cmovbe	%rsi, %rax
	movq	%rax, 16(%rsp)
	cmpq	%rdi, %rax
	jbe	.L5
	movq	-112(%rsp), %rax
	movq	%rax, -72(%rsp)
	movq	-104(%rsp), %rax
	movq	%rax, -64(%rsp)
	xorl	%eax, %eax
	.p2align 4,,10
	.p2align 3
.L6:
	movq	32(%rsp), %rsi
	leaq	8(%rax), %rdi
	movq	%rdi, -56(%rsp)
	cmpq	%rsi, %rdi
	movq	%rsi, %r11
	cmovbe	%rdi, %r11
	cmpq	%rax, %r11
	jbe	.L7
	movq	%rax, %rdx
	movq	%r11, %rdi
	movq	-72(%rsp), %r9
	movq	-64(%rsp), %r8
	subq	%rax, %rdi
	notq	%rdx
	leaq	(%rdx,%r11), %rcx
	movq	%rdi, %rdx
	movq	%rdi, (%rsp)
	andq	$-4, %rdi
	shrq	$2, %rdx
	movq	%rdi, 8(%rsp)
	salq	$5, %rdx
	cmpq	$2, %rcx
	movq	%rcx, 24(%rsp)
	movq	%rdx, -8(%rsp)
	leaq	(%rdi,%rax), %rdx
	cmova	%rdx, %rax
	movq	%rax, %rdi
	movq	%rax, -24(%rsp)
	imulq	%rsi, %rax
	leaq	1(%rdi), %r10
	addq	$2, %rdi
	movq	%rdi, -40(%rsp)
	movq	-96(%rsp), %rdi
	movq	%rax, -16(%rsp)
	addq	%rsi, %rax
	addq	%rax, %rsi
	movq	%rax, -32(%rsp)
	movq	%rsi, -48(%rsp)
	movq	-88(%rsp), %rsi
	.p2align 4,,10
	.p2align 3
.L11:
	cmpq	$2, 24(%rsp)
	jbe	.L8
	movq	-8(%rsp), %rax
	movq	%r8, %rdx
	leaq	(%rax,%r8), %rcx
	movq	%r9, %rax
	.p2align 4,,10
	.p2align 3
.L9:
	vmovupd	(%rdx), %ymm0
	addq	$32, %rdx
	vmovlpd	%xmm0, (%rax)
	vmovhpd	%xmm0, (%rax,%r15)
	vextractf128	$0x1, %ymm0, %xmm0
	vmovlpd	%xmm0, (%rax,%r15,2)
	vmovhpd	%xmm0, (%rax,%rbx)
	addq	%r13, %rax
	cmpq	%rcx, %rdx
	jne	.L9
	movq	(%rsp), %rcx
	cmpq	%rcx, 8(%rsp)
	je	.L10
.L8:
	movq	-24(%rsp), %rcx
	movq	-16(%rsp), %rax
	leaq	(%rcx,%rdi), %rdx
	addq	%rsi, %rax
	vmovsd	(%r14,%rdx,8), %xmm0
	vmovsd	%xmm0, (%r12,%rax,8)
	cmpq	%r11, %r10
	jnb	.L10
	movq	-32(%rsp), %rax
	leaq	(%r10,%rdi), %rdx
	movq	-40(%rsp), %rcx
	vmovsd	(%r14,%rdx,8), %xmm0
	addq	%rsi, %rax
	vmovsd	%xmm0, (%r12,%rax,8)
	cmpq	%rcx, %r11
	jbe	.L10
	movq	-48(%rsp), %rax
	leaq	(%rcx,%rdi), %rdx
	vmovsd	(%r14,%rdx,8), %xmm0
	addq	%rsi, %rax
	vmovsd	%xmm0, (%r12,%rax,8)
.L10:
	incq	%rsi
	addq	32(%rsp), %rdi
	addq	%r15, %r8
	addq	$8, %r9
	cmpq	%rsi, 16(%rsp)
	jne	.L11
.L7:
	movq	-80(%rsp), %rsi
	addq	$64, -64(%rsp)
	addq	%rsi, -72(%rsp)
	movq	-56(%rsp), %rax
	cmpq	32(%rsp), %rax
	jb	.L6
.L5:
	movq	-80(%rsp), %rsi
	movq	-120(%rsp), %rax
	addq	%rsi, -104(%rsp)
	movq	32(%rsp), %rsi
	addq	$64, -112(%rsp)
	addq	%r15, -96(%rsp)
	movq	%rax, -88(%rsp)
	cmpq	%rsi, %rax
	jb	.L12
	vzeroupper
	leaq	-40(%rbp), %rsp
	popq	%rbx
	popq	%r12
	popq	%r13
	popq	%r14
	popq	%r15
	popq	%rbp
	.cfi_def_cfa 7, 8
	ret
.L21:
	.cfi_restore 3
	.cfi_restore 6
	.cfi_restore 12
	.cfi_restore 13
	.cfi_restore 14
	.cfi_restore 15
	ret
	.cfi_endproc
.LFE1635:
	.size	_Z9transposePKdPdm, .-_Z9transposePKdPdm
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
