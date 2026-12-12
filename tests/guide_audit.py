"""Offline tests. Live values are obtained separately by the rendered guide audit."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from talent_guides import bundled, compare


class GuideAudit(unittest.TestCase):
    def setUp(self):
        self.plans = bundled()
        self.mapping = "0:wand-specialization:2 2:improved-channeling:5 3:arcane-resilience:3 4:arcane-subtlety:2 5:magic-absorption:2 6:arcane-concentration:5 7:missile-barrage:2 8:arcane-geometry:2 9:arcane-impact:3 a:arcane-blast:1 b:arcane-shielding:2 c:improved-counterspell:2 d:arcane-meditation:3 e:arcane-wrath:1 f:presence-of-mind:1 g:arcane-mind:5 h:arcane-instability:3 i:arcane-power:1 k:incineration:5 l:accelerant:5 m:ignite:5 n:flame-throwing:2 o:impact:3 p:burning-soul:3 q:improved-flamestrike:3 r:pyroblast:1 j:improved-fire-blast:2 s:improved-scorch:3 t:improved-fire-ward:2 u:heating-up:1 v:master-of-elements:3 w:critical-mass:3 x:blast-wave:1 y:fire-power:3 z:combustion:1 A:frost-warding:2 B:improved-frostbolt:5 C:precision:3 D:ice-shards:5 E:frostbite:3 F:improved-frost-nova:2 G:permafrost:3 H:frost-channeling:3 I:improved-blizzard:3 J:ice-lance:1 K:arctic-reach:2 L:ice-block:1 M:shatter:3 N:improved-cone-of-cold:3 O:cold-snap:1 P:fingers-of-frost:2 Q:winters-chill:5 R:ice-barrier:1"
        self.data = {"mapping": self.mapping, "pages": {}}
        codes = {name: code for code, name, cap in (item.split(":") for item in self.mapping.split())}
        for (page, section), (_, author, points) in self.plans.items():
            self.data["pages"].setdefault(page, [author, []])[1].append(
                [section, "".join(codes[point] for point in points)])
        self.frost = self.data["pages"]["frost-mage-leveling"][1][0]

    def test_match_and_order(self):
        self.assertEqual(compare(self.plans, self.data), [])
        self.frost[1] = self.frost[1][::-1]
        self.assertIn("Order only", compare(self.plans, self.data)[0])

    def test_rank_change(self):
        self.frost[1] = "F" + self.frost[1][1:]
        self.assertIn("precision -1", compare(self.plans, self.data)[0])

    def test_build_changes(self):
        self.frost[0] = "another-build"
        report = compare(self.plans, self.data)
        self.assertEqual(len(report), 2)
        self.assertIn("New", report[0])
        self.assertIn("Missing", report[1])

    def test_incomplete(self):
        for value in ["C" * 51, "C" * 50, "?" * 51]:
            self.frost[1] = value
            with self.assertRaises((ValueError, KeyError)):
                compare(self.plans, self.data)
        del self.data["pages"]["frost-mage-leveling"]
        with self.assertRaisesRegex(ValueError, "unavailable"):
            compare(self.plans, self.data)


if __name__ == "__main__":
    unittest.main()
