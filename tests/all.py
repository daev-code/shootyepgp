"""Runs every test in this folder at the same time. Needs only Python with lupa, and this repo."""
import pathlib, subprocess, sys
jobs = {t.name: subprocess.Popen([sys.executable, "-I", str(t)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
        for t in sorted(pathlib.Path(__file__).resolve().parent.glob("test_*.py"))}
failed = 0
for name, job in jobs.items():
    out = job.communicate()[0].strip().splitlines()
    failed += job.returncode != 0
    skipped = [l for l in out if l.startswith("SKIPPED")]
    print(name, "FAILED" if job.returncode else "ok", *(out[-8:] if job.returncode else out[-1:] + skipped), sep="\n  ")
print(f"{len(jobs) - failed} of {len(jobs)} passed")
sys.exit(failed > 0)
