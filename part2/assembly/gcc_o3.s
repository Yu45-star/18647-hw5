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
	testl	%edi, %edi
	jle	.L8
	movq	%rsi, %rbx
	movq	%r9, %rbp
	movq	%rcx, %rsi
	xorl	%r11d, %r11d
	leal	-1(%rdi), %r14d
	xorl	%r8d, %r8d
	.p2align 4,,10
	.p2align 3
.L7:
	movl	%r8d, 0(%r13,%r11,4)
	xorl	%r9d, %r9d
	.p2align 4,,10
	.p2align 3
.L6:
	movslq	(%rbx,%r9,4), %rax
	movl	4(%rbx,%r9,4), %r10d
	movl	%r9d, %ecx
	cmpl	%r10d, %eax
	jge	.L3
	.p2align 4,,10
	.p2align 3
.L5:
	cmpl	%r11d, (%rdx,%rax,4)
	jne	.L4
	movslq	%r8d, %r15
	movsd	(%rsi,%rax,8), %xmm0
	addl	$1, %r8d
	movl	%ecx, 0(%rbp,%r15,4)
	movsd	%xmm0, (%r12,%r15,8)
.L4:
	addq	$1, %rax
	cmpl	%eax, %r10d
	jg	.L5
.L3:
	leaq	1(%r9), %rax
	cmpq	%r9, %r14
	je	.L14
	movq	%rax, %r9
	jmp	.L6
	.p2align 4,,10
	.p2align 3
.L14:
	leaq	1(%r11), %rax
	cmpq	%r11, %r14
	je	.L2
	movq	%rax, %r11
	jmp	.L7
.L8:
	xorl	%r8d, %r8d
.L2:
	movslq	%edi, %rdi
	popq	%rbx
	.cfi_def_cfa_offset 48
	popq	%rbp
	.cfi_def_cfa_offset 40
	movl	%r8d, 0(%r13,%rdi,4)
	popq	%r12
	.cfi_def_cfa_offset 32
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
