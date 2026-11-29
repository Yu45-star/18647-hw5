	.file	"transpose.cpp"
	.text
	.p2align 4,,15
	.globl	_Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd
	.type	_Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd, @function
_Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd:
.LFB0:
	.cfi_startproc
	pushq	%r15
	.cfi_def_cfa_offset 16
	.cfi_offset 15, -16
	pushq	%r14
	.cfi_def_cfa_offset 24
	.cfi_offset 14, -24
	pushq	%r13
	.cfi_def_cfa_offset 32
	.cfi_offset 13, -32
	movq	%r8, %r13
	pushq	%r12
	.cfi_def_cfa_offset 40
	.cfi_offset 12, -40
	pushq	%rbp
	.cfi_def_cfa_offset 48
	.cfi_offset 6, -48
	pushq	%rbx
	.cfi_def_cfa_offset 56
	.cfi_offset 3, -56
	movq	56(%rsp), %r12
	movl	%edi, -4(%rsp)
	testl	%edi, %edi
	jle	.L8
	movq	%rsi, %rbx
	leal	-1(%rdi), %r14d
	movq	%rcx, %rsi
	movq	%r9, %rbp
	xorl	%edi, %edi
	xorl	%r10d, %r10d
	.p2align 4,,10
	.p2align 3
.L7:
	movl	%r10d, 0(%r13,%rdi,4)
	xorl	%ecx, %ecx
	.p2align 4,,10
	.p2align 3
.L6:
	movslq	(%rbx,%rcx,4), %rax
	movl	4(%rbx,%rcx,4), %r8d
	movl	%ecx, %r9d
	cmpl	%r8d, %eax
	jge	.L3
	movq	%rax, %r11
	notq	%r11
	addl	%r8d, %r11d
	andl	$7, %r11d
	cmpl	%edi, (%rdx,%rax,4)
	jne	.L12
	movslq	%r10d, %r15
	vmovsd	(%rsi,%rax,8), %xmm0
	incl	%r10d
	movl	%ecx, 0(%rbp,%r15,4)
	vmovsd	%xmm0, (%r12,%r15,8)
.L12:
	incq	%rax
	cmpl	%eax, %r8d
	jle	.L3
	testl	%r11d, %r11d
	je	.L5
	cmpl	$1, %r11d
	je	.L50
	cmpl	$2, %r11d
	je	.L51
	cmpl	$3, %r11d
	je	.L52
	cmpl	$4, %r11d
	je	.L53
	cmpl	$5, %r11d
	je	.L54
	cmpl	$6, %r11d
	je	.L55
	cmpl	%edi, (%rdx,%rax,4)
	jne	.L14
	movslq	%r10d, %r11
	vmovsd	(%rsi,%rax,8), %xmm1
	incl	%r10d
	movl	%r9d, 0(%rbp,%r11,4)
	vmovsd	%xmm1, (%r12,%r11,8)
.L14:
	incq	%rax
.L55:
	cmpl	%edi, (%rdx,%rax,4)
	jne	.L17
	movslq	%r10d, %r15
	vmovsd	(%rsi,%rax,8), %xmm2
	incl	%r10d
	movl	%r9d, 0(%rbp,%r15,4)
	vmovsd	%xmm2, (%r12,%r15,8)
.L17:
	incq	%rax
.L54:
	cmpl	%edi, (%rdx,%rax,4)
	jne	.L20
	movslq	%r10d, %r11
	vmovsd	(%rsi,%rax,8), %xmm3
	incl	%r10d
	movl	%r9d, 0(%rbp,%r11,4)
	vmovsd	%xmm3, (%r12,%r11,8)
.L20:
	incq	%rax
.L53:
	cmpl	%edi, (%rdx,%rax,4)
	jne	.L23
	movslq	%r10d, %r15
	vmovsd	(%rsi,%rax,8), %xmm4
	incl	%r10d
	movl	%r9d, 0(%rbp,%r15,4)
	vmovsd	%xmm4, (%r12,%r15,8)
.L23:
	incq	%rax
.L52:
	cmpl	%edi, (%rdx,%rax,4)
	jne	.L26
	movslq	%r10d, %r11
	vmovsd	(%rsi,%rax,8), %xmm5
	incl	%r10d
	movl	%r9d, 0(%rbp,%r11,4)
	vmovsd	%xmm5, (%r12,%r11,8)
.L26:
	incq	%rax
.L51:
	cmpl	%edi, (%rdx,%rax,4)
	jne	.L29
	movslq	%r10d, %r15
	vmovsd	(%rsi,%rax,8), %xmm6
	incl	%r10d
	movl	%r9d, 0(%rbp,%r15,4)
	vmovsd	%xmm6, (%r12,%r15,8)
