#!/usr/bin/env bash
# W.O.P.R. plays itself: the film's finale driven straight at the binary.
# NEW puts the opening question on the teletype; `0` answers it with zero
# players, and that one answer plays every game out, frame by frame. Every
# game must be a stalemate, the holds must shrink (the games speed up), and
# the answer ends STATUS NO-WIN — "the only winning move is not to play".
set -euo pipefail
cd "$(dirname "$0")"
BIN=bin/tictactoe
[ -x "$BIN" ] || { echo "missing $BIN — run ./build.sh" >&2; exit 1; }
state="$(printf 'WOPR/1 tictactoe NEW\nSTATE 0\nEND\n' | "$BIN" | sed -n '3,5p')"
out="$(printf 'WOPR/1 tictactoe MOVE\nSTATE 3\n%s\nINPUT 0\nEND\n' "$state" | "$BIN")"
status="$(awk '/^STATUS /{print $2}' <<<"$out")"
# The feed names every board; a full one is the end of a game.
# The answer is too long for one argument on Linux (160 big boards), so it
# goes through a file.
answer="$(mktemp)"
trap 'rm -f "$answer"' EXIT
printf '%s' "$out" > "$answer"
python3 - "$answer" <<'PY'
import sys
lines = open(sys.argv[1]).read().split("\n")
i = lines.index(next(l for l in lines if l.startswith("FEED ")))
frames = [l.split() for l in lines[i + 1:i + 1 + int(lines[i].split()[1])]]
WIN = [(0,1,2),(3,4,5),(6,7,8),(0,3,6),(1,4,7),(2,5,8),(0,4,8),(2,4,6)]
game, last_at, holds = 0, None, []
for _, at, _, cells in frames:
    at = int(at)
    if last_at is not None and cells.count(".") == 9:
        holds.append(at - last_at)
    if "." not in cells:
        game += 1
        won = any(cells[a] == cells[b] == cells[c] != "." for a, b, c in WIN)
        print(f"game {game}: board={cells} {'WON' if won else 'stalemate'}")
        assert not won
    last_at = at
assert holds == sorted(holds, reverse=True), f"games must not slow down: {holds}"
print(f"{game} games, {at} character times")
# While a board is held the cursor waits where the holds are. They must be
# at the start of a line of their own, under the board: holds that follow
# the bottom row's last stroke leave the block cursor on the ninth cell.
d = lines.index(next(l for l in lines if l.startswith("DISPLAY ")))
display = lines[d + 1:d + 1 + int(lines[d].split()[1])]
for n, l in enumerate(display):
    if "\x16" in l:
        before = l[:l.index("\x16")]
        assert before.strip("\x0e\x0f\x0c") == "", \
            f"display line {n + 1}: held after {before!r}, so the cursor sits on the board"
PY
echo "----------------------------------------"; echo "final status: $status"
[ "$status" = "NO-WIN" ]
