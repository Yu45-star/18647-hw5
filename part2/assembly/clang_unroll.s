	.file	"transpose.cpp"
	.text
	.globl	_Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd # -- Begin function _Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd
	.p2align	4
	.type	_Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd,@function
_Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd: # @_Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd
.Lfunc_begin0:
	.file	1 "/afs/ece.cmu.edu/usr/yzeng2/hw5/18647-hw5" "part2/src/transpose.cpp"
	.loc	1 15 0                          # part2/src/transpose.cpp:15:0
	.cfi_sections .debug_frame
	.cfi_startproc
# %bb.0:
	pushq	%rbp
	.cfi_def_cfa_offset 16
	pushq	%r15
	.cfi_def_cfa_offset 24
	pushq	%r14
	.cfi_def_cfa_offset 32
	pushq	%r13
	.cfi_def_cfa_offset 40
	pushq	%r12
	.cfi_def_cfa_offset 48
	pushq	%rbx
	.cfi_def_cfa_offset 56
	.cfi_offset %rbx, -56
	.cfi_offset %r12, -48
	.cfi_offset %r13, -40
	.cfi_offset %r14, -32
	.cfi_offset %r15, -24
	.cfi_offset %rbp, -16
	movq	%r8, -8(%rsp)                   # 8-byte Spill
.Ltmp0:
	.loc	1 17 23 prologue_end            # part2/src/transpose.cpp:17:23
	testl	%edi, %edi
	movl	%edi, -12(%rsp)                 # 4-byte Spill
	.loc	1 17 5 is_stmt 0                # part2/src/transpose.cpp:17:5
	jle	.LBB0_1
# %bb.2:
	.loc	1 0 5                           # part2/src/transpose.cpp:0:5
	movq	56(%rsp), %rax
	.loc	1 17 23                         # part2/src/transpose.cpp:17:23
	movl	%edi, %r10d
	.loc	1 20 26 is_stmt 1               # part2/src/transpose.cpp:20:26
	movl	(%rsi), %r8d
	xorl	%r14d, %r14d
	xorl	%r11d, %r11d
	jmp	.LBB0_3
	.loc	1 0 26 is_stmt 0                # :0:26
.Ltmp1:
	.p2align	4
.LBB0_20:                               #   in Loop: Header=BB0_3 Depth=1
	.loc	1 17 28 is_stmt 1               # part2/src/transpose.cpp:17:28
	incq	%r14
	.loc	1 17 23 is_stmt 0               # part2/src/transpose.cpp:17:23
	cmpq	%r10, %r14
	.loc	1 17 5                          # part2/src/transpose.cpp:17:5
	je	.LBB0_21
.LBB0_3:                                # =>This Loop Header: Depth=1
                                        #     Child Loop BB0_4 Depth 2
                                        #       Child Loop BB0_6 Depth 3
                                        #       Child Loop BB0_10 Depth 3
	.loc	1 0 5                           # part2/src/transpose.cpp:0:5
	movq	-8(%rsp), %rdi                  # 8-byte Reload
	.loc	1 18 16 is_stmt 1               # part2/src/transpose.cpp:18:16
	movl	%r11d, (%rdi,%r14,4)
	movl	%r8d, %ebp
	xorl	%r15d, %r15d
	jmp	.LBB0_4
	.loc	1 0 16 is_stmt 0                # :0:16
.Ltmp2:
	.p2align	4
.LBB0_19:                               #   in Loop: Header=BB0_4 Depth=2
	incq	%r15
	.loc	1 19 27 is_stmt 1               # part2/src/transpose.cpp:19:27
	cmpq	%r10, %r15
	.loc	1 19 9 is_stmt 0                # part2/src/transpose.cpp:19:9
	je	.LBB0_20
.LBB0_4:                                #   Parent Loop BB0_3 Depth=1
                                        # =>  This Loop Header: Depth=2
                                        #       Child Loop BB0_6 Depth 3
                                        #       Child Loop BB0_10 Depth 3
	.loc	1 20 26 is_stmt 1               # part2/src/transpose.cpp:20:26
	movl	%ebp, %r12d
	movl	4(%rsi,%r15,4), %ebp
	.loc	1 20 35 is_stmt 0               # part2/src/transpose.cpp:20:35
	cmpl	%ebp, %r12d
	.loc	1 20 13                         # part2/src/transpose.cpp:20:13
	jge	.LBB0_19
# %bb.5:                                #   in Loop: Header=BB0_4 Depth=2
	movslq	%r12d, %rbx
	movl	%ebp, %r13d
	subl	%r12d, %r13d
	movq	%rbx, %r12
	andl	$3, %r13d
	jne	.LBB0_6
.LBB0_9:                                #   in Loop: Header=BB0_4 Depth=2
	.loc	1 20 0                          # part2/src/transpose.cpp:20:0
	movslq	%ebp, %r13
	.loc	1 20 13                         # part2/src/transpose.cpp:20:13
	subq	%r13, %rbx
	cmpq	$-4, %rbx
	jbe	.LBB0_10
	jmp	.LBB0_19
	.loc	1 0 13                          # :0:13
