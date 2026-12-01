#!/usr/bin/env python3
"""Full regression with retries: every configuration is run by its own script call; a build that fails (for example because
the disk is full) is retried after a pause. Stages: gate-level subset, system suite with coverage, mutation runs, formal
checks, metastability-model run, feature/inventory check, full core suite on Verilator.
usage: python run_robust.py   (progress in sys/logs/robust.log, totals in sys/logs/FINAL_SUMMARY.txt)"""
import os
import re
import subprocess
import sys
import time

D = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace("\\", "/")   # .../verification
PYEXE = "C:/Users/PC/AppData/Local/Programs/Python/Python312/python.exe"
BASH = "C:/Program Files/Git/bin/sh.exe"
LOG = os.path.join(D, "sys", "logs", "robust.log")
RETRIES = 60
PAUSE = 60


def log(msg):
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(time.strftime("%H:%M:%S ") + msg + "\n")


def run_sh(script, *args, timeout=3000):
    p = subprocess.run([BASH, script] + list(args), capture_output=True, text=True, timeout=timeout)
    return p.returncode


def read_lines(path):
    return [l.rstrip("\n") for l in open(path, encoding="utf-8", errors="ignore") if l.strip()] if os.path.exists(path) else []


def stage(name, script, listfile, summary, extra=(), clear=True):
    """run every line of listfile through script with a one-line list; retry BUILD-FAILED"""
    log("stage %s start" % name)
    os.makedirs(os.path.dirname(summary), exist_ok=True)
    if clear:
        open(summary, "w").close()
    tmp = os.path.join(D, "sys", "logs", "one_%s.txt" % name)
    ok = bad = 0
    for line in read_lines(listfile):
        key = line.split()[0]
        done = False
        for attempt in range(1, RETRIES + 1):
            open(tmp, "w", newline="\n").write(line + "\n")
            run_sh(script, tmp.replace("\\", "/"), *extra)
            res = [l for l in read_lines(summary) if l.split("|")[0].split()[0] == key] if os.path.exists(summary) else []
            last = res[-1] if res else ""
            if last and "BUILD-FAILED" not in last:
                done = True
                break
            # drop the failed line and retry
            keep = [l for l in read_lines(summary) if not (l.split("|")[0].split() and l.split("|")[0].split()[0] == key and "BUILD-FAILED" in l)]
            open(summary, "w", newline="\n").write("\n".join(keep) + ("\n" if keep else ""))
            log("  %s attempt %d failed, pause" % (key, attempt))
            time.sleep(PAUSE)
        ok += 1 if done else 0
        bad += 0 if done else 1
        log("  %s %s" % (key, "ok" if done else "GAVE UP"))
    with open(summary, "a", newline="\n") as f:
        f.write("ALLDONE\n")
    log("stage %s end: %d done, %d gave up" % (name, ok, bad))
    return ok, bad


def totals(summary):
    p = f = n = 0
    for l in read_lines(summary):
        m = re.search(r"pass=(\d+) fail=(\d+)", l)
        if m:
            p += int(m.group(1)); f += int(m.group(2)); n += 1
    return n, p, f


def main():
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    open(LOG, "w").close()
    res = {}
    res["gate"] = stage("gate", D + "/gate/run_gate.sh", D + "/gate/list.txt", D + "/gate/summary.txt")
    # system suite: coverage on, summary appended by run_sys.sh (non-default list)
    for old in os.listdir(D + "/sys/logs/cov") if os.path.isdir(D + "/sys/logs/cov") else []:
        os.remove(os.path.join(D, "sys", "logs", "cov", old))
    res["sys"] = stage("sys", D + "/sys/run_sys.sh", D + "/sys/list.txt", D + "/sys/logs/summary.txt", extra=("coverage",))
    subprocess.run([PYEXE, D + "/sys/mut/make_mutants.py"], capture_output=True, text=True)
    res["mut"] = stage("mut", D + "/sys/mut/run_mut.sh", D + "/sys/mut/mut_list.txt", D + "/sys/mut/logs/summary.txt")
    run_sh(D + "/sys/formal/run_formal.sh")
    subprocess.run([PYEXE, D + "/sys/formal/gen_default_proof.py"], capture_output=True, text=True)
    log("formal done")
    res["meta"] = stage("meta", D + "/meta/run_meta.sh", D + "/meta/list.txt", D + "/meta/summary.txt")
    subprocess.run([PYEXE, D + "/sys/feature_matrix.py"], capture_output=True, text=True)
    res["core"] = stage("core", D + "/run_verilator.sh", D + "/logs/verilator/list.txt", D + "/logs/verilator/summary.txt")
    with open(D + "/sys/logs/FINAL_SUMMARY.txt", "w", encoding="utf-8", newline="\n") as f:
        for k in ("gate", "sys", "meta"):
            sm = {"gate": D + "/gate/summary.txt", "sys": D + "/sys/logs/summary.txt", "meta": D + "/meta/summary.txt"}[k]
            n, p, fl = totals(sm)
            f.write("%s: %d configurations, %d checks, %d failures, gave up on %d\n" % (k, n, p, fl, res[k][1]))
        f.write("mutation: %s\n" % (res["mut"],))
        f.write("core: %s\n" % (res["core"],))
    open(D + "/sys/logs/final_done.flag", "w").write("done\n")
    log("ALL DONE")


if __name__ == "__main__":
    main()
