	.file	"transpose.cpp"
	.text
	.p2align 4,,15
	.globl	_Z9transposePKdPdm
	.type	_Z9transposePKdPdm, @function
_Z9transposePKdPdm:
.LFB1351:
	.cfi_startproc
	testq	%rdx, %rdx
	je	.L33
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset 6, -16
	movq	%rdx, %rcx
	leaq	-1(%rdx), %rax
	movq	%rdx, %r11
	andq	$-4, %rcx
	leaq	(%rdx,%rdx,2), %r10
	leaq	0(,%rdx,8), %r8
	salq	$5, %r11
	salq	$3, %r10
	movq	%rsp, %rbp
	.cfi_def_cfa_register 6
	pushq	%r15
	.cfi_offset 15, -24
	movq	%rdx, %r15
	pushq	%r14
	shrq	$2, %r15
	pushq	%r13
	salq	$5, %r15
	.cfi_offset 14, -32
	.cfi_offset 13, -40
	xorl	%r13d, %r13d
	pushq	%r12
	.cfi_offset 12, -48
	movq	%rdi, %r12
	pushq	%rbx
	.cfi_offset 3, -56
	xorl	%ebx, %ebx
	andq	$-32, %rsp
	movq	%rax, -8(%rsp)
	movq	%rcx, -16(%rsp)
	.p2align 4,,10
	.p2align 3
.L6:
	cmpq	$2, -8(%rsp)
	jbe	.L7
	leaq	-32(%r15), %r9
	leaq	(%rsi,%rbx,8), %rax
	movq	%r12, %rcx
	shrq	$5, %r9
	leaq	(%r15,%r12), %r14
	incq	%r9
	andl	$3, %r9d
	je	.L4
	cmpq	$1, %r9
	je	.L21
	cmpq	$2, %r9
	je	.L22
	vmovupd	(%r12), %ymm0
	leaq	32(%r12), %rcx
	vextractf128	$0x1, %ymm0, %xmm2
	vmovlpd	%xmm0, (%rax)
	vmovhpd	%xmm0, (%rax,%r8)
	vmovlpd	%xmm2, (%rax,%r8,2)
	vmovhpd	%xmm2, (%rax,%r10)
	addq	%r11, %rax
.L22:
	vmovupd	(%rcx), %ymm3
	addq	$32, %rcx
	vextractf128	$0x1, %ymm3, %xmm5
	vmovlpd	%xmm3, (%rax)
	vmovhpd	%xmm3, (%rax,%r8)
	vmovlpd	%xmm5, (%rax,%r8,2)
	vmovhpd	%xmm5, (%rax,%r10)
	addq	%r11, %rax
.L21:
	vmovupd	(%rcx), %ymm6
	addq	$32, %rcx
	vextractf128	$0x1, %ymm6, %xmm8
	vmovlpd	%xmm6, (%rax)
	vmovhpd	%xmm6, (%rax,%r8)
	vmovlpd	%xmm8, (%rax,%r8,2)
	vmovhpd	%xmm8, (%rax,%r10)
	addq	%r11, %rax
	cmpq	%r14, %rcx
	je	.L28
.L4:
	vmovupd	(%rcx), %ymm9
	subq	$-128, %rcx
	vextractf128	$0x1, %ymm9, %xmm11
	vmovlpd	%xmm9, (%rax)
	vmovhpd	%xmm9, (%rax,%r8)
	vmovlpd	%xmm11, (%rax,%r8,2)
	vmovhpd	%xmm11, (%rax,%r10)
	vmovupd	-96(%rcx), %ymm12
	addq	%r11, %rax
	vextractf128	$0x1, %ymm12, %xmm14
	vmovlpd	%xmm12, (%rax)
	vmovhpd	%xmm12, (%rax,%r8)
	vmovlpd	%xmm14, (%rax,%r8,2)
	vmovhpd	%xmm14, (%rax,%r10)
	vmovupd	-64(%rcx), %ymm15
	addq	%r11, %rax
	vextractf128	$0x1, %ymm15, %xmm1
	vmovlpd	%xmm15, (%rax)
	vmovhpd	%xmm15, (%rax,%r8)
	vmovlpd	%xmm1, (%rax,%r8,2)
	vmovhpd	%xmm1, (%rax,%r10)
	vmovupd	-32(%rcx), %ymm2
	addq	%r11, %rax
	vextractf128	$0x1, %ymm2, %xmm4
	vmovlpd	%xmm2, (%rax)
	vmovhpd	%xmm2, (%rax,%r8)
	vmovlpd	%xmm4, (%rax,%r8,2)
	vmovhpd	%xmm4, (%rax,%r10)
	addq	%r11, %rax
	cmpq	%r14, %rcx
	jne	.L4
.L28:
	movq	-16(%rsp), %rax
	cmpq	%rdx, %rax
	je	.L5
.L3:
	movq	%rdx, %rcx
	leaq	(%rax,%r13), %r14
	imulq	%rax, %rcx
	vmovsd	(%rdi,%r14,8), %xmm5
	leaq	(%rcx,%rbx), %r9
	vmovsd	%xmm5, (%rsi,%r9,8)
	leaq	1(%rax), %r9
	cmpq	%r9, %rdx
	jbe	.L5
	addq	%r13, %r9
	addq	%rdx, %rcx
	addq	$2, %rax
	vmovsd	(%rdi,%r9,8), %xmm6
	addq	%rbx, %rcx
	vmovsd	%xmm6, (%rsi,%rcx,8)
	cmpq	%rax, %rdx
	jbe	.L5
	addq	%r13, %rax
	addq	%rdx, %rcx
	vmovsd	(%rdi,%rax,8), %xmm7
	vmovsd	%xmm7, (%rsi,%rcx,8)
.L5:
	incq	%rbx
	addq	%rdx, %r13
	addq	%r8, %r12
	cmpq	%rbx, %rdx
	jne	.L6
	vzeroupper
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
.L7:
	.cfi_restore_state
	xorl	%eax, %eax
	jmp	.L3
.L33:
	.cfi_def_cfa 7, 8
	.cfi_restore 3
	.cfi_restore 6
	.cfi_restore 12
	.cfi_restore 13
	.cfi_restore 14
	.cfi_restore 15
	ret
	.cfi_endproc
.LFE1351:
	.size	_Z9transposePKdPdm, .-_Z9transposePKdPdm
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
