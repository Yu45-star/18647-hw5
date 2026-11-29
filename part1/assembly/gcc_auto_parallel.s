	.file	"transpose.cpp"
	.text
	.p2align 4,,15
	.globl	_Z9transposePKdPdm
	.type	_Z9transposePKdPdm, @function
_Z9transposePKdPdm:
.LFB1351:
	.cfi_startproc
	testq	%rdx, %rdx
	je	.L16
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset 6, -16
	movq	%rsp, %rbp
	.cfi_def_cfa_register 6
	pushq	%r15
	pushq	%r14
	pushq	%r13
	pushq	%r12
	.cfi_offset 15, -24
	.cfi_offset 14, -32
	.cfi_offset 13, -40
	.cfi_offset 12, -48
	leaq	-1(%rdx), %r12
	pushq	%rbx
	andq	$-32, %rsp
	subq	$64, %rsp
	.cfi_offset 3, -56
	cmpq	$10, %r12
	jbe	.L3
	vmovq	%rsi, %xmm0
	movq	%rdx, 48(%rsp)
	leaq	32(%rsp), %rsi
	xorl	%ecx, %ecx
	vpinsrq	$1, %rdi, %xmm0, %xmm0
	movl	$6, %edx
	movl	$transpose._loopfn.0, %edi
	vmovaps	%xmm0, 32(%rsp)
	call	GOMP_parallel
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
.L3:
	.cfi_restore_state
	movq	%rdx, %r10
	movq	%rdx, %r13
	leaq	32(%rdi), %rbx
	xorl	%r11d, %r11d
	leaq	0(,%rdx,8), %rax
	salq	$5, %r10
	salq	$4, %r13
	xorl	%r8d, %r8d
	movq	%rax, 24(%rsp)
	leaq	(%rsi,%rax), %r9
	movq	%rdx, %rax
	addq	%rsi, %r10
	shrq	$2, %rax
	movq	%rax, 8(%rsp)
	leaq	(%rdx,%rdx,2), %rax
	salq	$3, %rax
	movq	%rax, (%rsp)
	movq	%rdx, %rax
	andq	$-4, %rax
	movq	%rax, 16(%rsp)
	.p2align 4,,10
	.p2align 3
.L8:
	cmpq	$2, %r12
	jbe	.L9
	vmovupd	-32(%rbx), %ymm0
	cmpq	$2, 8(%rsp)
	vmovlpd	%xmm0, (%rsi,%r8,8)
	vmovhpd	%xmm0, (%r9)
	vextractf128	$0x1, %ymm0, %xmm0
	vmovlpd	%xmm0, (%r9,%rdx,8)
	vmovhpd	%xmm0, (%r9,%r13)
	jne	.L6
	vmovupd	(%rbx), %ymm0
	movq	(%rsp), %rax
	vmovlpd	%xmm0, (%r10)
	vmovhpd	%xmm0, (%r10,%rdx,8)
	vextractf128	$0x1, %ymm0, %xmm0
	vmovlpd	%xmm0, (%r10,%r13)
	vmovhpd	%xmm0, (%r10,%rax)
.L6:
	movq	16(%rsp), %rax
	cmpq	%rax, %rdx
	je	.L7
.L5:
	movq	%rdx, %rcx
	leaq	(%rax,%r11), %r15
	imulq	%rax, %rcx
	vmovsd	(%rdi,%r15,8), %xmm0
	leaq	(%rcx,%r8), %r14
	vmovsd	%xmm0, (%rsi,%r14,8)
	leaq	1(%rax), %r14
	cmpq	%rdx, %r14
	jnb	.L7
	addq	%r11, %r14
	addq	%rdx, %rcx
	addq	$2, %rax
	vmovsd	(%rdi,%r14,8), %xmm0
	addq	%r8, %rcx
	vmovsd	%xmm0, (%rsi,%rcx,8)
	cmpq	%rax, %rdx
	jbe	.L7
	addq	%r11, %rax
	addq	%rdx, %rcx
	vmovsd	(%rdi,%rax,8), %xmm0
	vmovsd	%xmm0, (%rsi,%rcx,8)
