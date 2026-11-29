	.file	"transpose.cpp"
	.text
	.p2align 4,,15
	.globl	_Z9transposePKdPdm
	.type	_Z9transposePKdPdm, @function
_Z9transposePKdPdm:
.LFB1351:
	.cfi_startproc
	testq	%rdx, %rdx
	je	.L15
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset 6, -16
	movq	%rdx, %rcx
	movq	%rdx, %r10
	leaq	(%rdx,%rdx,2), %r9
	shrq	$2, %rcx
	leaq	0(,%rdx,8), %rax
	salq	$5, %r10
	xorl	%r11d, %r11d
	salq	$5, %rcx
	salq	$3, %r9
	movq	%rsp, %rbp
	.cfi_def_cfa_register 6
	pushq	%r15
	pushq	%r14
	pushq	%r13
	.cfi_offset 15, -24
	.cfi_offset 14, -32
	.cfi_offset 13, -40
	movq	%rdx, %r13
	pushq	%r12
	andq	$-4, %r13
	.cfi_offset 12, -48
	movq	%rdi, %r12
	pushq	%rbx
	.cfi_offset 3, -56
	leaq	-1(%rdx), %rbx
	andq	$-32, %rsp
	movq	%rcx, -16(%rsp)
	movq	%rbx, -8(%rsp)
	xorl	%ebx, %ebx
	.p2align 4,,10
	.p2align 3
.L6:
	cmpq	$2, -8(%rsp)
	jbe	.L7
	movq	-16(%rsp), %r15
	leaq	(%rsi,%r11,8), %rcx
	movq	%r12, %r8
	leaq	(%r15,%r12), %r14
	.p2align 4,,10
	.p2align 3
.L4:
	vmovupd	(%r8), %ymm0
	addq	$32, %r8
	vmovlpd	%xmm0, (%rcx)
	vmovhpd	%xmm0, (%rcx,%rax)
	vextractf128	$0x1, %ymm0, %xmm0
	vmovlpd	%xmm0, (%rcx,%rax,2)
	vmovhpd	%xmm0, (%rcx,%r9)
	addq	%r10, %rcx
	cmpq	%r14, %r8
	jne	.L4
	movq	%r13, %rcx
	cmpq	%rdx, %r13
	je	.L5
.L3:
	movq	%rdx, %r8
	leaq	(%rcx,%rbx), %r15
	imulq	%rcx, %r8
	vmovsd	(%rdi,%r15,8), %xmm0
	leaq	(%r8,%r11), %r14
	vmovsd	%xmm0, (%rsi,%r14,8)
	leaq	1(%rcx), %r14
	cmpq	%r14, %rdx
	jbe	.L5
	addq	%rbx, %r14
	addq	%rdx, %r8
	addq	$2, %rcx
	vmovsd	(%rdi,%r14,8), %xmm0
	addq	%r11, %r8
	vmovsd	%xmm0, (%rsi,%r8,8)
	cmpq	%rcx, %rdx
	jbe	.L5
	addq	%rbx, %rcx
	addq	%rdx, %r8
	vmovsd	(%rdi,%rcx,8), %xmm0
	vmovsd	%xmm0, (%rsi,%r8,8)
.L5:
	incq	%r11
	addq	%rdx, %rbx
	addq	%rax, %r12
	cmpq	%r11, %rdx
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
	xorl	%ecx, %ecx
	jmp	.L3
.L15:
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
