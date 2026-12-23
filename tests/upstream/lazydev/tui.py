"""Real terminal UI verification for the lazydev.nvim adapter."""
from __future__ import annotations

import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(os.environ['NVIM_ZH_ROOT']) / 'tests/support'))
import adapter_tui as tui

SETUP = "require('lazydev').setup({})"


def notify_display(ui, enabled):
    ui.command("lua require('lazydev.util').notify('Invalid command')")
    ui.expect('无效命令' if enabled else 'Invalid command', timeout=8)


if __name__ == '__main__':
    tui.run(
        'lazydev',
        {'notify_display': notify_display},
        dependencies=('NVIM_ZH_TEST_LAZYDEV',),
        setup=SETUP,
        verify=True,
    )
