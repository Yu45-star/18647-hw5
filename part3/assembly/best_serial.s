	.file	"best_serial.cpp"
	.text
	.section	.rodata.str1.8,"aMS",@progbits,1
	.align 8
.LC0:
	.string	"generated kernel t1_b8_u2: levels=1 B1=8 unroll=2 (explicit) omp=none"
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
	je	.L37
	pushq	%rbp
	.cfi_def_cfa_offset 16
	.cfi_offset 6, -16
	xorl	%eax, %eax
	movq	%rsp, %rbp
	.cfi_def_cfa_register 6
	pushq	%r15
	.cfi_offset 15, -24
	movq	%rdx, %r15
	pushq	%r14
	.cfi_offset 14, -32
	movq	%r15, %r14
	pushq	%r13
	pushq	%r12
	.cfi_offset 13, -40
	.cfi_offset 12, -48
	movq	%rdx, %r12
	pushq	%rbx
	.cfi_offset 3, -56
	movq	%rdi, %rbx
	leaq	0(,%rdx,8), %rdi
	negq	%rdx
	leaq	0(,%rdx,8), %rcx
	leaq	(%r15,%r15,2), %rdx
	salq	$6, %r12
	salq	$4, %rdx
	andq	$-32, %rsp
	subq	$104, %rsp
	salq	$4, %r14
	movq	%rcx, -96(%rsp)
	movq	%rax, %rcx
	cmovs	%rdx, %rax
	cmovns	%rdx, %rcx
	movq	%rdi, 40(%rsp)
	movq	%r14, %r13
	movq	%r12, %r14
	movq	%rax, 16(%rsp)
	movq	%rdx, %r12
	vmovdqa	.LC1(%rip), %ymm6
	movq	%rcx, 72(%rsp)
	movq	%rdi, -104(%rsp)
	movq	$0, -80(%rsp)
	movq	$0, -72(%rsp)
	movq	%rbx, -88(%rsp)
	movq	%r15, 88(%rsp)
	movq	%rbx, %r15
	movq	%rsi, %rbx
.L19:
	movq	-72(%rsp), %rcx
	movq	88(%rsp), %rax
	leaq	8(%rcx), %rdi
	cmpq	%rax, %rdi
	movq	%rdi, -112(%rsp)
	cmovbe	%rdi, %rax
	movq	%rax, 32(%rsp)
	cmpq	%rcx, %rax
	jbe	.L5
	movq	$0, 8(%rsp)
	movq	-104(%rsp), %rax
	movq	$2, 64(%rsp)
	movq	%rax, -64(%rsp)
	movq	$0, -48(%rsp)
	.p2align 4,,10
	.p2align 3
.L6:
	movq	-48(%rsp), %rdx
	movq	88(%rsp), %rcx
	movq	$-2, %r9
	movq	64(%rsp), %r8
	vmovq	64(%rsp), %xmm7
	leaq	8(%rdx), %rax
	movq	%rcx, %rdi
	movq	-64(%rsp), %r11
	movq	-96(%rsp), %r10
	cmpq	%rcx, %rax
	movq	%rax, -56(%rsp)
	cmovbe	%rax, %rdi
	subq	%rdx, %r9
	addq	%r11, %r10
	leaq	(%r9,%rdi), %r9
	movq	%r9, 24(%rsp)
	shrq	%r9
	movq	%r9, %rax
	incq	%rax
	movq	%rax, %rsi
	movq	%rax, (%rsp)
	andq	$-4, %rax
	movq	%rax, -8(%rsp)
	addq	%rax, %rax
	shrq	$2, %rsi
	leaq	(%rax,%r8), %r9
	movq	%rax, %r8
	leaq	4(%rdx), %rax
	movq	%rsi, 96(%rsp)
	addq	%rdx, %r8
	vpinsrq	$1, %rax, %xmm7, %xmm7
	movq	%rcx, %rax
	movq	%r9, 56(%rsp)
	movq	%r8, %rsi
	addq	$6, %rdx
	movq	-80(%rsp), %r9
	movq	%r8, -16(%rsp)
	imulq	%rsi, %rax
	movq	56(%rsp), %rsi
	vmovq	%rdx, %xmm0
	vpinsrq	$1, -56(%rsp), %xmm0, %xmm0
	movq	%r9, 80(%rsp)
	movq	-88(%rsp), %r8
	leaq	2(%rsi), %rdx
	movq	-72(%rsp), %r9
	vinserti128	$0x1, %xmm0, %ymm7, %ymm7
	movq	%rax, -24(%rsp)
	movq	%rcx, %rax
	imulq	%rdx, %rcx
	imulq	%rsi, %rax
	movq	%rdx, 48(%rsp)
	movq	%rcx, -40(%rsp)
	movq	%rax, -32(%rsp)
	.p2align 4,,10
	.p2align 3