.Ltmp3:
	.p2align	4
.LBB0_8:                                #   in Loop: Header=BB0_6 Depth=3
	.loc	1 20 48 is_stmt 1               # part2/src/transpose.cpp:20:48
	incq	%r12
	.loc	1 20 13 is_stmt 0               # part2/src/transpose.cpp:20:13
	decq	%r13
	je	.LBB0_9
.LBB0_6:                                #   Parent Loop BB0_3 Depth=1
                                        #     Parent Loop BB0_4 Depth=2
                                        # =>    This Inner Loop Header: Depth=3
	.loc	1 21 21 is_stmt 1               # part2/src/transpose.cpp:21:21
	movl	(%rdx,%r12,4), %edi
	.loc	1 21 27 is_stmt 0               # part2/src/transpose.cpp:21:27
	cmpq	%rdi, %r14
	jne	.LBB0_8
# %bb.7:                                #   in Loop: Header=BB0_6 Depth=3
	.loc	1 22 21 is_stmt 1               # part2/src/transpose.cpp:22:21
	movslq	%r11d, %r11
	.loc	1 22 30 is_stmt 0               # part2/src/transpose.cpp:22:30
	movl	%r15d, (%r9,%r11,4)
	.loc	1 23 31 is_stmt 1               # part2/src/transpose.cpp:23:31
	vmovsd	(%rcx,%r12,8), %xmm0            # xmm0 = mem[0],zero
	.loc	1 23 29 is_stmt 0               # part2/src/transpose.cpp:23:29
	vmovsd	%xmm0, (%rax,%r11,8)
	.loc	1 24 21 is_stmt 1               # part2/src/transpose.cpp:24:21
	incl	%r11d
	jmp	.LBB0_8
	.loc	1 0 21 is_stmt 0                # :0:21
.Ltmp4:
	.p2align	4
.LBB0_18:                               #   in Loop: Header=BB0_10 Depth=3
	.loc	1 20 48 is_stmt 1               # part2/src/transpose.cpp:20:48
	addq	$4, %r12
	.loc	1 20 35 is_stmt 0               # part2/src/transpose.cpp:20:35
	cmpq	%r12, %r13
	.loc	1 20 13                         # part2/src/transpose.cpp:20:13
	je	.LBB0_19
.LBB0_10:                               #   Parent Loop BB0_3 Depth=1
                                        #     Parent Loop BB0_4 Depth=2
                                        # =>    This Inner Loop Header: Depth=3
	.loc	1 21 21 is_stmt 1               # part2/src/transpose.cpp:21:21
	movl	(%rdx,%r12,4), %edi
	.loc	1 21 27 is_stmt 0               # part2/src/transpose.cpp:21:27
	cmpq	%rdi, %r14
	je	.LBB0_11
# %bb.12:                               #   in Loop: Header=BB0_10 Depth=3
	.loc	1 21 21                         # part2/src/transpose.cpp:21:21
	movl	4(%rdx,%r12,4), %edi
	.loc	1 21 27                         # part2/src/transpose.cpp:21:27
	cmpq	%rdi, %r14
	je	.LBB0_13
.LBB0_14:                               #   in Loop: Header=BB0_10 Depth=3
	.loc	1 21 21                         # part2/src/transpose.cpp:21:21
	movl	8(%rdx,%r12,4), %edi
	.loc	1 21 27                         # part2/src/transpose.cpp:21:27
	cmpq	%rdi, %r14
	je	.LBB0_15
.LBB0_16:                               #   in Loop: Header=BB0_10 Depth=3
	.loc	1 21 21                         # part2/src/transpose.cpp:21:21
	movl	12(%rdx,%r12,4), %edi
	.loc	1 21 27                         # part2/src/transpose.cpp:21:27
	cmpq	%rdi, %r14
	jne	.LBB0_18
	jmp	.LBB0_17
	.loc	1 0 27                          # :0:27
.Ltmp5:
	.p2align	4
.LBB0_11:                               #   in Loop: Header=BB0_10 Depth=3
	.loc	1 22 21 is_stmt 1               # part2/src/transpose.cpp:22:21
	movslq	%r11d, %r11
	.loc	1 22 30 is_stmt 0               # part2/src/transpose.cpp:22:30
	movl	%r15d, (%r9,%r11,4)
	.loc	1 23 31 is_stmt 1               # part2/src/transpose.cpp:23:31
	vmovsd	(%rcx,%r12,8), %xmm0            # xmm0 = mem[0],zero
	.loc	1 23 29 is_stmt 0               # part2/src/transpose.cpp:23:29
	vmovsd	%xmm0, (%rax,%r11,8)
	.loc	1 24 21 is_stmt 1               # part2/src/transpose.cpp:24:21
	incl	%r11d
	.loc	1 21 21                         # part2/src/transpose.cpp:21:21
	movl	4(%rdx,%r12,4), %edi
	.loc	1 21 27 is_stmt 0               # part2/src/transpose.cpp:21:27
	cmpq	%rdi, %r14
	jne	.LBB0_14
