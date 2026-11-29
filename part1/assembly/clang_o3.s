	.file	"transpose.cpp"
	.text
	.globl	_Z9transposePKdPdm              # -- Begin function _Z9transposePKdPdm
	.p2align	4
	.type	_Z9transposePKdPdm,@function
_Z9transposePKdPdm:                     # @_Z9transposePKdPdm
.Lfunc_begin0:
	.cfi_sections .debug_frame
	.cfi_startproc
# %bb.0:
	.file	1 "/afs/ece.cmu.edu/usr/yzeng2/hw5/18647-hw5" "part1/src/transpose.cpp"
	.loc	1 9 31 prologue_end             # part1/src/transpose.cpp:9:31
	testq	%rdx, %rdx
	.loc	1 9 5 is_stmt 0                 # part1/src/transpose.cpp:9:5
	je	.LBB0_9
# %bb.1:
	pushq	%r15
	.cfi_def_cfa_offset 16
	pushq	%r14
	.cfi_def_cfa_offset 24
	pushq	%r13
	.cfi_def_cfa_offset 32
	pushq	%r12
	.cfi_def_cfa_offset 40
	pushq	%rbx
	.cfi_def_cfa_offset 48
	.cfi_offset %rbx, -48
	.cfi_offset %r12, -40
	.cfi_offset %r13, -32
	.cfi_offset %r14, -24
	.cfi_offset %r15, -16
	movl	%edx, %eax
	andl	$3, %eax
	movq	%rdx, %rcx
	andq	$-4, %rcx
	leaq	24(%rdi), %r8
	leaq	(,%rdx,8), %r9
	leaq	(%r9,%r9,2), %r10
	movq	%rdx, %r11
	shlq	$5, %r11
	movq	%rdx, %rbx
	shlq	$4, %rbx
	xorl	%r14d, %r14d
	jmp	.LBB0_2
	.loc	1 0 5                           # :0:5
.Ltmp0:
	.p2align	4
.LBB0_7:                                #   in Loop: Header=BB0_2 Depth=1
	.loc	1 9 36 is_stmt 1                # part1/src/transpose.cpp:9:36
	incq	%r14
	.loc	1 9 5 is_stmt 0                 # part1/src/transpose.cpp:9:5
	addq	%r9, %r8
	addq	$8, %rsi
	addq	%r9, %rdi
	.loc	1 9 31                          # part1/src/transpose.cpp:9:31
	cmpq	%rdx, %r14
	.loc	1 9 5                           # part1/src/transpose.cpp:9:5
	je	.LBB0_8
.LBB0_2:                                # =>This Loop Header: Depth=1
                                        #     Child Loop BB0_11 Depth 2
                                        #     Child Loop BB0_6 Depth 2
	.loc	1 0 5                           # part1/src/transpose.cpp:0:5
	cmpq	$4, %rdx
	.loc	1 10 9 is_stmt 1                # part1/src/transpose.cpp:10:9
	jae	.LBB0_10
# %bb.3:                                #   in Loop: Header=BB0_2 Depth=1
	.loc	1 0 9 is_stmt 0                 # part1/src/transpose.cpp:0:9
	xorl	%r15d, %r15d
	jmp	.LBB0_4
	.p2align	4
.LBB0_10:                               #   in Loop: Header=BB0_2 Depth=1
	movq	%rsi, %r12
	xorl	%r15d, %r15d
	.p2align	4
.LBB0_11:                               #   Parent Loop BB0_2 Depth=1
                                        # =>  This Inner Loop Header: Depth=2
	.loc	1 11 28 is_stmt 1               # part1/src/transpose.cpp:11:28
	movsd	-24(%r8,%r15,8), %xmm0          # xmm0 = mem[0],zero
	.loc	1 11 26 is_stmt 0               # part1/src/transpose.cpp:11:26
	movsd	%xmm0, (%r12)
	.loc	1 11 28                         # part1/src/transpose.cpp:11:28
	movsd	-16(%r8,%r15,8), %xmm0          # xmm0 = mem[0],zero
	.loc	1 11 26                         # part1/src/transpose.cpp:11:26
	movsd	%xmm0, (%r12,%r9)
	.loc	1 11 28                         # part1/src/transpose.cpp:11:28
	movsd	-8(%r8,%r15,8), %xmm0           # xmm0 = mem[0],zero
	.loc	1 11 26                         # part1/src/transpose.cpp:11:26
	movsd	%xmm0, (%r12,%rbx)
	.loc	1 11 28                         # part1/src/transpose.cpp:11:28
	movsd	(%r8,%r15,8), %xmm0             # xmm0 = mem[0],zero
	.loc	1 11 26                         # part1/src/transpose.cpp:11:26
	movsd	%xmm0, (%r12,%r10)
	.loc	1 10 40 is_stmt 1               # part1/src/transpose.cpp:10:40
	addq	$4, %r15
	.loc	1 10 9 is_stmt 0                # part1/src/transpose.cpp:10:9
	addq	%r11, %r12
	cmpq	%r15, %rcx
	jne	.LBB0_11