.L18:
	cmpq	64(%rsp), %rdi
	jb	.L40
	movq	16(%rsp), %rsi
	movq	72(%rsp), %rax
	leaq	(%rsi,%r11), %rdx
	leaq	(%rsi,%r10), %rcx
	movq	72(%rsp), %rsi
	addq	%r10, %rax
	cmpq	%rax, %rdx
	leaq	(%rsi,%r11), %rdx
	setg	%al
	cmpq	%rdx, %rcx
	setg	%dl
	orb	%dl, %al
	je	.L10
	cmpq	$-2, %rdi
	setb	%dl
	cmpq	$13, 24(%rsp)
	seta	%al
	testb	%al, %dl
	je	.L10
	movq	8(%rsp), %rax
	vmovdqa	%ymm7, %ymm4
	leaq	(%r10,%rbx), %rdx
	xorl	%esi, %esi
	leaq	(%r8,%rax), %rcx
	leaq	(%r11,%rbx), %rax
	jmp	.L12
	.p2align 4,,10
	.p2align 3
.L41:
	vmovdqa	%ymm5, %ymm4
.L12:
	vmovupd	(%rcx), %ymm1
	vmovupd	32(%rcx), %ymm0
	vpaddq	%ymm6, %ymm4, %ymm5
	incq	%rsi
	addq	$64, %rcx
	vmovlpd	%xmm1, (%rdx)
	vmovapd	%xmm1, %xmm3
	vextractf128	$0x1, %ymm1, %xmm1
	vmovapd	%xmm0, %xmm2
	vmovlpd	%xmm1, (%rdx,%r13)
	vmovlpd	%xmm0, (%rdx,%r13,2)
	vextractf128	$0x1, %ymm0, %xmm0
	vmovlpd	%xmm0, (%rdx,%r12)
	addq	%r14, %rdx
	vmovhpd	%xmm3, (%rax)
	vmovhpd	%xmm1, (%rax,%r13)
	vmovhpd	%xmm2, (%rax,%r13,2)
	vmovhpd	%xmm0, (%rax,%r12)
	addq	%r14, %rax
	cmpq	%rsi, 96(%rsp)
	ja	.L41
	vextracti128	$0x1, %ymm4, %xmm4
	movq	-8(%rsp), %rsi
	vpextrq	$1, %xmm4, %rax
	cmpq	%rsi, (%rsp)
	je	.L13
	movq	-16(%rsp), %rdx
	movq	80(%rsp), %rsi
	movq	-24(%rsp), %rax
	movq	88(%rsp), %rcx
	addq	%rsi, %rdx
	vmovsd	(%r15,%rdx,8), %xmm0
	addq	%r9, %rax
	vmovsd	%xmm0, (%rbx,%rax,8)
	vmovsd	8(%r15,%rdx,8), %xmm0
	addq	%rcx, %rax
	vmovsd	%xmm0, (%rbx,%rax,8)
	movq	56(%rsp), %rax
	cmpq	48(%rsp), %rdi
	jb	.L13
	addq	%rsi, %rax
	movq	%rax, %rdx
	movq	-32(%rsp), %rax
	vmovsd	(%r15,%rdx,8), %xmm0
	addq	%r9, %rax
	vmovsd	%xmm0, (%rbx,%rax,8)
	vmovsd	8(%r15,%rdx,8), %xmm0
	addq	%rcx, %rax
	vmovsd	%xmm0, (%rbx,%rax,8)
	movq	56(%rsp), %rax
	addq	$4, %rax
	cmpq	%rax, %rdi
	jb	.L21
	movq	48(%rsp), %rdx
	addq	%rsi, %rdx
	movq	%rdx, %rcx
	movq	-40(%rsp), %rdx
	vmovsd	(%r15,%rcx,8), %xmm0
	addq	%r9, %rdx
	vmovsd	%xmm0, (%rbx,%rdx,8)
	vmovsd	8(%r15,%rcx,8), %xmm0
	addq	88(%rsp), %rdx
	vmovsd	%xmm0, (%rbx,%rdx,8)
