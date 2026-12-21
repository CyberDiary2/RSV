#!/usr/bin/env python3
"""Small curses pager that remembers the first visible Bible chapter."""
import curses
import os
import re
import sys
import textwrap

VERSE = re.compile(r"^\s*(\d+):(\d+)\t")

def main():
    if len(sys.argv) != 4:
        raise SystemExit("usage: rsv-reader.py TEXT_FILE BOOKS_FILE PROGRESS_FILE")
    text_path, books_path, progress_path = sys.argv[1:]
    with open(text_path, encoding="utf-8", errors="replace") as f:
        lines = f.read().splitlines()
    with open(books_path, encoding="utf-8") as f:
        books = {line.strip() for line in f if line.strip()}
    if not lines:
        return
    positions = []
    current_book = None
    for line in lines:
        stripped = line.strip()
        if stripped in books:
            current_book = stripped
        match = VERSE.match(line)
        if match and current_book:
            positions.append((current_book, int(match.group(1))))
        else:
            positions.append(None)

    def save_at(top):
        for item in positions[top:]:
            if item:
                folder = os.path.dirname(progress_path)
                os.makedirs(folder, exist_ok=True)
                temp = progress_path + ".tmp." + str(os.getpid())
                with open(temp, "w", encoding="utf-8") as f:
                    f.write("{}\t{}\n".format(item[0], item[1]))
                os.replace(temp, progress_path)
                return

    def pager(screen):
        curses.curs_set(0)
        screen.keypad(True)
        top = 0
        height, width = screen.getmaxyx()
        while True:
            height, width = screen.getmaxyx()
            screen.erase()
            usable = max(1, height - 1)
            for row in range(usable):
                index = top + row
                if index >= len(lines):
                    break
                line = lines[index]
                try:
                    screen.addnstr(row, 0, line, max(1, width - 1))
                except curses.error:
                    pass
            status = " {}  |  q quit  ↑/↓ scroll  PgUp/PgDn page  Space next page ".format(
                next((("{} {}".format(x[0], x[1])) for x in positions[top:] if x), "RSV")
            )
            try:
                screen.addnstr(height - 1, 0, status.ljust(width), max(1, width - 1), curses.A_REVERSE)
            except curses.error:
                pass
            screen.refresh()
            key = screen.getch()
            if key in (ord("q"), ord("Q"), 27):
                save_at(top)
                break
            elif key in (curses.KEY_DOWN, ord("j")):
                top = min(max(0, len(lines) - usable), top + 1)
            elif key in (curses.KEY_UP, ord("k")):
                top = max(0, top - 1)
            elif key in (curses.KEY_NPAGE, ord(" "), ord("f")):
                top = min(max(0, len(lines) - usable), top + usable)
            elif key in (curses.KEY_PPAGE, ord("b")):
                top = max(0, top - usable)
            elif key == curses.KEY_HOME or key == ord("g"):
                top = 0
            elif key == curses.KEY_END or key == ord("G"):
                top = max(0, len(lines) - usable)
    try:
        curses.wrapper(pager)
    except curses.error:
        # Non-interactive fallback; do not corrupt the saved position.
        sys.stdout.write("\n".join(lines) + "\n")

if __name__ == "__main__":
    main()
