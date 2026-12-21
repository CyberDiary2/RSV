# rsv

Read the Revised Standard Version (RSV) Bible directly from your terminal.

Basically a clone of KJV bible on your terminal made by LukeSmith.xyz but using the Catholic RSV instead of KJV.

## Usage

    usage: ./rsv [flags] [reference...]

      -l      list books
      -d [YYYY-MM-DD | day]
              Daily Bible + Catechism reading plan (default: today)
      --all
              read the entire Bible in one tracked scrolling session
      --continue
              continue from the chapter visible when you last quit
      --progress
              show your saved reading position
      --reset-progress
              clear your saved reading position
      -W      no line wrap
      -h      show help

      Reference types:
          <Book>
              Individual book
          <Book>:<Chapter>
              Individual chapter of a book
          <Book>:<Chapter>:<Verse>[,<Verse>]...
              Individual verse(s) of a specific chapter of a book
          <Book>:<Chapter>-<Chapter>
              Range of chapters in a book
          <Book>:<Chapter>:<Verse>-<Verse>
              Range of verses in a book chapter
          <Book>:<Chapter>:<Verse>-<Chapter>:<Verse>
              Range of chapters and verses in a book

          /<Search>
              All verses that match a pattern
          <Book>/<Search>
              All verses in a book that match a pattern
          <Book>:<Chapter>/<Search>
              All verses in a chapter of a book that match a pattern

## Reading progress

RSV includes a built-in scrolling reader for Bible reading sessions. It tracks
the first Bible chapter visible in the reading window and saves that chapter
when you quit with `q`. This means you can begin at Genesis, scroll through
the Bible into John (or any later book), quit, and continue from the chapter
where you stopped.

Start a continuous reading session from Genesis through Revelation:

```bash
./rsv --all
```

Continue from the saved chapter:

```bash
./rsv --continue
```

Show or clear your saved position:

```bash
./rsv --progress
./rsv --reset-progress
```

The tracked reader supports the arrow keys (or `j`/`k`), Page Up/Page Down,
Space, `b`, `g` (beginning), `G` (end), and `q` (quit). Progress is saved
locally in:

    ~/.local/share/rsv/progress

If `XDG_DATA_HOME` is set, RSV uses `$XDG_DATA_HOME/rsv/progress` instead.
The progress file is separate from the installed program and remains available
after rebuilding or updating RSV.

Individual Bible book and chapter references also use the tracked reader.
Searches and Catechism lookups continue to use your configured pager and do
not change Bible reading progress. `./rsv Genesis` still displays Genesis
only; use `./rsv --all` for one continuous Bible reading session.

## Examples

Read the entire book of Genesis:
```
./rsv Genesis
```

Read Genesis chapter 1:
```
./rsv Genesis:1
```

Read Genesis 1:1-5:
```
./rsv Genesis:1:1-5
```

Read specific verses (Genesis 1:1, 1:3, 1:5):
```
./rsv Genesis:1:1,3,5
```

Search for "love" in the entire Bible:
```
./rsv /love
```

Search for "love" in the book of John:
```
./rsv John/love
```

List all books:
```
./rsv -l
```

Interactive mode (just run without arguments):
```
./rsv
```

## Catechism of the Catholic Church

The Catechism of the Catholic Church is available
alongside the Revised Standard Version.

Examples:

Read the entire Catechism:

    ./rsv CCC

Read paragraph 1:

    ./rsv CCC:1

Read paragraph 100:

    ./rsv CCC:100

Read paragraph 2865:

    ./rsv CCC:2865

## Daily reading plan

The daily reading plan goes through the whole Bible in whole chapters,
balanced by verse count across 365 days, together with the Catechism of
the Catholic Church (CCC 1-2865). Show today's reading:

    ./rsv -d

Show a numbered day (1-365):

    ./rsv -d 1

Show the reading for a specific date:

    ./rsv -d 2026-12-19

Each day prints the Bible references followed by the Catechism paragraphs
for that day. In leap years day 366 uses day 365's reading.

The plan is stored in `plan.tsv` (included in the built `rsv` archive).
To regenerate it from `rsv.tsv`:

    python3 make-plan.py rsv.tsv > plan.tsv

## Installation

Install `rsv` by running:

```
git clone https://github.com/CyberDiary2/RSV.git
cd RSV
make
sudo make install
```

Or to build without installing:

```
make
./rsv Genesis:1:1
```

## Building

Dependencies for building:
- POSIX-compliant shell
- awk (any POSIX-compliant version)
- tar with gzip support
- make
- Python 3 (required for the tracked scrolling reader)

## Uninstallation

To remove the installed binary:

```
sudo make uninstall
```

## License

Public domain
