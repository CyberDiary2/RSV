#!/bin/sh
# rsv: Read the Revised Standard Version Bible from your terminal
# License: Public domain

SELF="$0"
PROGRESS_FILE="${XDG_DATA_HOME:-$HOME/.local/share}/rsv/progress"

get_data() {
	sed '1,/^#EOF$/d' < "$SELF" | tar xz -O "$1"
}

if [ -z "$PAGER" ]; then
	if command -v less >/dev/null; then
		PAGER="less"
	else
		PAGER="cat"
	fi
fi

show_help() {
	exec >&2
	echo "usage: $(basename "$0") [flags] [reference...]"
	echo
	echo "  -l      list books"
	echo "  -d [YYYY-MM-DD | day]"
	echo "          daily Bible + Catechism reading plan (default: today)"
	echo "  --all"
	echo "          read the entire Bible in one tracked scrolling session"
	echo "  --continue"
	echo "          continue from the chapter visible when you last quit"
	echo "  --progress"
	echo "          show your saved reading position"
	echo "  --reset-progress"
	echo "          clear your saved reading position"
	echo "  -W      no line wrap"
	echo "  -h      show help"
	echo
	echo "  Reference types:"
	echo "      <Book>"
	echo "          Individual book"
	echo "      <Book>:<Chapter>"
	echo "          Individual chapter of a book"
	echo "      <Book>:<Chapter>:<Verse>[,<Verse>]..."
	echo "          Individual verse(s) of a specific chapter of a book"
	echo "      <Book>:<Chapter>-<Chapter>"
	echo "          Range of chapters in a book"
	echo "      <Book>:<Chapter>:<Verse>-<Verse>"
	echo "          Range of verses in a book chapter"
	echo "      <Book>:<Chapter>:<Verse>-<Chapter>:<Verse>"
	echo "          Range of chapters and verses in a book"
	echo
	echo "      /<Search>"
	echo "          All verses that match a pattern"
	echo "      <Book>/<Search>"
	echo "          All verses in a book that match a pattern"
	echo "      <Book>:<Chapter>/<Search>"
	echo "          All verses in a chapter of a book that match a pattern"
	exit 2
}

save_progress() {
	progress_value=$1
	progress_dir=$(dirname "$PROGRESS_FILE")
	mkdir -p "$progress_dir" || return 1
	progress_tmp="$PROGRESS_FILE.tmp.$"
	printf '%s\n' "$progress_value" > "$progress_tmp" || return 1
	mv "$progress_tmp" "$PROGRESS_FILE"
}

run_reader() {
	reader_text=$1
	reader_tmp=$(mktemp) || return 1
	books_tmp=$(mktemp) || {
		rm -f "$reader_tmp"
		return 1
	}
	get_data rsv-reader.py > "$reader_tmp"
	get_data rsv.tsv | awk -F '\t' '!seen[$1]++ && tolower($1) != "ccc" && tolower($2) != "ccc" { print $1 }' > "$books_tmp"
	if command -v python3 >/dev/null 2>&1; then
		python3 "$reader_tmp" "$reader_text" "$books_tmp" "$PROGRESS_FILE"
	else
		echo "python3 is required for tracked reading; falling back to the configured pager." >&2
		${PAGER} < "$reader_text"
	fi
	reader_status=$?
	rm -f "$reader_tmp" "$books_tmp"
	return "$reader_status"
}

resolve_chapter_ref() {
	get_data rsv.tsv | awk -F '\t' -v ref="$1" '
	BEGIN {
		parts_count = split(ref, parts, ":")
		if (parts_count != 2 || parts[2] !~ /^[0-9]+$/) {
			exit
		}
		query = tolower(parts[1])
		gsub(/[[:space:]]/, "", query)
		chapter = parts[2] + 0
	}
	{
		book = tolower($1)
		abbr = tolower($2)
		gsub(/[[:space:]]/, "", book)
		gsub(/[[:space:]]/, "", abbr)
		if (query == book || query == abbr || index(book, query) == 1) {
			if ($4 + 0 == chapter) {
				found = $1
			}
		}
	}
	END {
		if (found != "") {
			printf "%s\t%d\n", found, chapter
		}
	}'
}

next_chapter() {
	get_data rsv.tsv | awk -F '\t' -v saved_book="$1" -v saved_chapter="$2" '
	function normalize(value) {
		value = tolower(value)
		gsub(/[[:space:]]/, "", value)
		return value
	}
	{
		key = $3 SUBSEP $4
		if (!(key in seen)) {
			seen[key] = 1
			count++
			books[count] = $1
			book_numbers[count] = $3
			chapters[count] = $4
		}
	}
	END {
		for (i = 1; i <= count; i++) {
			if (normalize(books[i]) == normalize(saved_book) &&
			    chapters[i] + 0 == saved_chapter + 0) {
				if (i < count) {
					printf "%s:%s\n", books[i + 1], chapters[i + 1]
				}
				exit
			}
		}
	}'
}

read_reference() {
	read_ref=$1
	read_tmp=$(mktemp) || {
		echo "Unable to create a temporary file." >&2
		return 1
	}

	get_data rsv.tsv | awk -v cmd=ref -v ref="$read_ref" "$(get_data rsv.awk)" > "$read_tmp"

	if [ ! -s "$read_tmp" ] || grep -q '^Unknown reference:' "$read_tmp"; then
		cat "$read_tmp" | ${PAGER}
		rm -f "$read_tmp"
		return 1
	fi

	run_reader "$read_tmp"

	chapter_info=$(resolve_chapter_ref "$read_ref")
	if [ -n "$chapter_info" ]; then
		save_progress "$chapter_info"
	fi

	rm -f "$read_tmp"
}

