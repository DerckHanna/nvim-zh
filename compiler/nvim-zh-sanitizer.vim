" Optional errorformat for ASan / UBSan / TSan runtime diagnostics with jumps.
if exists('current_compiler')
  finish
endif
let current_compiler = 'nvim-zh-sanitizer'
let s:cpo_save = &cpo
set cpo&vim
CompilerSet errorformat=%f:%l:%c:\ runtime\ error:\ %m,
      \%*[\ ]#%*[0-9]\ 0x%*[0-9a-fA-F]\ in\ %*[^\ ]\ %f:%l:%c,
      \%*[\ ]#%*[0-9]\ 0x%*[0-9a-fA-F]\ in\ %*[^\ ]\ %f:%l:%c\ %.%#,
      \%*[\ ]#%*[0-9]\ 0x%*[0-9a-fA-F]\ in\ %m\ %f:%l:%c,
      \%*[\ ]#%*[0-9]\ 0x%*[0-9a-fA-F]\ in\ %m\ %f:%l:%c\ %.%#,
      \%*[\ ]#%*[0-9]\ %m\ %f:%l:%c\ (%.%#),
      \%*[\ ]#%*[0-9]\ %m\ %f:%l:%c,
      \%+G%.%#
let &cpo = s:cpo_save
unlet s:cpo_save
