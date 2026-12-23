"""Real terminal UI verification for the lualine.nvim adapter."""
from __future__ import annotations

import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(os.environ['NVIM_ZH_ROOT']) / 'tests/support'))
import adapter_tui as tui

SETUP = "require('lualine').setup({})"


def mode_display(ui, enabled):
    ui.command("lua vim.api.nvim_echo({{ 'LUALINE_MODE=' .. require('lualine.utils.mode').get_mode() }}, false, {})")
    ui.expect('LUALINE_MODE=普通' if enabled else 'LUALINE_MODE=NORMAL', timeout=8)


if __name__ == '__main__':
    tui.run(
        'lualine',
        {'mode_display': mode_display},
        dependencies=('NVIM_ZH_TEST_LUALINE',),
        setup=SETUP,
        verify=True,
    )
