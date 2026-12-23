"""Real terminal UI verification for the render-markdown.nvim adapter."""
from __future__ import annotations

import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(os.environ['NVIM_ZH_ROOT']) / 'tests/support'))
import adapter_tui as tui

SETUP = "require('render-markdown').setup({})"


def health_check(ui, enabled):
    ui.command('checkhealth render-markdown')
    ui.expect('render-markdown.nvim [版本]' if enabled else 'render-markdown.nvim [versions]', timeout=10)


if __name__ == '__main__':
    tui.run(
        'render-markdown',
        {'health_check': health_check},
        dependencies=('NVIM_ZH_TEST_RENDER_MARKDOWN',),
        setup=SETUP,
        verify=True,
    )