.L29:
	incq	%rax
.L50:
	cmpl	%edi, (%rdx,%rax,4)
	jne	.L32
	movslq	%r10d, %r11
	vmovsd	(%rsi,%rax,8), %xmm7
	incl	%r10d
	movl	%r9d, 0(%rbp,%r11,4)
	vmovsd	%xmm7, (%r12,%r11,8)
.L32:
	incq	%rax
	cmpl	%eax, %r8d
	jle	.L3
.L5:
	cmpl	%edi, (%rdx,%rax,4)
	jne	.L4
	movslq	%r10d, %r15
	vmovsd	(%rsi,%rax,8), %xmm8
	incl	%r10d
	movl	%r9d, 0(%rbp,%r15,4)
	vmovsd	%xmm8, (%r12,%r15,8)
.L4:
	incq	%rax
	cmpl	%edi, (%rdx,%rax,4)
	jne	.L35
	movslq	%r10d, %r11
	vmovsd	(%rsi,%rax,8), %xmm9
	incl	%r10d
	movl	%r9d, 0(%rbp,%r11,4)
	vmovsd	%xmm9, (%r12,%r11,8)
.L35:
	leaq	1(%rax), %r11
	cmpl	%edi, (%rdx,%r11,4)
	jne	.L37
	movslq	%r10d, %r15
	vmovsd	(%rsi,%r11,8), %xmm10
	incl	%r10d
	movl	%r9d, 0(%rbp,%r15,4)
	vmovsd	%xmm10, (%r12,%r15,8)
.L37:
	leaq	2(%rax), %r11
	cmpl	%edi, (%rdx,%r11,4)
	jne	.L39
	movslq	%r10d, %r15
	vmovsd	(%rsi,%r11,8), %xmm11
	incl	%r10d
	movl	%r9d, 0(%rbp,%r15,4)
	vmovsd	%xmm11, (%r12,%r15,8)
.L39:
	leaq	3(%rax), %r11
	cmpl	%edi, (%rdx,%r11,4)
	jne	.L41
	movslq	%r10d, %r15
	vmovsd	(%rsi,%r11,8), %xmm12
	incl	%r10d
	movl	%r9d, 0(%rbp,%r15,4)
	vmovsd	%xmm12, (%r12,%r15,8)
.L41:
	leaq	4(%rax), %r11
	cmpl	%edi, (%rdx,%r11,4)
	jne	.L43
	movslq	%r10d, %r15
	vmovsd	(%rsi,%r11,8), %xmm13
	incl	%r10d
	movl	%r9d, 0(%rbp,%r15,4)
	vmovsd	%xmm13, (%r12,%r15,8)
.L43:
	leaq	5(%rax), %r11
	cmpl	%edi, (%rdx,%r11,4)
	jne	.L45
	movslq	%r10d, %r15
	vmovsd	(%rsi,%r11,8), %xmm14
	incl	%r10d
	movl	%r9d, 0(%rbp,%r15,4)
	vmovsd	%xmm14, (%r12,%r15,8)
.L45:
	leaq	6(%rax), %r11
	cmpl	%edi, (%rdx,%r11,4)
	jne	.L47
	movslq	%r10d, %r15
	vmovsd	(%rsi,%r11,8), %xmm15
	incl	%r10d
	movl	%r9d, 0(%rbp,%r15,4)
	vmovsd	%xmm15, (%r12,%r15,8)
.L47:
	addq	$7, %rax
	cmpl	%eax, %r8d
	jg	.L5
.L3:
	leaq	1(%rcx), %r9
	cmpq	%rcx, %r14
	je	.L69
	movq	%r9, %rcx
	jmp	.L6
	.p2align 4,,10
	.p2align 3
.L69:
	leaq	1(%rdi), %rax
	cmpq	%r14, %rdi
	je	.L2
	movq	%rax, %rdi
	jmp	.L7
.L8:
	xorl	%r10d, %r10d
.L2:
	movslq	-4(%rsp), %rdx
	popq	%rbx
	.cfi_def_cfa_offset 48
	popq	%rbp
	.cfi_def_cfa_offset 40
	popq	%r12
	.cfi_def_cfa_offset 32
	movl	%r10d, 0(%r13,%rdx,4)
	popq	%r13
	.cfi_def_cfa_offset 24
	popq	%r14
	.cfi_def_cfa_offset 16
	popq	%r15
	.cfi_def_cfa_offset 8
	ret
	.cfi_endproc
.LFE0:
	.size	_Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd, .-_Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
