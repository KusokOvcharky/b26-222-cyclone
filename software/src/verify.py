"""Воспроизводимая проверка версии с 12 прогонами. Исходные файлы не меняются."""
import csv
import math
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def save(path, records):
    with path.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=records[0].keys())
        writer.writeheader()
        writer.writerows(records)


class TestProject(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for directory in ("software/src", "data/raw", "data/processed", "analysis", "report"):
            (self.root / directory).mkdir(parents=True, exist_ok=True)
        for file in ("software/src/series.py", "software/src/calculate.py",
                     "data/raw/table.csv", "analysis/next.csv"):
            shutil.copyfile(ROOT / file, self.root / file)

    def run_script(self, name, valid=True):
        result = subprocess.run([sys.executable, "-X", "utf8", self.root / "software/src" / name],
                                capture_output=True, encoding="utf8")
        if valid:
            self.assertEqual(result.returncode, 0, result.stderr)
        else:
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("ValueError", result.stderr)

    def test_protocol(self):
        self.run_script("series.py")
        raw = read(self.root / "data/raw/table.csv")
        runs = read(self.root / "data/processed/series.csv")
        reg = read(ROOT / "data/experiments.csv")
        self.assertEqual(len(raw), 12)
        self.assertEqual(len(runs), 12)
        self.assertEqual([r["run"] for r in raw], [str(i) for i in range(1, 13)])
        self.assertEqual([(r["series"], r["run"]) for r in raw],
                         [(r["series"], r["run"]) for r in reg])
        self.assertAlmostEqual(sum(float(r["portion_g"]) for r in raw), 94.8)
        self.assertAlmostEqual(sum(float(r["collected_g"]) for r in raw), 81.95)
        for a, b in zip(raw, runs):
            self.assertEqual((a["series"], a["run"]), (b["series"], b["run"]))
            q, m, c = (float(a[k]) for k in ("Q_m3_min", "portion_g", "collected_g"))
            v = (q / 60) / (math.pi * 0.03**2)
            dp = (120 * (v / 3.5)**2) * 0.6 * v**2
            for key, expected in zip(("v_body_m_s", "dP_calc_Pa", "share_pct", "unaccounted_g"),
                                     (v, dp, c / m * 100, m - c)):
                self.assertAlmostEqual(float(b[key]), expected)
        summary = read(self.root / "data/processed/summary.csv")
        self.assertEqual(len(summary), 4)
        for i, group in enumerate(summary):
            self.assertEqual(group["series"], f"EXP-{i+1:02}")
            shares = [100 * float(r["collected_g"]) / float(r["portion_g"])
                      for r in raw if r["series"] == group["series"]]
            self.assertEqual(len(shares), 3)
            avg = sum(shares) / 3
            sd = math.sqrt(sum((x-avg)**2 for x in shares) / 2)
            self.assertAlmostEqual(float(group["mean_pct"]), avg)
            self.assertAlmostEqual(float(group["sd_pp"]), sd)
            self.assertAlmostEqual(float(group["se_pp"]), sd/math.sqrt(3))
            self.assertEqual(round(avg, 2), [78.44, 84.81, 89.62, 92.91][i])
        for file in ("data/processed/series.csv", "data/processed/summary.csv",
                     "report/runs.tex", "report/summary.tex", "report/plot.tex"):
            self.assertEqual((self.root / file).read_text("utf8"), (ROOT / file).read_text("utf8"))

    def test_model(self):
        self.run_script("calculate.py")
        values = read(self.root / "data/processed/model.csv")
        self.assertEqual(len(values), 77)
        for r in values:
            q = float(r["Q_m3_min"])
            self.assertAlmostEqual(float(r["dP_cyclone_Pa"]), 1703.782047*(q/0.7)**4, delta=0.001)
            self.assertAlmostEqual(float(r["dP_filter_conditional_Pa"]), (q/60)**2*217.7*1.2, delta=1e-6)
        self.assertEqual(read(self.root / "data/processed/next_summary.csv"), [])

    def test_bad_rows(self):
        path = self.root / "data/raw/table.csv"
        for key, value in (("collected_g", "8"), ("portion_g", "0"), ("Q_m3_min", "-1"),
                           ("run", "2"), ("Q_m3_min", "inf")):
            rows = read(ROOT / "data/raw/table.csv")
            rows[0][key] = value
            save(path, rows)
            self.run_script("series.py", False)
        save(path, read(ROOT / "data/raw/table.csv")[:-1])
        self.run_script("series.py", False)

    def test_trial_and_control_excluded(self):
        path = self.root / "analysis/next.csv"
        rows = read(path)
        # Только тестовые значения в одноразовой копии журнала.
        for i in (0, 1, 5, 13):
            rows[i].update(mode="1", Q_m3_min="0,3", dP_Pa="60", portion_g="10",
                           tare_g="12", gross_g={1: "18", 5: "20"}.get(i, "12"))
        save(path, rows)
        self.run_script("calculate.py")
        result = read(self.root / "data/processed/next_summary.csv")
        self.assertEqual(len(result), 1)
        self.assertEqual(result[0]["n"], "2")
        self.assertAlmostEqual(float(result[0]["mean_share_pct"]), 70)


if __name__ == "__main__":
    unittest.main(verbosity=2)

