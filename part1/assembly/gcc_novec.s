	.file	"transpose.cpp"
	.text
	.p2align 4,,15
	.globl	_Z9transposePKdPdm
	.type	_Z9transposePKdPdm, @function
_Z9transposePKdPdm:
.LFB1351:
	.cfi_startproc
	testq	%rdx, %rdx
	je	.L10
	leaq	0(,%rdx,8), %r8
	negq	%rdx
	leaq	(%rdi,%r8), %rcx
	leaq	(%rsi,%r8), %r9
	leaq	0(,%rdx,8), %rdi
	.p2align 4,,10
	.p2align 3
.L4:
	leaq	(%rdi,%rcx), %rax
	movq	%rsi, %rdx
	.p2align 4,,10
	.p2align 3
.L3:
	vmovsd	(%rax), %xmm0
	addq	$8, %rax
	vmovsd	%xmm0, (%rdx)
	addq	%r8, %rdx
	cmpq	%rax, %rcx
	jne	.L3
	addq	$8, %rsi
	addq	%r8, %rcx
	cmpq	%r9, %rsi
	jne	.L4
.L10:
	ret
	.cfi_endproc
.LFE1351:
	.size	_Z9transposePKdPdm, .-_Z9transposePKdPdm
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
