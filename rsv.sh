#!/bin/sh
# rsv: Read the Revised Standard Version Bible from your terminal
# License: Public domain

SELF="$0"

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

while [ $# -gt 0 ]; do
	isFlag=0
	firstChar="${1%"${1#?}"}"
	if [ "$firstChar" = "-" ]; then
		isFlag=1
	fi

	if [ "$1" = "--" ]; then
		shift
		break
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
		get_data rsv.tsv | awk -v cmd=ref -v ref="$ref" "$(get_data rsv.awk)" | ${PAGER}
	done
	exit 0
fi

get_data rsv.tsv | awk -v cmd=ref -v ref="$*" "$(get_data rsv.awk)" | ${PAGER}
