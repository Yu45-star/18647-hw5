	.file	"transpose.cpp"
	.text
	.p2align 4,,15
	.globl	_Z9transposePKdPdm
	.type	_Z9transposePKdPdm, @function
_Z9transposePKdPdm:
.LFB1351:
	.cfi_startproc
	testq	%rdx, %rdx
	je	.L14
	pushq	%r13
	.cfi_def_cfa_offset 16
	.cfi_offset 13, -16
	movq	%rdx, %r11
	leaq	0(,%rdx,8), %r10
	xorl	%r9d, %r9d
	pushq	%r12
	.cfi_def_cfa_offset 24
	.cfi_offset 12, -24
	movq	%rdx, %r12
	salq	$4, %r11
	xorl	%r8d, %r8d
	pushq	%rbp
	.cfi_def_cfa_offset 32
	.cfi_offset 6, -32
	shrq	%r12
	movq	%rdx, %rbp
	pushq	%rbx
	.cfi_def_cfa_offset 40
	.cfi_offset 3, -40
	salq	$4, %r12
	movq	%rdi, %rbx
	andq	$-2, %rbp
	.p2align 4,,10
	.p2align 3
.L6:
	cmpq	$1, %rdx
	je	.L7
	leaq	(%rsi,%r8,8), %rcx
	leaq	(%r12,%rbx), %r13
	movq	%rbx, %rax
	.p2align 4,,10
	.p2align 3
.L4:
	movupd	(%rax), %xmm0
	addq	$16, %rax
	movlpd	%xmm0, (%rcx)
	movhpd	%xmm0, (%rcx,%r10)
	addq	%r11, %rcx
	cmpq	%r13, %rax
	jne	.L4
	movq	%rbp, %rax
	cmpq	%rdx, %rbp
	je	.L5
.L3:
	movq	%rdx, %rcx
	imulq	%rax, %rcx
	addq	%r9, %rax
	movsd	(%rdi,%rax,8), %xmm0
	addq	%r8, %rcx
	movsd	%xmm0, (%rsi,%rcx,8)
.L5:
	addq	$1, %r8
	addq	%rdx, %r9
	addq	%r10, %rbx
	cmpq	%r8, %rdx
	jne	.L6
	popq	%rbx
	.cfi_remember_state
	.cfi_def_cfa_offset 32
	popq	%rbp
	.cfi_def_cfa_offset 24
	popq	%r12
	.cfi_def_cfa_offset 16
	popq	%r13
	.cfi_def_cfa_offset 8
	ret
	.p2align 4,,10
	.p2align 3
.L7:
	.cfi_restore_state
	xorl	%eax, %eax
	jmp	.L3
.L14:
	.cfi_def_cfa_offset 8
	.cfi_restore 3
	.cfi_restore 6
	.cfi_restore 12
	.cfi_restore 13
	ret
	.cfi_endproc
.LFE1351:
	.size	_Z9transposePKdPdm, .-_Z9transposePKdPdm
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
