" Optional errorformat for CTest / Catch2 output with source-location jumps.
if exists('current_compiler')
  finish
endif
let current_compiler = 'nvim-zh-ctest'
let s:cpo_save = &cpo
set cpo&vim
CompilerSet errorformat=%f:%l:%c:\ FAILED:\ %m,
      \%f:%l:\ FAILED:,
      \%f:%l:\ FAILED:\ %m,
      \%f:%l:%c:\ error:\ %m,
      \%+G%.%#
let &cpo = s:cpo_save
unlet s:cpo_save
