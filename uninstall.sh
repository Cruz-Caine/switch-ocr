#!/bin/bash

SCRIPT_NAME="Switch OCR Uninstaller"
VERSION="1.0.0"
INSTALL_DIR="$HOME/.local/bin"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

usage() {
    cat << EOF
$SCRIPT_NAME v$VERSION

Removes Switch OCR scripts from your local bin directory

Usage: $0 [OPTIONS]

Options:
    -d, --dir DIRECTORY     Install directory to remove from (default: $INSTALL_DIR)
    -f, --force             Force removal without confirmation
    -h, --help              Show this help message
    -v, --version           Show version information

Commands to be removed:
    switch-ocr              # Master menu
    switch-ocr-enhanced     # Advanced features
    switch-ocr-quick        # Rapid workflow
    switch-ocr-fast-crop    # Fast + crop
    switch-ocr-fast         # Speed optimized
    switch-ocr-basic        # Original reliable

Examples:
    $0                      # Remove from ~/.local/bin with confirmation
    $0 -f                   # Force remove without confirmation
    $0 -d /usr/local/bin    # Remove from system directory (requires sudo)
EOF
}

print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

parse_args() {
    FORCE_REMOVE=false
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            -d|--dir)
                INSTALL_DIR="$2"
                shift 2
                ;;
            -f|--force)
                FORCE_REMOVE=true
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            -v|--version)
                echo "$SCRIPT_NAME v$VERSION"
                exit 0
                ;;
            *)
                print_error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
}

check_installation() {
    print_status "Checking for installed Switch OCR commands..."
    
    local commands=(
        "switch-ocr"
        "switch-ocr-enhanced" 
        "switch-ocr-quick"
        "switch-ocr-fast-crop"
        "switch-ocr-fast"
        "switch-ocr-basic"
    )
    
    local found_commands=()
    local missing_commands=()
    
    for cmd in "${commands[@]}"; do
        local cmd_path="$INSTALL_DIR/$cmd"
        if [[ -L "$cmd_path" ]] || [[ -f "$cmd_path" ]]; then
            found_commands+=("$cmd")
        else
            missing_commands+=("$cmd")
        fi
    done
    
    if [[ ${#found_commands[@]} -eq 0 ]]; then
        print_warning "No Switch OCR commands found in $INSTALL_DIR"
        echo "Nothing to uninstall."
        exit 0
    fi
    
    echo ""
    print_status "Found ${#found_commands[@]} installed commands:"
    for cmd in "${found_commands[@]}"; do
        local cmd_path="$INSTALL_DIR/$cmd"
        if [[ -L "$cmd_path" ]]; then
            local target=$(readlink "$cmd_path")
            echo "  $cmd -> $target"
        else
            echo "  $cmd (regular file)"
        fi
    done
    
    if [[ ${#missing_commands[@]} -gt 0 ]]; then
        echo ""
        print_status "Not found (already removed):"
        for cmd in "${missing_commands[@]}"; do
            echo "  $cmd"
        done
    fi
    
    echo ""
    return ${#found_commands[@]}
}

confirm_removal() {
    if [[ "$FORCE_REMOVE" == "true" ]]; then
        return 0
    fi
    
    print_warning "This will remove all Switch OCR commands from $INSTALL_DIR"
    echo ""
    read -p "Are you sure you want to continue? [y/N]: " -r
    echo ""
    
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        return 0
    else
        print_status "Uninstallation cancelled."
        exit 0
    fi
}

remove_commands() {
    print_status "Removing Switch OCR commands..."
    echo ""
    
    local commands=(
        "switch-ocr"
        "switch-ocr-enhanced" 
        "switch-ocr-quick"
        "switch-ocr-fast-crop"
        "switch-ocr-fast"
        "switch-ocr-basic"
    )
    
    local removed_count=0
    local total_found=0
    
    for cmd in "${commands[@]}"; do
        local cmd_path="$INSTALL_DIR/$cmd"
        if [[ -L "$cmd_path" ]] || [[ -f "$cmd_path" ]]; then
            ((total_found++))
            if rm -f "$cmd_path" 2>/dev/null; then
                print_success "Removed: $cmd"
                ((removed_count++))
            else
                print_error "Failed to remove: $cmd"
            fi
        fi
    done
    
    echo ""
    if [[ $removed_count -eq $total_found ]]; then
        print_success "Successfully removed all $removed_count commands!"
    else
        print_warning "Removed $removed_count out of $total_found commands"
    fi
    
    return $removed_count
}

show_completion_info() {
    echo ""
    print_status "Uninstallation complete!"
    echo ""
    print_status "The Switch OCR commands have been removed from $INSTALL_DIR"
    print_status "The original scripts in the project directory are unchanged."
    echo ""
    print_status "To reinstall, run: ./install.sh"
}

main() {
    parse_args "$@"
    
    echo -e "${BLUE}$SCRIPT_NAME v$VERSION${NC}"
    echo ""
    
    if ! check_installation; then
        exit 0
    fi
    
    confirm_removal
    remove_commands
    show_completion_info
    
    echo ""
    print_success "Uninstallation complete!"
}

main "$@"