.LBB0_4:                                #   in Loop: Header=BB0_2 Depth=1
	.loc	1 0 9                           # part1/src/transpose.cpp:0:9
	testq	%rax, %rax
	.loc	1 10 9 is_stmt 1                # part1/src/transpose.cpp:10:9
	je	.LBB0_7
# %bb.5:                                #   in Loop: Header=BB0_2 Depth=1
	movq	%r9, %r12
	imulq	%r15, %r12
	addq	%rsi, %r12
	leaq	(%rdi,%r15,8), %r15
	xorl	%r13d, %r13d
	.loc	1 0 9 is_stmt 0                 # :0:9
.Ltmp1:
	.p2align	4
.LBB0_6:                                #   Parent Loop BB0_2 Depth=1
                                        # =>  This Inner Loop Header: Depth=2
	.loc	1 11 28 is_stmt 1               # part1/src/transpose.cpp:11:28
	movsd	(%r15,%r13,8), %xmm0            # xmm0 = mem[0],zero
	.loc	1 11 26 is_stmt 0               # part1/src/transpose.cpp:11:26
	movsd	%xmm0, (%r12)
	.loc	1 10 9 is_stmt 1                # part1/src/transpose.cpp:10:9
	incq	%r13
	addq	%r9, %r12
	cmpq	%r13, %rax
	jne	.LBB0_6
	jmp	.LBB0_7
.LBB0_8:
	.loc	1 0 9 is_stmt 0                 # part1/src/transpose.cpp:0:9
	popq	%rbx
	.cfi_def_cfa_offset 40
	popq	%r12
	.cfi_def_cfa_offset 32
	popq	%r13
	.cfi_def_cfa_offset 24
	popq	%r14
	.cfi_def_cfa_offset 16
	popq	%r15
	.cfi_def_cfa_offset 8
	.cfi_restore %rbx
	.cfi_restore %r12
	.cfi_restore %r13
	.cfi_restore %r14
	.cfi_restore %r15
.LBB0_9:
	.loc	1 14 1 is_stmt 1                # part1/src/transpose.cpp:14:1
	retq
.Ltmp2:
.Lfunc_end0:
	.size	_Z9transposePKdPdm, .Lfunc_end0-_Z9transposePKdPdm
	.cfi_endproc
                                        # -- End function
	.section	.debug_abbrev,"",@progbits
	.byte	1                               # Abbreviation Code
	.byte	17                              # DW_TAG_compile_unit
	.byte	0                               # DW_CHILDREN_no
	.byte	37                              # DW_AT_producer
	.byte	14                              # DW_FORM_strp
	.byte	19                              # DW_AT_language
	.byte	5                               # DW_FORM_data2
	.byte	3                               # DW_AT_name
	.byte	14                              # DW_FORM_strp
	.byte	16                              # DW_AT_stmt_list
	.byte	23                              # DW_FORM_sec_offset
	.byte	27                              # DW_AT_comp_dir
	.byte	14                              # DW_FORM_strp
	.byte	17                              # DW_AT_low_pc
	.byte	1                               # DW_FORM_addr
	.byte	18                              # DW_AT_high_pc
	.byte	6                               # DW_FORM_data4
	.byte	0                               # EOM(1)
	.byte	0                               # EOM(2)
	.byte	0                               # EOM(3)
	.section	.debug_info,"",@progbits
.Lcu_begin0:
	.long	.Ldebug_info_end0-.Ldebug_info_start0 # Length of Unit
.Ldebug_info_start0:
	.short	4                               # DWARF version number
	.long	.debug_abbrev                   # Offset Into Abbrev. Section
	.byte	8                               # Address Size (in bytes)
	.byte	1                               # Abbrev [1] 0xb:0x1f DW_TAG_compile_unit
	.long	.Linfo_string0                  # DW_AT_producer
	.short	33                              # DW_AT_language
	.long	.Linfo_string1                  # DW_AT_name
	.long	.Lline_table_start0             # DW_AT_stmt_list
	.long	.Linfo_string2                  # DW_AT_comp_dir
	.quad	.Lfunc_begin0                   # DW_AT_low_pc
	.long	.Lfunc_end0-.Lfunc_begin0       # DW_AT_high_pc
.Ldebug_info_end0:
	.section	.debug_str,"MS",@progbits,1
.Linfo_string0:
	.asciz	"clang version 20.1.8 ( 20.1.8-2.module+el8.10.0+23372+3f2ea6fa)" # string offset=0
.Linfo_string1:
	.asciz	"part1/src/transpose.cpp"       # string offset=64
.Linfo_string2:
	.asciz	"/afs/ece.cmu.edu/usr/yzeng2/hw5/18647-hw5" # string offset=88
	.ident	"clang version 20.1.8 ( 20.1.8-2.module+el8.10.0+23372+3f2ea6fa)"
	.section	".note.GNU-stack","",@progbits
	.addrsig
	.section	.debug_line,"",@progbits
.Lline_table_start0:
