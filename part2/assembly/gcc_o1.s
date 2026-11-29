	.file	"transpose.cpp"
	.text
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
	pushq	%r12
	.cfi_def_cfa_offset 40
	.cfi_offset 12, -40
	pushq	%rbp
	.cfi_def_cfa_offset 48
	.cfi_offset 6, -48
	pushq	%rbx
	.cfi_def_cfa_offset 56
	.cfi_offset 3, -56
	movl	%edi, -4(%rsp)
	movq	%r8, %r14
	movq	56(%rsp), %r12
	testl	%edi, %edi
	jle	.L8
	movq	%rsi, %rbp
	movq	%rcx, %rsi
	movq	%r9, %rbx
	leal	-1(%rdi), %r13d
	movl	$0, %r10d
	movl	$0, %r11d
	movl	$0, %r15d
	jmp	.L7
.L4:
	addq	$1, %rax
	cmpl	%eax, %ecx
	jle	.L3
.L5:
	cmpl	%r10d, (%rdx,%rax,4)
	jne	.L4
	movslq	%r11d, %r9
	movl	%r8d, (%rbx,%r9,4)
	movsd	(%rsi,%rax,8), %xmm0
	movsd	%xmm0, (%r12,%r9,8)
	addl	$1, %r11d
	jmp	.L4
.L3:
	leaq	1(%rdi), %rax
	cmpq	%r13, %rdi
	je	.L13
	movq	%rax, %rdi
.L6:
	movl	%edi, %r8d
	movl	0(%rbp,%rdi,4), %eax
	movl	4(%rbp,%rdi,4), %ecx
	cmpl	%ecx, %eax
	jge	.L3
	cltq
	jmp	.L5
.L13:
	leaq	1(%r10), %rax
	cmpq	%r13, %r10
	je	.L2
	movq	%rax, %r10
.L7:
	movl	%r11d, (%r14,%r10,4)
	movq	%r15, %rdi
	jmp	.L6
.L8:
	movl	$0, %r11d
.L2:
	movslq	-4(%rsp), %rax
	movl	%r11d, (%r14,%rax,4)
	popq	%rbx
	.cfi_def_cfa_offset 48
	popq	%rbp
	.cfi_def_cfa_offset 40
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