.L13:
	cmpq	%rdi, %rax
	jnb	.L8
	movq	88(%rsp), %rsi
	movq	80(%rsp), %rcx
	movq	%rsi, %rdx
	addq	%rax, %rcx
	imulq	%rax, %rdx
	vmovsd	(%r15,%rcx,8), %xmm0
	incq	%rax
	addq	%r9, %rdx
	vmovsd	%xmm0, (%rbx,%rdx,8)
	cmpq	%rax, %rdi
	jbe	.L8
	addq	80(%rsp), %rax
	addq	%rsi, %rdx
	vmovsd	(%r15,%rax,8), %xmm0
	vmovsd	%xmm0, (%rbx,%rdx,8)
.L8:
	movq	88(%rsp), %rsi
	incq	%r9
	addq	$8, %r11
	addq	$8, %r10
	addq	%rsi, 80(%rsp)
	addq	40(%rsp), %r8
	cmpq	32(%rsp), %r9
	jne	.L18
	movq	-56(%rsp), %rax
	addq	%r14, -64(%rsp)
	addq	$8, 64(%rsp)
	addq	$64, 8(%rsp)
	movq	%rax, -48(%rsp)
	cmpq	%rsi, %rax
	jb	.L6
.L5:
	movq	40(%rsp), %rdi
	movq	-112(%rsp), %rax
	addq	%rdi, -80(%rsp)
	movq	88(%rsp), %rdi
	addq	%r14, -88(%rsp)
	addq	$64, -104(%rsp)
	movq	%rax, -72(%rsp)
	cmpq	%rdi, %rax
	jb	.L19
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
.L10:
	.cfi_restore_state
	leaq	(%rbx,%r10), %rdx
	movq	64(%rsp), %rax
	movq	88(%rsp), %rsi
	jmp	.L16
	.p2align 4,,10
	.p2align 3
.L42:
	movq	%rcx, %rax
.L16:
	vmovsd	-16(%r8,%rax,8), %xmm0
	leaq	2(%rax), %rcx
	vmovsd	%xmm0, (%rdx)
	vmovsd	-8(%r8,%rax,8), %xmm0
	vmovsd	%xmm0, (%rdx,%rsi,8)
	addq	%r13, %rdx
	cmpq	%rdi, %rcx
	jbe	.L42
	jmp	.L13
	.p2align 4,,10
	.p2align 3
.L40:
	movq	-48(%rsp), %rax
	jmp	.L13
.L21:
	movq	48(%rsp), %rax
	jmp	.L13
.L37:
	.cfi_def_cfa 7, 8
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
	.section	.rodata.cst32,"aM",@progbits,32
	.align 32
.LC1:
	.quad	8
	.quad	8
	.quad	8
	.quad	8
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
