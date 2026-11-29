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
	je	.LBB0_11
# %bb.1:
	pushq	%r14
	.cfi_def_cfa_offset 16
	pushq	%rbx
	.cfi_def_cfa_offset 24
	.cfi_offset %rbx, -24
	.cfi_offset %r14, -16
	movq	%rdx, %rax
	andq	$-4, %rax
	leaq	(,%rdx,8), %rcx
	leaq	(%rcx,%rcx,2), %r8
	movq	%rdx, %r9
	shlq	$5, %r9
	movq	%rdx, %r10
	shlq	$4, %r10
	xorl	%r11d, %r11d
	jmp	.LBB0_2
	.loc	1 0 5                           # :0:5
.Ltmp0:
	.p2align	4
.LBB0_9:                                #   in Loop: Header=BB0_2 Depth=1
	.loc	1 9 36 is_stmt 1                # part1/src/transpose.cpp:9:36
	incq	%r11
	.loc	1 9 5 is_stmt 0                 # part1/src/transpose.cpp:9:5
	addq	$8, %rsi
	addq	%rcx, %rdi
	.loc	1 9 31                          # part1/src/transpose.cpp:9:31
	cmpq	%rdx, %r11
	.loc	1 9 5                           # part1/src/transpose.cpp:9:5
	je	.LBB0_10
.LBB0_2:                                # =>This Loop Header: Depth=1
                                        #     Child Loop BB0_5 Depth 2
                                        #     Child Loop BB0_8 Depth 2
	.loc	1 0 5                           # part1/src/transpose.cpp:0:5
	cmpq	$4, %rdx
	.loc	1 10 9 is_stmt 1                # part1/src/transpose.cpp:10:9
	jae	.LBB0_4
# %bb.3:                                #   in Loop: Header=BB0_2 Depth=1
	.loc	1 0 9 is_stmt 0                 # part1/src/transpose.cpp:0:9
	xorl	%ebx, %ebx
	.loc	1 10 9                          # part1/src/transpose.cpp:10:9
	jmp	.LBB0_7
	.loc	1 0 9                           # :0:9
.Ltmp1:
	.p2align	4
.LBB0_4:                                #   in Loop: Header=BB0_2 Depth=1
	movq	%rsi, %rbx
	xorl	%r14d, %r14d
	.p2align	4
.LBB0_5:                                #   Parent Loop BB0_2 Depth=1
                                        # =>  This Inner Loop Header: Depth=2
	.loc	1 11 26 is_stmt 1               # part1/src/transpose.cpp:11:26
	vmovsd	(%rdi,%r14,8), %xmm0            # xmm0 = mem[0],zero
	vmovsd	8(%rdi,%r14,8), %xmm1           # xmm1 = mem[0],zero
	vmovsd	16(%rdi,%r14,8), %xmm2          # xmm2 = mem[0],zero
	vmovsd	24(%rdi,%r14,8), %xmm3          # xmm3 = mem[0],zero
	vmovsd	%xmm0, (%rbx)
	vmovsd	%xmm1, (%rbx,%rcx)
	vmovsd	%xmm2, (%rbx,%r10)
	vmovsd	%xmm3, (%rbx,%r8)
	.loc	1 10 40                         # part1/src/transpose.cpp:10:40
	addq	$4, %r14
	addq	%r9, %rbx
	cmpq	%r14, %rax
	jne	.LBB0_5
# %bb.6:                                #   in Loop: Header=BB0_2 Depth=1
	.loc	1 0 40 is_stmt 0                # part1/src/transpose.cpp:0:40
	movq	%rax, %rbx
	cmpq	%rax, %rdx
	.loc	1 10 9                          # part1/src/transpose.cpp:10:9
	je	.LBB0_9
.LBB0_7:                                #   in Loop: Header=BB0_2 Depth=1
	movq	%rcx, %r14
	imulq	%rbx, %r14
	addq	%rsi, %r14
	.loc	1 0 9                           # :0:9
.Ltmp2:
	.p2align	4
.LBB0_8:                                #   Parent Loop BB0_2 Depth=1
                                        # =>  This Inner Loop Header: Depth=2
	.loc	1 11 28 is_stmt 1               # part1/src/transpose.cpp:11:28
	vmovsd	(%rdi,%rbx,8), %xmm0            # xmm0 = mem[0],zero
	.loc	1 11 26 is_stmt 0               # part1/src/transpose.cpp:11:26
	vmovsd	%xmm0, (%r14)
	.loc	1 10 40 is_stmt 1               # part1/src/transpose.cpp:10:40
	incq	%rbx
	.loc	1 10 35 is_stmt 0               # part1/src/transpose.cpp:10:35
	addq	%rcx, %r14
	cmpq	%rbx, %rdx
	.loc	1 10 9                          # part1/src/transpose.cpp:10:9
	jne	.LBB0_8
	jmp	.LBB0_9
.LBB0_10:
	.loc	1 0 9                           # part1/src/transpose.cpp:0:9
	popq	%rbx
	.cfi_def_cfa_offset 16
	popq	%r14
	.cfi_def_cfa_offset 8
	.cfi_restore %rbx
	.cfi_restore %r14
.LBB0_11:
	.loc	1 14 1 is_stmt 1                # part1/src/transpose.cpp:14:1
	retq
.Ltmp3:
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