.LBB0_13:                               #   in Loop: Header=BB0_10 Depth=3
	.loc	1 22 21 is_stmt 1               # part2/src/transpose.cpp:22:21
	movslq	%r11d, %r11
	.loc	1 22 30 is_stmt 0               # part2/src/transpose.cpp:22:30
	movl	%r15d, (%r9,%r11,4)
	.loc	1 23 31 is_stmt 1               # part2/src/transpose.cpp:23:31
	vmovsd	8(%rcx,%r12,8), %xmm0           # xmm0 = mem[0],zero
	.loc	1 23 29 is_stmt 0               # part2/src/transpose.cpp:23:29
	vmovsd	%xmm0, (%rax,%r11,8)
	.loc	1 24 21 is_stmt 1               # part2/src/transpose.cpp:24:21
	incl	%r11d
	.loc	1 21 21                         # part2/src/transpose.cpp:21:21
	movl	8(%rdx,%r12,4), %edi
	.loc	1 21 27 is_stmt 0               # part2/src/transpose.cpp:21:27
	cmpq	%rdi, %r14
	jne	.LBB0_16
.LBB0_15:                               #   in Loop: Header=BB0_10 Depth=3
	.loc	1 22 21 is_stmt 1               # part2/src/transpose.cpp:22:21
	movslq	%r11d, %r11
	.loc	1 22 30 is_stmt 0               # part2/src/transpose.cpp:22:30
	movl	%r15d, (%r9,%r11,4)
	.loc	1 23 31 is_stmt 1               # part2/src/transpose.cpp:23:31
	vmovsd	16(%rcx,%r12,8), %xmm0          # xmm0 = mem[0],zero
	.loc	1 23 29 is_stmt 0               # part2/src/transpose.cpp:23:29
	vmovsd	%xmm0, (%rax,%r11,8)
	.loc	1 24 21 is_stmt 1               # part2/src/transpose.cpp:24:21
	incl	%r11d
	.loc	1 21 21                         # part2/src/transpose.cpp:21:21
	movl	12(%rdx,%r12,4), %edi
	.loc	1 21 27 is_stmt 0               # part2/src/transpose.cpp:21:27
	cmpq	%rdi, %r14
	jne	.LBB0_18
.LBB0_17:                               #   in Loop: Header=BB0_10 Depth=3
	.loc	1 22 21 is_stmt 1               # part2/src/transpose.cpp:22:21
	movslq	%r11d, %r11
	.loc	1 22 30 is_stmt 0               # part2/src/transpose.cpp:22:30
	movl	%r15d, (%r9,%r11,4)
	.loc	1 23 31 is_stmt 1               # part2/src/transpose.cpp:23:31
	vmovsd	24(%rcx,%r12,8), %xmm0          # xmm0 = mem[0],zero
	.loc	1 23 29 is_stmt 0               # part2/src/transpose.cpp:23:29
	vmovsd	%xmm0, (%rax,%r11,8)
	.loc	1 24 21 is_stmt 1               # part2/src/transpose.cpp:24:21
	incl	%r11d
	jmp	.LBB0_18
.LBB0_1:
	.loc	1 0 21 is_stmt 0                # part2/src/transpose.cpp:0:21
	xorl	%r11d, %r11d
.LBB0_21:
	.loc	1 29 5 is_stmt 1                # part2/src/transpose.cpp:29:5
	movslq	-12(%rsp), %rax                 # 4-byte Folded Reload
	movq	-8(%rsp), %rcx                  # 8-byte Reload
	.loc	1 29 12 is_stmt 0               # part2/src/transpose.cpp:29:12
	movl	%r11d, (%rcx,%rax,4)
	.loc	1 30 1 epilogue_begin is_stmt 1 # part2/src/transpose.cpp:30:1
	popq	%rbx
	.cfi_def_cfa_offset 48
	popq	%r12
	.cfi_def_cfa_offset 40
	popq	%r13
	.cfi_def_cfa_offset 32
	popq	%r14
	.cfi_def_cfa_offset 24
	popq	%r15
	.cfi_def_cfa_offset 16
	popq	%rbp
	.cfi_def_cfa_offset 8
	retq
.Ltmp6:
.Lfunc_end0:
	.size	_Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd, .Lfunc_end0-_Z18transpose_csr_scaniPKiS0_PKdPiS3_Pd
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
	.asciz	"part2/src/transpose.cpp"       # string offset=64
.Linfo_string2:
	.asciz	"/afs/ece.cmu.edu/usr/yzeng2/hw5/18647-hw5" # string offset=88
	.ident	"clang version 20.1.8 ( 20.1.8-2.module+el8.10.0+23372+3f2ea6fa)"
	.section	".note.GNU-stack","",@progbits
	.addrsig
	.section	.debug_line,"",@progbits
.Lline_table_start0:
