#!/usr/bin/env python3
"""Build plan.tsv (365 days of whole-chapter Bible + Catechism readings).

Usage: python3 make-plan.py rsv.tsv > plan.tsv

Each output line is: day<TAB>Bible refs separated by ;<TAB>CCC first-last.
Bible chapters are kept whole and grouped to balance verse counts across
the 365 days. Catechism paragraphs are divided evenly into 365 ranges.
CCC rows in rsv.tsv are the rows whose abbreviation is CCC.
"""
import collections
import sys

DAYS = 365
MAX_CHAPTERS_PER_DAY = 30  # safety bound for the dynamic program


def format_refs(chapters):
    """chapters is a list of (book_number, abbreviation, chapter, verses)."""
    refs = []
    i = 0
    while i < len(chapters):
        bnum, abbr, first, _ = chapters[i]
        last = first
        i += 1
        while (
            i < len(chapters)
            and chapters[i][0] == bnum
            and chapters[i][2] == last + 1
        ):
            last = chapters[i][2]
            i += 1
        if first == last:
            refs.append(f"{abbr}:{first}")
        else:
            refs.append(f"{abbr}:{first}-{last}")
    return ";".join(refs)


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "rsv.tsv"
    chapters = collections.OrderedDict()  # (book number, abbr) -> {chapter: verses}
    ccc_numbers = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            row = line.rstrip("\n").split("\t")
            if len(row) != 6:
                continue
            _, abbr, bnum, ch, verse, _ = row
            if abbr == "CCC":
                ccc_numbers.append(int(ch))
                continue
            book = (int(bnum), abbr)
            chapters.setdefault(book, collections.OrderedDict())
            chapters[book][int(ch)] = chapters[book].get(int(ch), 0) + 1

    ccc_numbers.sort()
    if ccc_numbers != list(range(1, len(ccc_numbers) + 1)):
        sys.exit("CCC paragraphs in rsv.tsv are not numbered 1..N")
    ccc_count = len(ccc_numbers)
    if ccc_count == 0:
        sys.exit("no CCC paragraphs found in rsv.tsv")

    flat = []
    for (bnum, abbr), chs in chapters.items():
        for ch in sorted(chs):
            flat.append((bnum, abbr, ch, chs[ch]))
    n = len(flat)
    if n < DAYS:
        sys.exit("not enough chapters for 365 days")

    prefix = [0]
    for *_, verses in flat:
        prefix.append(prefix[-1] + verses)
    target = prefix[-1] / DAYS

    # dp[i] = best cost for partitioning the first i chapters into the
    # previous number of days. Cost = sum of squared verse-count deviations.
    inf = float("inf")
    dp = [inf] * (n + 1)
    dp[0] = 0
    parents = []  # parents[day-1][i] = start index of day's chapter group
    for day in range(1, DAYS + 1):
        new = [inf] * (n + 1)
        parent = [-1] * (n + 1)
        i_min = day
        i_max = n - (DAYS - day)
        for i in range(i_min, i_max + 1):
            best = inf
            best_j = -1
            lo = max(day - 1, i - MAX_CHAPTERS_PER_DAY)
            for j in range(lo, i):
                base = dp[j]
                if base == inf:
                    continue
                diff = (prefix[i] - prefix[j]) - target
                cost = base + diff * diff
                if cost < best:
                    best = cost
                    best_j = j
            new[i] = best
            parent[i] = best_j
        parents.append(parent)
        dp = new

    if dp[n] == inf:
        sys.exit("could not build a 365-day plan; try increasing MAX_CHAPTERS_PER_DAY")

    days = [None] * (DAYS + 1)
    i = n
    for day in range(DAYS, 0, -1):
        j = parents[day - 1][i]
        days[day] = flat[j:i]
        i = j

    out = sys.stdout
    for day in range(1, DAYS + 1):
        refs = format_refs(days[day])
        cstart = (day - 1) * ccc_count // DAYS + 1
        cend = day * ccc_count // DAYS
        out.write(f"{day}\t{refs}\t{cstart}-{cend}\n")


if __name__ == "__main__":
    main()
