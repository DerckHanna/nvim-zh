"""Offline tests for tools/translate_batch.py (no network access)."""

from __future__ import annotations

import email.message
import io
import json
import sys
import tempfile
import unittest
import urllib.error
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import translate_batch as tb  # noqa: E402


class FakeResponse:
    def __init__(self, payload: dict):
        self._data = json.dumps(payload, ensure_ascii=False).encode("utf-8")

    def read(self) -> bytes:
        return self._data

    def __enter__(self):
        return self

    def __exit__(self, *_):
        return False


def chat_ok(content: str, *, finish_reason: str = "stop", model: str = tb.API_MODEL_ID) -> FakeResponse:
    return FakeResponse({
        "model": model,
        "choices": [{"finish_reason": finish_reason, "message": {"content": content}}],
    })


class TranslateBatchTests(unittest.TestCase):
    def test_protect_and_restore_placeholders_and_help_tokens(self) -> None:
        src = "Use `:buffer` or |:buffer| with 'demo.cpp', %s, %d, %%, {name}, and %0"
        prot = tb.protect_text(src, mode="help", clangd=True)
        self.assertIn("缓冲区", "缓冲区")
        # Backtick, link, quoted filename, %s, %d, %%, {name}, %0 must all be masked
        for raw in ("`:buffer`", "|:buffer|", "'demo.cpp'", "%s", "%d", "%%", "{name}", "%0"):
            self.assertNotIn(raw, prot.masked)
        fake_zh = prot.masked.replace("Use ", "使用 ").replace(" or ", " 或 ").replace(" with ", " 搭配 ").replace(", and ", " 和 ")
        restored, errs = tb.validate_translation(src, fake_zh, prot, mode="help")
        self.assertEqual(errs, [])
        for raw in ("`:buffer`", "|:buffer|", "'demo.cpp'", "%s", "%d", "%%", "{name}", "%0"):
            self.assertIn(raw, restored)

    def test_buffer_in_picker_vs_colon_buffer_in_help(self) -> None:
        p1 = tb.protect_text("Close Buffer", mode="ui")
        self.assertEqual(p1.tokens, [])  # Buffer is translatable in UI!
        p2 = tb.protect_text("Run :buffer to switch buffers", mode="help")
        self.assertEqual([orig for _, orig, _ in p2.tokens], [":buffer"])

    def test_corrupted_marker_and_traditional_chars_rejected(self) -> None:
        src = "Failed to open 'demo.cpp' (%d bytes)"
        prot = tb.protect_text(src, mode="ui")
        _, errs_corrupt = tb.validate_translation(src, "无法打开 __KEEP_9999__", prot)
        self.assertTrue(any("token_mismatch" in e for e in errs_corrupt))
        # Reversed printf order rejected
        src2 = "Read %s (%d)"
        prot2 = tb.protect_text(src2, mode="ui")
        bad_order = f"读取 {prot2.tokens[1][0]} ({prot2.tokens[0][0]})"
        _, errs_order = tb.validate_translation(src2, bad_order, prot2)
        self.assertTrue(any("printf_order_changed" in e for e in errs_order))
        # Traditional characters rejected
        _, errs_trad = tb.validate_translation("Close Buffer", "關閉緩衝區", tb.protect_text("Close Buffer"))
        self.assertTrue(any("traditional_chars" in e for e in errs_trad))

    def test_parse_batch_json_rejects_out_of_order_duplicate_missing_and_fences(self) -> None:
        _, err_ord = tb.parse_batch_json(
            json.dumps([{"id": "b", "translation": "乙"}, {"id": "a", "translation": "甲"}]),
            ["a", "b"],
        )
        self.assertEqual(err_ord, "out_of_order_ids")
        _, err_dup = tb.parse_batch_json(
            json.dumps([{"id": "a", "translation": "甲"}, {"id": "a", "translation": "甲"}]),
            ["a", "b"],
        )
        self.assertIn("duplicate_id", err_dup or "")
        _, err_miss = tb.parse_batch_json(
            json.dumps([{"id": "a", "translation": "甲"}]),
            ["a", "b"],
        )
        self.assertIn("count_mismatch", err_miss or "")
        _, err_fence = tb.parse_batch_json("```json\n[]\n```", [])
        self.assertEqual(err_fence, "unexpected_code_fence")

    def test_rate_limit_retry_after_and_timeout_backoff(self) -> None:
        sleeps: list[float] = []
        calls = {"n": 0}

        def fake_urlopen(req, timeout=0):
            calls["n"] += 1
            if calls["n"] == 1:
                hdrs = email.message.Message()
                hdrs["Retry-After"] = "3"
                raise urllib.error.HTTPError(req.full_url, 429, "Too Many Requests", hdrs, io.BytesIO(b""))
            if calls["n"] == 2:
                raise TimeoutError("timed out")
            return chat_ok("关闭缓冲区")

        client = tb.IndexTranslateClient(sleep_fn=sleeps.append, urlopen_fn=fake_urlopen)
        text, reason, _ = client.chat("prompt")
        self.assertEqual(text, "关闭缓冲区")
        self.assertEqual(reason, "stop")
        self.assertEqual(client.retries, 2)
        self.assertEqual(sleeps[0], 3.0)
        self.assertGreater(sleeps[1], 0.0)

    def test_truncation_splits_batch_and_checkpoint_resumes_without_overwriting_approved(self) -> None:
        calls = {"n": 0}

        def fake_urlopen(req, timeout=0):
            calls["n"] += 1
            body = json.loads(req.data.decode("utf-8"))
            prompt = body["messages"][0]["content"]
            # First batch call returns truncated length -> must NOT merge, must split!
            if calls["n"] == 1:
                return chat_ok('[{"id": "i1", "translation": "一"}', finish_reason="length")
            # Single-item calls succeed
            if "Close Buffer" in prompt:
                return chat_ok("关闭缓冲区")
            if "Open File" in prompt:
                return chat_ok("打开文件")
            if "Save All" in prompt:
                return chat_ok("全部保存")
            return chat_ok("译文")

        with tempfile.TemporaryDirectory() as tmp:
            state_dir = Path(tmp) / "state"
            client = tb.IndexTranslateClient(sleep_fn=lambda _: None, urlopen_fn=fake_urlopen)
            runner = tb.BatchRunner(state_dir=state_dir, client=client, max_items_per_batch=4)
            items = [
                {"id": "i1", "source": "Close Buffer"},
                {"id": "i2", "source": "Open File"},
                {"id": "i3", "source": "Save All", "existing": "人工审定保存", "approved": True},
            ]
            res1 = runner.translate_items(items, component="ui", context="menu")
            self.assertEqual(res1["i1"]["translation"], "关闭缓冲区")
            self.assertEqual(res1["i2"]["translation"], "打开文件")
            self.assertEqual(res1["i3"]["translation"], "人工审定保存")
            self.assertEqual(res1["i3"]["reused"], True)
            # Interrupt & resume with a fresh runner: zero new API calls!
            calls_before = calls["n"]
            runner2 = tb.BatchRunner(state_dir=state_dir, client=client, max_items_per_batch=4)
            res2 = runner2.translate_items(items, component="ui", context="menu")
            self.assertEqual(calls["n"], calls_before)
            self.assertEqual(res2["i1"]["translation"], "关闭缓冲区")

    def test_retry_failed_and_import_reviewed_protects_human_approved(self) -> None:
        calls = {"n": 0}

        def fake_urlopen(req, timeout=0):
            calls["n"] += 1
            if calls["n"] <= 2:
                return chat_ok("無法開啟")  # Traditional chars -> fails twice -> goes to failed.json
            return chat_ok("无法打开")

        with tempfile.TemporaryDirectory() as tmp:
            state_dir = Path(tmp) / "state"
            client = tb.IndexTranslateClient(sleep_fn=lambda _: None, urlopen_fn=fake_urlopen)
            runner = tb.BatchRunner(state_dir=state_dir, client=client)
            runner.translate_items([{"id": "f1", "source": "Cannot open"}], component="ui", context="err")
            self.assertEqual(len(runner.failed), 1)
            rec = runner.retry_failed()
            self.assertEqual(rec["f1"]["translation"], "无法打开")
            self.assertEqual(len(runner.failed), 0)
            # Mark human approved, then verify agent import cannot overwrite it
            out1 = runner.import_reviewed(
                [{"id": "f1", "component": "ui", "context": "err", "source": "Cannot open", "translation": "人工校订：无法打开"}],
                reviewer="human",
            )
            self.assertEqual(out1["imported"], 1)
            out2 = runner.import_reviewed(
                [{"id": "f1", "component": "ui", "context": "err", "source": "Cannot open", "translation": "覆盖尝试"}],
                reviewer="agent",
            )
            self.assertEqual(out2["skipped_human_approved"], 1)
            k = tb.cache_key_for(component="ui", context="err", source="Cannot open")
            self.assertEqual(runner.cache[k]["translation"], "人工校订：无法打开")
            self.assertEqual(runner.cache[k]["human_review"], "approved")

    def test_concurrent_workers_and_shared_429_backoff(self) -> None:
        import threading

        lock = threading.Lock()
        sleeps: list[float] = []
        state = {"hits": 0}

        def fake_urlopen(req, timeout=0):
            body = json.loads(req.data.decode("utf-8"))
            prompt = body["messages"][0]["content"]
            with lock:
                state["hits"] += 1
                hit = state["hits"]
            if hit == 1:
                hdrs = email.message.Message()
                hdrs["Retry-After"] = "0.05"
                raise urllib.error.HTTPError(req.full_url, 429, "Too Many Requests", hdrs, io.BytesIO(b""))
            # Parse payload items from batch prompt or return single translation
            idx = prompt.find("[")
            if idx >= 0 and '"id"' in prompt[idx:]:
                arr = json.loads(prompt[idx:])
                return chat_ok(json.dumps([{"id": x["id"], "translation": x["source"].replace("Item number", "条目编号")} for x in arr], ensure_ascii=False))
            return chat_ok("条目编号 0")

        with tempfile.TemporaryDirectory() as tmp:
            state_dir = Path(tmp) / "state"
            client = tb.IndexTranslateClient(sleep_fn=lambda s: sleeps.append(s), urlopen_fn=fake_urlopen)
            runner = tb.BatchRunner(state_dir=state_dir, client=client, max_items_per_batch=2, workers=3)
            items = [{"id": f"k{i}", "source": f"Item number {i}"} for i in range(6)]
            res = runner.translate_items(items, component="ui", context="menu")
            self.assertEqual(len(res), 6)
            self.assertEqual(len(runner.failed), 0)
            self.assertEqual(len(runner.cache), 6)
            self.assertGreaterEqual(len(sleeps), 1)
            # State files on disk must be valid JSON with all 6 entries persisted atomically
            disk_cache = json.loads((state_dir / "cache.json").read_text(encoding="utf-8"))
            self.assertEqual(len(disk_cache), 6)


if __name__ == "__main__":
    unittest.main(verbosity=1)