.L7:
	incq	%r8
	addq	%rdx, %r11
	addq	24(%rsp), %rbx
	addq	$8, %r10
	addq	$8, %r9
	cmpq	%rdx, %r8
	jne	.L8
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
.L9:
	.cfi_restore_state
	xorl	%eax, %eax
	jmp	.L5
.L16:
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
	.p2align 4,,15
	.type	transpose._loopfn.0, @function
transpose._loopfn.0:
.LFB1804:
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
	subq	$32, %rsp
	.cfi_offset 15, -24
	.cfi_offset 14, -32
	.cfi_offset 13, -40
	.cfi_offset 12, -48
	.cfi_offset 3, -56
	movq	16(%rdi), %rbx
	movq	8(%rdi), %r13
	movq	(%rdi), %r12
	testq	%rbx, %rbx
	je	.L32
	call	omp_get_num_threads
	movslq	%eax, %r14
	call	omp_get_thread_num
	xorl	%edx, %edx
	movslq	%eax, %rcx
	movq	%rbx, %rax
	divq	%r14
	cmpq	%rdx, %rcx
	jnb	.L28
	incq	%rax
	xorl	%edx, %edx
.L28:
	imulq	%rax, %rcx
	addq	%rdx, %rcx
	addq	%rcx, %rax
	movq	%rax, 24(%rsp)
	cmpq	%rax, %rcx
	jnb	.L32
	movq	%rbx, %rdx
	movq	%rcx, %r10
	movq	%rbx, %r9
	movq	%rbx, %rdi
	shrq	$2, %rdx
	leaq	-1(%rbx), %rsi
	movq	%rbx, %r14
	salq	$5, %rdi
	leaq	0(,%rbx,8), %rax
	salq	$5, %rdx
	movq	%rsi, 16(%rsp)
	leaq	(%rbx,%rbx,2), %rsi
	imulq	%rax, %r10
	movq	%rdx, 8(%rsp)
	salq	$3, %rsi
	andq	$-4, %r14
	imulq	%rcx, %r9
	addq	%r13, %r10
	.p2align 4,,10
	.p2align 3
.L27:
	cmpq	$2, 16(%rsp)
	jbe	.L29
	movq	8(%rsp), %r15
	leaq	(%r12,%rcx,8), %rdx
	movq	%r10, %r8
	leaq	(%r15,%r10), %r11
	.p2align 4,,10
	.p2align 3
.L25:
	vmovupd	(%r8), %ymm0
	addq	$32, %r8
	vmovlpd	%xmm0, (%rdx)
	vmovhpd	%xmm0, (%rdx,%rax)
	vextractf128	$0x1, %ymm0, %xmm0
	vmovlpd	%xmm0, (%rdx,%rax,2)
	vmovhpd	%xmm0, (%rdx,%rsi)
	addq	%rdi, %rdx
	cmpq	%r11, %r8
	jne	.L25
	movq	%r14, %rdx
	cmpq	%r14, %rbx
	je	.L26
.L24:
	movq	%rbx, %r8
	leaq	(%rdx,%r9), %r15
	imulq	%rdx, %r8
	vmovsd	0(%r13,%r15,8), %xmm0
	leaq	(%rcx,%r8), %r11
	vmovsd	%xmm0, (%r12,%r11,8)
	leaq	1(%rdx), %r11
	cmpq	%r11, %rbx
	jbe	.L26
	addq	%r9, %r11
	addq	%rbx, %r8
	addq	$2, %rdx
	vmovsd	0(%r13,%r11,8), %xmm0
	leaq	(%rcx,%r8), %r15
	vmovsd	%xmm0, (%r12,%r15,8)
	cmpq	%rdx, %rbx
	jbe	.L26
	addq	%r9, %rdx
	leaq	(%rcx,%rbx), %r11
	vmovsd	0(%r13,%rdx,8), %xmm0
	addq	%r11, %r8
	vmovsd	%xmm0, (%r12,%r8,8)
.L26:
	incq	%rcx
	addq	%rbx, %r9
	addq	%rax, %r10
	cmpq	%rcx, 24(%rsp)
	jne	.L27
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
.L29:
	.cfi_restore_state
	xorl	%edx, %edx
	jmp	.L24
	.cfi_endproc
.LFE1804:
	.size	transpose._loopfn.0, .-transpose._loopfn.0
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
