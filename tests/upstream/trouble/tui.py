"""Real terminal UI verification for the trouble.nvim adapter."""
from __future__ import annotations

import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(os.environ['NVIM_ZH_ROOT']) / 'tests/support'))
import adapter_tui as tui

SETUP = "require('trouble').setup({})"


def format_and_notify(ui, enabled):
    ui.command(
        "lua local f = require('trouble.format').field({ field = 'severity', value = 1, item = { source = 'diagnostics', severity = 1 }, opts = {} }); vim.api.nvim_echo({{ 'TROUBLE_SEV=' .. f[1].text }}, false, {})"
    )
    ui.expect('TROUBLE_SEV=错误' if enabled else 'TROUBLE_SEV=ERROR', timeout=8)


if __name__ == '__main__':
    tui.run(
        'trouble',
        {'format_and_notify': format_and_notify},
        dependencies=('NVIM_ZH_TEST_TROUBLE',),
        setup=SETUP,
        verify=True,
    )
