#!/bin/bash

# Opencode Skills Installer
# Installs skills to ~/.config/opencode/skills/ for global use, and offers to
# remove command files that share a name with one of those skills (typically
# left over from earlier versions of this script).

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
OPENCODE_CONFIG_DIR="$HOME/.config/opencode"
OPENCODE_SKILLS_DIR="$OPENCODE_CONFIG_DIR/skills"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_DIR="$SCRIPT_DIR/../opencode/skills"

# Check if source directory exists
if [ ! -d "$SKILLS_DIR" ]; then
    echo -e "${RED}Error: Skills directory not found at $SKILLS_DIR${NC}"
    exit 1
fi

# Command files with the same name as a skill in this repo. Left in place they
# would keep running an old copy as /<name>. Other command files are ignored.
remove_legacy_commands() {
    local legacy=() skill dir response

    for skill in "${skills[@]}"; do
        for dir in command commands; do
            if [ -f "$OPENCODE_CONFIG_DIR/$dir/$skill.md" ]; then
                legacy+=("$OPENCODE_CONFIG_DIR/$dir/$skill.md")
            fi
        done
    done

    [ ${#legacy[@]} -gt 0 ] || return 0

    echo -e "${YELLOW}⚠️  These command files share a name with a skill (old installs, or your own):${NC}"
    for file in "${legacy[@]}"; do
        echo "  • $file"
    done
    echo ""
    echo -e "${BLUE}Delete them? Any local edits to them will be lost. [y/N]${NC} "
    read -r response || response=""

    if [[ "$response" =~ ^[Yy]$ ]]; then
        rm -f -- "${legacy[@]}"
        echo -e "${GREEN}✓${NC} Removed ${#legacy[@]} command file(s)."
    else
        echo "Kept the command files."
    fi
    echo ""
}

echo -e "${BLUE}╔════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║          Opencode Skills Installer             ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════╝${NC}"
echo ""

# Collect skills
skills=()
while IFS= read -r -d '' dir; do
    [ -f "$dir/SKILL.md" ] && skills+=("$(basename "$dir")")
done < <(find "$SKILLS_DIR" -mindepth 1 -maxdepth 1 -type d -print0 | sort -z)

if [ ${#skills[@]} -eq 0 ]; then
    echo -e "${RED}No skills found in $SKILLS_DIR${NC}"
    exit 1
fi

echo -e "${YELLOW}⚠️  This will install the following skills globally for Opencode:${NC}"
echo ""
echo -e "${GREEN}Skills (${#skills[@]}):${NC}"
for skill in "${skills[@]}"; do
    echo "  • $skill"
done
echo ""

echo -e "${BLUE}Target directory:${NC} $OPENCODE_SKILLS_DIR"
echo ""

# Categorize: added, modified, unchanged
added=()
modified=()
unchanged=()

for skill in "${skills[@]}"; do
    target="$OPENCODE_SKILLS_DIR/$skill/SKILL.md"
    source="$SKILLS_DIR/$skill/SKILL.md"
    if [ -f "$target" ]; then
        if cmp -s "$source" "$target"; then
            unchanged+=("$skill")
        else
            modified+=("$skill")
        fi
    else
        added+=("$skill")
    fi
done

# Show what will change
if [ ${#added[@]} -gt 0 ]; then
    echo -e "${GREEN}The following skills will be ADDED:${NC}"
    for skill in "${added[@]}"; do
        echo "  • $skill"
    done
    echo ""
fi

if [ ${#modified[@]} -gt 0 ]; then
    echo -e "${YELLOW}⚠️  The following skills will be MODIFIED / OVERWRITTEN:${NC}"
    for skill in "${modified[@]}"; do
        echo "  • $skill"
    done
    echo ""
fi

if [ ${#unchanged[@]} -gt 0 ]; then
    echo -e "${BLUE}The following skills are already up-to-date (no changes):${NC}"
    for skill in "${unchanged[@]}"; do
        echo "  • $skill"
    done
    echo ""
fi

# Nothing to install? Old command files may still need removing.
if [ ${#added[@]} -eq 0 ] && [ ${#modified[@]} -eq 0 ]; then
    echo -e "${GREEN}✅ All skills are already up-to-date. Nothing to install.${NC}"
    echo ""
    remove_legacy_commands
    exit 0
fi

# Confirm installation (default: Yes)
echo -e "${BLUE}Do you want to proceed with the installation? [Y/n]${NC} "
read -r response

if [ -z "$response" ]; then
    response="y"
fi

if [[ ! "$response" =~ ^[Yy]$ ]]; then
    echo -e "${RED}Installation cancelled.${NC}"
    exit 0
fi

echo ""
echo -e "${BLUE}Installing skills...${NC}"
echo ""

for skill in "${skills[@]}"; do
    target_dir="$OPENCODE_SKILLS_DIR/$skill"
    mkdir -p "$target_dir"
    cp "$SKILLS_DIR/$skill/SKILL.md" "$target_dir/SKILL.md"
    echo "  ✓ $skill"
done
echo ""

remove_legacy_commands

echo -e "${GREEN}✅ Installation complete!${NC}"
echo ""
echo -e "${BLUE}Usage in Opencode:${NC}"
echo "  Mention a skill with @ in your prompt, or pick one from /skills."
echo ""
echo -e "${BLUE}Examples:${NC}"
echo "  @local-code-review"
echo "  @commit-message"
echo "  @gh-pr-code-review 123"
echo ""
echo -e "${BLUE}For more information, visit:${NC} https://opencode.ai/docs/skills/"
echo ""