while [ $# -gt 0 ]; do
	isFlag=0
	firstChar="${1%"${1#?}"}"
	if [ "$firstChar" = "-" ]; then
		isFlag=1
	fi

	if [ "$1" = "--" ]; then
		shift
		break
	elif [ "$1" = "--all" ]; then
		all_tmp=$(mktemp) || exit 1
		get_data rsv.tsv | awk -v cmd=all "$(get_data rsv.awk)" > "$all_tmp"
		run_reader "$all_tmp"
		all_status=$?
		rm -f "$all_tmp"
		exit "$all_status"
	elif [ "$1" = "--continue" ]; then
		if [ $# -ne 1 ]; then
			echo "--continue cannot be combined with another reference or flag." >&2
			exit 2
		fi
		if [ ! -s "$PROGRESS_FILE" ]; then
			echo "No saved reading progress. Read a chapter first, such as: rsv John:1" >&2
			exit 1
		fi
		saved_book=$(cut -f1 "$PROGRESS_FILE")
		saved_chapter=$(cut -f2 "$PROGRESS_FILE")
		continue_from=1
		shift
		break
	elif [ "$1" = "--progress" ]; then
		if [ ! -s "$PROGRESS_FILE" ]; then
			echo "No saved reading progress yet."
			exit 0
		fi
		saved_book=$(cut -f1 "$PROGRESS_FILE")
		saved_chapter=$(cut -f2 "$PROGRESS_FILE")
		echo "Last read chapter: $saved_book $saved_chapter"
		echo "Continue with: $saved_book:$saved_chapter"
		exit 0
	elif [ "$1" = "--reset-progress" ]; then
		rm -f "$PROGRESS_FILE"
		echo "Saved reading progress cleared."
		exit 0
	elif [ "$1" = "-l" ]; then
		# List all book names with their abbreviations
		get_data rsv.tsv | awk -v cmd=list "$(get_data rsv.awk)"
		exit
	elif [ "$1" = "-d" ]; then
		shift
		day=""
		if [ $# -gt 0 ] && [ "${1#-}" = "$1" ]; then
			case "$1" in
				[0-9]|[0-9][0-9]|[0-9][0-9][0-9])
					day=$(( $1 + 0 )) ;;
				*)
					day=$(date -d "$1" +%j 2>/dev/null) || {
						echo "Invalid date or day: $1" >&2
						exit 2
					}
					day=$(( $day + 0 )) ;;
			esac
			shift
		else
			day=$(date +%j)
			day=$(( day + 0 ))
		fi
		if [ "$day" -lt 1 ] || [ "$day" -gt 366 ]; then
			echo "Day must be between 1 and 365: $day" >&2
			exit 2
		fi
		if [ "$day" -gt 365 ]; then
			day=365
		fi
		plan=$(get_data plan.tsv | awk -F '\t' -v day="$day" '$1 == day { print $2 "\t" $3; exit }')
		if [ -z "$plan" ]; then
			echo "No reading plan entry for day $day" >&2
			exit 1
		fi
		refs=$(printf '%s\n' "$plan" | cut -f1)
		ccc_range=$(printf '%s\n' "$plan" | cut -f2)
		{
			printf 'Day %s of 365\n\n' "$day"
			printf 'Bible: %s\n\n' "$refs"
			printf '%s\n' "$refs" | tr ';' '\n' | while IFS= read -r ref; do
				[ -n "$ref" ] || continue
				get_data rsv.tsv | awk -v cmd=ref -v ref="$ref" "$(get_data rsv.awk)"
			done
			printf '\nCatechism: CCC %s\n\n' "$ccc_range"
			get_data rsv.tsv | awk -v cmd=ref -v ref="CCC:$ccc_range" "$(get_data rsv.awk)"
		} | ${PAGER}
		exit
	elif [ "$1" = "-W" ]; then
		export RSV_NOLINEWRAP=1
		shift
	elif [ "$1" = "-h" ] || [ "$isFlag" -eq 1 ]; then
		show_help
	else
		break
	fi
done

cols=$(tput cols 2>/dev/null)
if [ $? -eq 0 ]; then
	export RSV_MAX_WIDTH="$cols"
fi

if [ "${continue_from:-}" = "1" ]; then
	saved_book=$(cut -f1 "$PROGRESS_FILE")
	saved_chapter=$(cut -f2 "$PROGRESS_FILE")
	continue_tmp=$(mktemp) || exit 1
	get_data rsv.tsv | awk -v cmd=from -v start_book="$saved_book" -v start_chapter="$saved_chapter" "$(get_data rsv.awk)" > "$continue_tmp"
	run_reader "$continue_tmp"
	continue_status=$?
	rm -f "$continue_tmp"
	exit "$continue_status"
fi

if [ $# -eq 0 ]; then
	if [ ! -t 0 ]; then
		show_help
	fi

	# Interactive mode
	while true; do
		printf "rsv> "
		if ! read -r ref; then
			break
		fi
		read_reference "$ref"
	done
	exit 0
fi

read_reference "$*"
