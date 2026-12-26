"""Check an observed BTPlayProbe run, or timestamp a fresh, flushed UCC log."""
import argparse
from pathlib import Path
import re
import time


def observe(log, destination):
    if log.exists():
        raise ValueError("Choose a fresh log path and start the observer before UCC")
    start = time.perf_counter()
    count = 0
    with destination.open("x", encoding="ascii") as output:
        while time.perf_counter() - start < 90:
            time.sleep(0.02)
            if not log.exists():
                continue
            data = log.read_bytes().decode("latin1").replace("\x00", "")
            timestamp = time.perf_counter() - start
            lines = [line for line in data.split("\n")[:-1] if line.startswith("PlayProbe:")]
            for line in lines[count:]:
                print(f"{timestamp:.3f}", line.strip(), file=output, flush=True)
            count = len(lines)
            if sum(line.startswith("PlayProbe: start") for line in lines) >= 2:
                if any(line.startswith("PlayProbe: sample 6") for line in lines[-1:]):
                    break


def check(path):
    events = path.read_text().splitlines()
    starts = [i for i, line in enumerate(events) if "PlayProbe: start " in line]
    if len(starts) != 2 or not events[starts[1]].endswith(" True"):
        raise ValueError("Expected two loads of the same map")
    first = events[:starts[1]]
    samples = [line.split() for line in first if "PlayProbe: sample " in line]
    for speed in [1.1, 0.5, 2.0, 1.0]:
        rows = [s for s in samples if float(s[5]) == speed]
        if len(rows) < 3:
            raise ValueError(f"Too few samples for {speed}")
        elapsed = (int(rows[-1][3]) - int(rows[0][3])) / 1000
        reference = float(rows[-1][0]) - float(rows[0][0])
        game = sum(float(s[6]) for s in rows[1:])
        print(f"{speed:g}x calendar {elapsed:.3f}s, observer {reference:.3f}s, game {game:.3f}s")
        if abs(elapsed - reference) > 0.15 or abs(game / elapsed - speed) > 0.08:
            raise ValueError("Unexpected clock behavior or observer latency")
    print("Implausible Clock/UnClock intervals:", sum(not 0 <= float(s[7]) < 10 for s in samples))
    stall, resume = [line.split() for line in first if "PlayProbe: stall" in line]
    delay = int(resume[3]) - int(stall[3])
    print(f"Stall {delay}ms")
    if delay < 50 or abs(delay - 1000 * (float(resume[0]) - float(stall[0]))) > 150:
        raise ValueError("Stall missing or inconsistent with reference")
    slot = re.search(r"slot=(\d+) brief=True", "\n".join(first)).group(1)
    waiting = r"PlayerWaiting .*slot=" + slot + " brief=True"
    playing = r"PlayerWalking .*pawn=True .*slot=" + slot + " brief=False"
    stream = iter(events)
    for pattern in [
        "slot=-1 brief=True", waiting, playing, r"cp1 \d+ True", r"cp2 \d+ True",
        r"restore \d+\s*$", playing + ".*practice=True", "Dead .*pawn=False .*practice=True",
        playing, "Spectating only=True", "PlayerWaiting only=False", playing,
        "reconnect ", "logout ", waiting, playing, "travel_hook ", "logout ",
        "start .* True", waiting,
    ]:
        if not any(re.search(pattern, line) for line in stream):
            raise ValueError(f"Missing lifecycle transition {pattern}")
    print("Participation lifecycle passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("trace", type=Path)
    parser.add_argument("--observe", type=Path)
    args = parser.parse_args()
    if args.observe:
        observe(args.observe, args.trace)
    check(args.trace)
