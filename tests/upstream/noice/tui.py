"""Real terminal UI verification for the noice.nvim adapter."""
from __future__ import annotations

import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(os.environ['NVIM_ZH_ROOT']) / 'tests/support'))
import adapter_tui as tui

SETUP = """
require('noice').setup({
  cmdline = { enabled = false },
  messages = { enabled = false },
  popupmenu = { enabled = false },
  notify = { enabled = true, view = 'mini' },
  lsp = { progress = { enabled = false }, hover = { enabled = true }, signature = { enabled = false } },
  health = { checker = false },
})
"""


def notify_and_health(ui, enabled):
    tui.assert_lua(ui, "vim.notify == require('noice.source.notify').notify", 'NOICE_NOTIFY_ID')
    if enabled:
        tui.assert_lua(ui, "require('nvim-zh').status().ui.notify.bridged_by == 'noice'", 'NOICE_BRIDGED')
    ui.command("lua vim.notify('No information available')")
    ui.expect('没有可用信息' if enabled else 'No information available', timeout=8)
    ui.command('checkhealth noice')
    ui.expect('当前图形界面应可正常工作' if enabled else "You're using a GUI that should work ok", timeout=10)


if __name__ == '__main__':
    tui.run(
        'noice',
        {'notify_and_health': notify_and_health},
        dependencies=('NVIM_ZH_TEST_NUI', 'NVIM_ZH_TEST_NOICE'),
        setup=SETUP,
        verify=True,
    )
