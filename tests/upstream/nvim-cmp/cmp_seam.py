#!/usr/bin/env python3
"""Pinned nvim-cmp formatter evidence and full Help parity."""
import hashlib
from collections import Counter
import json
from adapter_manifest import upstreams
from help_parity import example_blocks, links, tags
import os
from pathlib import Path
import re

ROOT = Path(os.environ['NVIM_ZH_ROOT']).resolve()


def require(condition: bool, message: str) -> None:
    """Keep gate checks active under PYTHONOPTIMIZE and python -O."""
    if not condition:
        raise AssertionError(message)


upstream = os.environ.get('NVIM_ZH_TEST_NVIM_CMP')
if not upstream:
    print('CMP_PUBLIC_SEAM_SMOKE=FAIL set NVIM_ZH_TEST_NVIM_CMP=/fixed/nvim-cmp')
    raise SystemExit(1)
root = Path(upstream).resolve()
manifest = upstreams(ROOT / 'manifests' / 'upstreams.json')['upstreams']['nvim-cmp']
spec = json.loads((ROOT / 'manifests/adapters/nvim-cmp.json').read_text(encoding='utf-8'))
require(spec['status'] == 'implemented', 'nvim-cmp adapter policy changed')
require(manifest['commit'] == spec['targets']['baseline']['commit'], 'unexpected nvim-cmp commit')
require('lua/cmp/entry.lua' in manifest['sources'], 'nvim-cmp entry.lua is not pinned')
for name, metadata in manifest['sources'].items():
    data = (root / name).read_bytes()
    actual = hashlib.sha256(data).hexdigest()
    require(actual == metadata['sha256'], f'{name}: {actual} != {metadata["sha256"]}')
default = (root / 'lua/cmp/config/default.lua').read_text(encoding='utf-8')
entry = (root / 'lua/cmp/entry.lua').read_text(encoding='utf-8')
require('format = function(_, vim_item)\n        return vim_item\n      end' in default,
        'nvim-cmp default formatter seam changed')
for field in ('abbr', 'kind', 'menu'):
    require(f'vim_item.{field} = str.oneline' in entry, f'nvim-cmp source field changed: {field}')
english = (root / 'doc/cmp.txt').read_text(encoding='utf-8')
chinese = (ROOT / 'translations/help/adapters/nvim-cmp/cmp.cnx').read_text(encoding='utf-8')
require(Counter(tags(chinese)) == Counter(tags(english)), 'nvim-cmp Help tags changed')
require(links(chinese) == links(english), 'nvim-cmp Help links changed')
require(Counter(example_blocks(chinese)) == Counter(example_blocks(english)), 'nvim-cmp Help examples changed')
# This pinned example has no opening fence.
icon_example = re.search(r'^      local function set_colors\(str\)\n(?:[^\n]+\n)+?(?=^<$)', english, re.M)
require(icon_example is not None and icon_example[0] in chinese, 'nvim-cmp icon formatter example changed')
print(f'CMP_PUBLIC_SEAM_SMOKE=PASS nvim-cmp={manifest["commit"][:7]} hashes={len(manifest["sources"])} formatter=identity help=full')
