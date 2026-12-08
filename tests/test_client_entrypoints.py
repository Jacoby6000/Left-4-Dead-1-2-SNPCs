"""Narrow static regressions; these are not a GLua parser or runtime substitute."""

import re
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


class ClientEntrypoints(unittest.TestCase):
    def test_explicit_local_client_entrypoints_exist(self) -> None:
        requests = 0
        for path in (ROOT / "lua" / "entities").glob("*/init.lua"):
            source = path.read_text(encoding="utf-8-sig")
            if re.search(r'^\s*AddCSLuaFile\(\s*["\']cl_init\.lua["\']\s*\)', source, re.M):
                requests += 1
                self.assertTrue(path.with_name("cl_init.lua").is_file(), str(path))
        self.assertGreater(requests, 0)

    def test_hunter_variant_uses_shared_metadata_without_duplicate_receivers(self) -> None:
        source = (ROOT / "lua/entities/npc_vj_l4d_hunter/cl_init.lua").read_text()
        self.assertIn('include("shared.lua")', source)
        self.assertNotIn("net.Receive", source)


if __name__ == "__main__":
    unittest.main()
