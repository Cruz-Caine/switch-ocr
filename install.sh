#!/bin/bash

SCRIPT_NAME="Switch OCR Installer"
VERSION="1.0.0"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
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

Installs Switch OCR scripts to your local bin directory with convenient commands

Usage: $0 [OPTIONS]

Options:
    -d, --dir DIRECTORY     Install directory (default: $INSTALL_DIR)
    -h, --help              Show this help message
    -v, --version           Show version information

Installed Commands:
    switch-ocr              # Master menu (recommended)
    switch-ocr-enhanced     # Advanced features
    switch-ocr-quick        # Rapid workflow
    switch-ocr-fast-crop    # Fast + crop
    switch-ocr-fast         # Speed optimized
    switch-ocr-basic        # Original reliable

Examples:
    $0                      # Install to ~/.local/bin
    $0 -d /usr/local/bin    # Install system-wide (requires sudo)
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
    while [[ $# -gt 0 ]]; do
        case $1 in
            -d|--dir)
                INSTALL_DIR="$2"
                shift 2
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

check_requirements() {
    print_status "Checking requirements..."
    
    # Check if install directory exists or can be created
    if [[ ! -d "$INSTALL_DIR" ]]; then
        print_status "Creating install directory: $INSTALL_DIR"
        if ! mkdir -p "$INSTALL_DIR" 2>/dev/null; then
            print_error "Cannot create install directory: $INSTALL_DIR"
            print_error "Try running with sudo or choose a different directory"
            exit 1
        fi
    fi
    
    # Check if install directory is in PATH
    if [[ ":$PATH:" != *":$INSTALL_DIR:"* ]]; then
        print_warning "Install directory $INSTALL_DIR is not in your PATH"
        print_warning "Add this line to your ~/.bashrc or ~/.zshrc:"
        echo "export PATH=\"\$PATH:$INSTALL_DIR\""
        echo ""
    fi
    
    # Check for required scripts
    local missing_scripts=()
    [[ -f "$SCRIPT_DIR/switch-ocr-menu.sh" ]] || missing_scripts+=("switch-ocr-menu.sh")
    [[ -f "$SCRIPT_DIR/switch-ocr-enhanced.sh" ]] || missing_scripts+=("switch-ocr-enhanced.sh")
    [[ -f "$SCRIPT_DIR/switch-ocr-quick.sh" ]] || missing_scripts+=("switch-ocr-quick.sh")
    [[ -f "$SCRIPT_DIR/switch-ocr-fast-crop.sh" ]] || missing_scripts+=("switch-ocr-fast-crop.sh")
    [[ -f "$SCRIPT_DIR/switch-ocr-fast.sh" ]] || missing_scripts+=("switch-ocr-fast.sh")
    [[ -f "$SCRIPT_DIR/switch-ocr.sh" ]] || missing_scripts+=("switch-ocr.sh")
    
    if [[ ${#missing_scripts[@]} -gt 0 ]]; then
        print_error "Missing required scripts:"
        printf '  %s\n' "${missing_scripts[@]}"
        exit 1
    fi
    
    print_success "Requirements check passed"
}

install_script() {
    local script_file="$1"
    local command_name="$2"
    local link_path="$INSTALL_DIR/$command_name"
    
    # Remove existing symlink/file if it exists
    if [[ -L "$link_path" ]] || [[ -f "$link_path" ]]; then
        rm -f "$link_path"
    fi
    
    # Create symlink
    if ln -s "$SCRIPT_DIR/$script_file" "$link_path" 2>/dev/null; then
        print_success "Installed: $command_name -> $script_file"
        return 0
    else
        print_error "Failed to install: $command_name"
        return 1
    fi
}

install_scripts() {
    print_status "Installing Switch OCR scripts..."
    echo ""
    
    local install_count=0
    local total_scripts=6
    
    # Install main menu as 'switch-ocr' (default command)
    if install_script "switch-ocr-menu.sh" "switch-ocr"; then
        ((install_count++))
    fi
    
    # Install individual scripts with descriptive names
    if install_script "switch-ocr-enhanced.sh" "switch-ocr-enhanced"; then
        ((install_count++))
    fi
    
    if install_script "switch-ocr-quick.sh" "switch-ocr-quick"; then
        ((install_count++))
    fi
    
    if install_script "switch-ocr-fast-crop.sh" "switch-ocr-fast-crop"; then
        ((install_count++))
    fi
    
    if install_script "switch-ocr-fast.sh" "switch-ocr-fast"; then
        ((install_count++))
    fi
    
    if install_script "switch-ocr.sh" "switch-ocr-basic"; then
        ((install_count++))
    fi
    
    echo ""
    if [[ $install_count -eq $total_scripts ]]; then
        print_success "Successfully installed all $install_count scripts!"
    else
        print_warning "Installed $install_count out of $total_scripts scripts"
    fi
}

show_usage_info() {
    echo ""
    print_status "Installation complete! Available commands:"
    echo ""
    echo "  switch-ocr              # Master menu (recommended - start here!)"
    echo "  switch-ocr-enhanced     # Advanced features with preprocessing"
    echo "  switch-ocr-quick        # Rapid workflow for successive OCR"
    echo "  switch-ocr-fast-crop    # Fast with crop functionality"
    echo "  switch-ocr-fast         # Speed optimized"
    echo "  switch-ocr-basic        # Original reliable script"
    echo ""
    print_status "Quick start:"
    echo "  switch-ocr              # Launch the master menu"
    echo ""
    print_status "To uninstall, run: ./uninstall.sh"
    
    # Check PATH again and show warning if needed
    if [[ ":$PATH:" != *":$INSTALL_DIR:"* ]]; then
        echo ""
        print_warning "Don't forget to add $INSTALL_DIR to your PATH!"
        echo "Add this to your shell config file:"
        echo "export PATH=\"\$PATH:$INSTALL_DIR\""
    fi
}

main() {
    parse_args "$@"
    
    echo -e "${BLUE}$SCRIPT_NAME v$VERSION${NC}"
    echo ""
    
    check_requirements
    echo ""
    install_scripts
    show_usage_info
    
    echo ""
    print_success "Installation complete!"
}

main "$@"