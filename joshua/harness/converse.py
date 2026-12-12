#!/usr/bin/env python3
"""Play a conversation through harness/bin/joshua and print the transcript.

Each line of the conversation is one turn the visitor types. The driver plays
the host's part: the last twenty lines of history go out with every frame, and
the record of the call the processor wrote comes back with the next one. Beside
each turn it prints the act the classifier settled on and the arm of RESPOND
that spoke (`--debug-act`): mind and game are the mind's; memory, planned and
template are lookup.

A line that begins with `!` is the host's, not the visitor's:

    !A GREETINGS PROFESSOR FALKEN.     a line the machine has already said
    !S gtw 157 0                       an S line sent with every later frame
    !G gtw PLAYING 3 00:27             the G line sent with every later frame
    !NEW                               a new call: history and record dropped

    usage: converse.py [file ...]      (stdin when no file is named)
"""
import pathlib
import subprocess
import sys

BIN = pathlib.Path(__file__).parent / "bin" / "joshua"


def frame(history, extra, memory, text):
    lines = ["JOSHUA/1 CHAT"]
    block = [f"{role} {said}".rstrip() for role, said in history[-20:]] + extra
    lines.append(f"HISTORY {len(block)}")
    lines += block
    if memory is not None:
        lines.append(f"MEMORY {len(memory)}")
        lines += memory
    lines += [f"INPUT {text}", "END"]
    return "\n".join(lines) + "\n"


def exchange(history, extra, memory, text):
    out = subprocess.run([str(BIN), "--debug-act"], capture_output=True,
                         input=frame(history, extra, memory, text), text=True)
    lines = out.stdout.splitlines()
    count = int(lines[1].split()[1])
    reply = lines[2:2 + count]
    rest = lines[2 + count:]
    debug = next((l for l in rest if l.startswith("DEBUG ACT")), "")
    intent = [l for l in rest if l.startswith("INTENT")]
    new_memory = memory
    for i, line in enumerate(rest):
        if line.startswith("MEMORY "):
            new_memory = rest[i + 1:i + 1 + int(line.split()[1])]
    words = debug.split()
    tag = f"{words[2]}/{words[4]}" if len(words) >= 5 else "?"
    return reply, intent, new_memory, tag


def play(turns, out=sys.stdout):
    history, memory, played, behind = [], None, [], []
    for turn in turns:
        turn = turn.rstrip("\n")
        if not turn.strip():
            continue
        if turn.startswith("!NEW"):
            history, memory = [], None
            out.write("\n")
        elif turn.startswith("!A "):
            history.append(("A", turn[3:]))
            out.write(f"  {turn[3:]}\n")
        elif turn.startswith("!S "):
            played.append(turn[1:])
        elif turn.startswith("!G "):
            behind = [turn[1:]]
        else:
            reply, intent, memory, tag = exchange(
                history, behind + played, memory, turn)
            out.write(f"> {turn:<44} [{tag}]\n")
            for line in reply + intent:
                out.write(f"  {line}\n")
            history.append(("U", turn))
            # The host keeps a reply as one message, its lines run together.
            history.append(("A", " ".join(" ".join(reply).split())))


def main(argv):
    if len(argv) > 1:
        for name in argv[1:]:
            print(f"--- {pathlib.Path(name).stem}")
            with open(name) as handle:
                play(handle)
    else:
        play(sys.stdin)


if __name__ == "__main__":
    main(sys.argv)
