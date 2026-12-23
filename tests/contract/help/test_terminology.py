"""Enforce translations/glossary/zh_CN.toml and code-token protection on doc/*.cnx.

The glossary distinguishes display-prose terms (e.g. Buffer -> 缓冲区, Window -> 窗口,
Register -> 寄存器, Tab page -> 标签页) from protected code/tool identifiers
(e.g. :buffer, BufEnter, nvim_win_get_buf, Neovim, CMake, clangd, nullptr).

This contract enforces both sides on every shipped doc/*.cnx file:
1. No forbidden mistranslation declared in zh_CN.toml may appear in doc/*.cnx.
2. Protected commands, events, and API identifiers must never be corrupted with
   Chinese display words (e.g. ':缓冲区', 'vim.诊断', 'nvim_窗口_get_buf').
"""

from __future__ import annotations

import os
import re
import unittest
from pathlib import Path

ROOT = Path(os.environ['NVIM_ZH_ROOT']).resolve()
DOC = ROOT / 'doc'
GLOSSARY = ROOT / 'translations' / 'glossary' / 'zh_CN.toml'

try:
    import tomllib
except ModuleNotFoundError:  # pragma: no cover - Python < 3.11
    import tomli as tomllib  # type: ignore

CORRUPTED_CODE_PATTERNS = (
    re.compile(r':(?:缓冲区|窗口|寄存器|标签页)'),
    re.compile(r'\bvim\.(?:诊断|缓冲区|窗口|寄存器|语言服务)'),
    re.compile(r'\bnvim_(?:窗口|缓冲区|寄存器)_'),
    re.compile(r'(?:缓冲区|窗口|寄存器)(?:Enter|Leave|New|Delete|Add|Read|Write)\b'),
)


def _load_terms() -> list[dict]:
    data = tomllib.loads(GLOSSARY.read_text(encoding='utf-8'))
    return data.get('term', [])


def _forbidden_terms() -> list[tuple[str, list[str]]]:
    result = []
    for term in _load_terms():
        if term.get('domain') is not None:
            continue
        forbidden = [t for t in term.get('forbidden', []) if t]
        if forbidden:
            result.append((term['source'], forbidden))
    return result


class HelpTerminologyTests(unittest.TestCase):
    def test_glossary_declares_display_and_protected_terms(self) -> None:
        terms = _load_terms()
        scopes = {t.get('scope') for t in terms}
        self.assertIn('display', scopes, 'glossary missing display scope terms')
        self.assertIn('protected', scopes, 'glossary missing protected scope terms')
        self.assertTrue(_forbidden_terms(), 'glossary declares no forbidden mistranslations')

    def test_translated_help_never_uses_forbidden_or_corrupted_code_terms(self) -> None:
        translations = sorted(DOC.glob('*.cnx'))
        self.assertTrue(translations, 'no doc/*.cnx translations to check')
        problems: list[str] = []
        forbidden_rules = _forbidden_terms()
        for path in translations:
            text = path.read_text(encoding='utf-8')
            for term, forbidden in forbidden_rules:
                for word in forbidden:
                    if word not in text:
                        continue
                    for number, line in enumerate(text.splitlines(), 1):
                        if word in line:
                            problems.append(
                                f'{path.name}:{number}: forbidden translation {word!r} for {term!r}: '
                                f'{line.strip()[:80]}')
            for pattern in CORRUPTED_CODE_PATTERNS:
                for match in pattern.finditer(text):
                    line_no = text.count('\n', 0, match.start()) + 1
                    problems.append(
                        f'{path.name}:{line_no}: corrupted code identifier {match.group(0)!r}')
        self.assertEqual(problems, [], 'glossary/code violations in doc/*.cnx:\n' + '\n'.join(problems))


if __name__ == '__main__':
    unittest.main(verbosity=1)
