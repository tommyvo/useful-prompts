#!/bin/bash

# Shared helpers for the import-*.sh scripts.
# Sourced by import-claude.sh, import-cursor.sh, import-copilot.sh, import-opencode.sh.
# Not meant to be run directly.

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

import_banner() {
    local title="$1"
    echo -e "${BLUE}╔════════════════════════════════════════════════╗${NC}"
    printf "${BLUE}║ %-48s ║${NC}\n" "$title"
    echo -e "${BLUE}╚════════════════════════════════════════════════╝${NC}"
    echo ""
}

# Print the decoded `description` from a file's YAML frontmatter, on one line.
# Uses Ruby's YAML parser so quoted, escaped and multi-line values come back as
# plain text that the writers below can safely quote again. The description
# entry is parsed on its own, so an invalid line under another key doesn't
# affect it. Warns if the frontmatter isn't valid YAML. If the entry itself
# can't be parsed, takes the text on the `description:` line, minus one pair of
# surrounding quotes.
get_frontmatter_description() {
    ruby -ryaml -e '
        path = ARGV[0]
        lines = File.read(path, encoding: "bom|utf-8").lines.map(&:chomp)
        exit unless lines[0] == "---"
        close = lines.drop(1).index("---") or exit
        block = lines[1, close]

        start = block.index { |l| l.start_with?("description:") } or exit
        entry = [block[start]] + block.drop(start + 1).take_while { |l| l.empty? || l.start_with?(" ", "\t") }

        raw = entry[0].sub(/\Adescription:/, "").strip
        raw = raw[/\A(["\x27])(.*)\1\z/, 2] || raw

        begin
          YAML.parse(block.join("\n"))
        rescue Psych::Exception
          warn "Warning: invalid YAML frontmatter in #{path}; check the imported description."
        end

        begin
          value = YAML.safe_load(entry.join("\n"))["description"]
        rescue Psych::Exception
          value = nil
        end
        value = raw unless value.is_a?(String)

        $stdout.write(value.gsub(/\s*\n\s*/, " ").strip)
    ' "$1"
}

# Print a string as a single-quoted YAML scalar. Single quotes are doubled;
# nothing else needs escaping. Control characters (including newlines) become
# spaces.
yaml_quote() {
    local value="${1//[[:cntrl:]]/ }" q="'"
    printf "'%s'" "${value//$q/$q$q}"
}

# Like yaml_quote, but leave ordinary sentences unquoted, which is how the
# SKILL.md files in this repo are written. Anything doubtful gets quoted.
yaml_scalar() {
    local value="${1//[[:cntrl:]]/ }"
    if [[ "$value" == [A-Za-z]*" "* && "$value" != *": "* && "$value" != *" #"* && "$value" != *[:\ ] ]]; then
        printf '%s' "$value"
    else
        yaml_quote "$value"
    fi
}

# Print the file's body, with the leading --- ... --- frontmatter block
# (and the single blank line that follows it) removed.
strip_frontmatter() {
    awk '
        NR==1 && $0=="---" { infm=1; next }
        infm==1 && $0=="---" { infm=0; closed=1; next }
        infm==1 { next }
        closed==1 && !printed && $0=="" { next }
        { print; printed=1 }
    ' "$1"
}

# Write a Cursor/Claude Code/Opencode style SKILL.md (folder + frontmatter: name/description,
# plus disable-model-invocation unless the 5th arg is "visible", as it is for Opencode).
write_skill_md() {
    local target_dir="$1" name="$2" description="$3" body_file="$4" visibility="${5:-hidden}"
    mkdir -p "$target_dir"
    {
        echo "---"
        echo "name: $name"
        printf 'description: %s\n' "$(yaml_scalar "$description")"
        if [ "$visibility" != "visible" ]; then
            echo "disable-model-invocation: true"
        fi
        echo "---"
        echo ""
        cat "$body_file"
    } >"$target_dir/SKILL.md"
}

# Write a flat prompt file (Copilot prompt file: frontmatter description + agent).
write_flat_prompt() {
    local target_file="$1" description="$2" body_file="$3"
    mkdir -p "$(dirname "$target_file")"
    {
        echo "---"
        printf 'description: %s\n' "$(yaml_quote "$description")"
        echo "agent: agent"
        echo "---"
        echo ""
        cat "$body_file"
    } >"$target_file"
}

# Confirm (default: Yes). Returns 0 to proceed, 1 to cancel.
confirm_proceed() {
    echo -e "${BLUE}Do you want to proceed with the import? [Y/n]${NC} "
    read -r response
    if [ -z "$response" ]; then
        response="y"
    fi
    [[ "$response" =~ ^[Yy]$ ]]
}

# Ask how to handle an item that already exists in the repo but differs from
# the incoming global copy. Prints its choice (overwrite|skip|abort) to
# stdout; all prompt text goes to stderr so it doesn't pollute the result
# when called as choice="$(ask_overwrite_choice "$name")". No default is
# offered — the caller must pick explicitly since this can overwrite work.
ask_overwrite_choice() {
    local name="$1" answer
    while true; do
        echo -e "${YELLOW}⚠️  '$name' already exists in this repo and differs from the incoming version.${NC}" >&2
        echo -e "${BLUE}[o]verwrite / [s]kip / [a]bort?${NC} " >&2
        read -r answer
        case "$answer" in
            [Oo]*)
                echo "overwrite"
                return 0
                ;;
            [Ss]*)
                echo "skip"
                return 0
                ;;
            [Aa]*)
                echo "abort"
                return 0
                ;;
            *)
                echo -e "${RED}Please enter o, s, or a.${NC}" >&2
                ;;
        esac
    done
}
