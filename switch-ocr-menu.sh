#!/bin/bash

SCRIPT_NAME="Switch OCR Menu"
VERSION="1.0.0"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
    cat << EOF
$SCRIPT_NAME v$VERSION

Master menu for Switch OCR scripts - choose which variant to run

Usage: $0 [OPTIONS]

Options:
    -h, --help              Show this help message
    -v, --version           Show version information

Available Scripts:
    1. Enhanced (default)   - Advanced features with preprocessing and crop
    2. Quick               - Rapid workflow for successive OCR operations  
    3. Fast + Crop         - Speed optimized with crop functionality
    4. Fast                - Speed optimized without crop
    5. Basic               - Original reliable script

Examples:
    $0                     # Show menu to select script
    $0 --help              # Show this help
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                usage
                exit 0
                ;;
            -v|--version)
                echo "$SCRIPT_NAME v$VERSION"
                exit 0
                ;;
            *)
                echo "Error: Unknown option $1"
                usage
                exit 1
                ;;
        esac
    done
}

check_dependencies() {
    local missing_deps=()
    
    command -v gum >/dev/null 2>&1 || missing_deps+=("gum")
    
    if [[ ${#missing_deps[@]} -gt 0 ]]; then
        echo "Error: Missing required dependencies:"
        printf '  %s\n' "${missing_deps[@]}"
        echo ""
        echo "Please install gum for the menu interface."
        echo "On Arch Linux: sudo pacman -S gum"
        exit 1
    fi
}

check_scripts() {
    local missing_scripts=()
    
    [[ -f "$SCRIPT_DIR/switch-ocr-enhanced.sh" ]] || missing_scripts+=("switch-ocr-enhanced.sh")
    [[ -f "$SCRIPT_DIR/switch-ocr-quick.sh" ]] || missing_scripts+=("switch-ocr-quick.sh")
    [[ -f "$SCRIPT_DIR/switch-ocr-fast-crop.sh" ]] || missing_scripts+=("switch-ocr-fast-crop.sh")
    [[ -f "$SCRIPT_DIR/switch-ocr-fast.sh" ]] || missing_scripts+=("switch-ocr-fast.sh")
    [[ -f "$SCRIPT_DIR/switch-ocr.sh" ]] || missing_scripts+=("switch-ocr.sh")
    
    if [[ ${#missing_scripts[@]} -gt 0 ]]; then
        echo "Warning: Some OCR scripts are missing:"
        printf '  %s\n' "${missing_scripts[@]}"
        echo ""
        echo "Available scripts will still be shown in the menu."
    fi
}

show_script_info() {
    local script="$1"
    
    case "$script" in
        "Enhanced")
            gum style --foreground 75 "🔧 Advanced Features Script"
            echo "• ImageMagick preprocessing (clean, contrast, none)"
            echo "• Flameshot crop functionality" 
            echo "• Speed optimizations"
            echo "• 'Refresh and OCR Most Recent' quick option"
            echo "• Best for: Advanced users wanting all features"
            ;;
        "Quick")
            gum style --foreground 75 "⚡ Rapid Workflow Script"
            echo "• Automatically gets latest screenshot"
            echo "• Assumes crop is wanted (no prompts)"
            echo "• Uses contrast preprocessing by default"
            echo "• Ask to repeat for successive operations"
            echo "• Best for: Quick repeated OCR tasks"
            ;;
        "Fast + Crop")
            gum style --foreground 75 "🚀 Speed + Crop Script"
            echo "• All speed optimizations"
            echo "• Interactive crop selection with flameshot"
            echo "• No preprocessing (raw speed)"
            echo "• Option to skip crop and use full image"
            echo "• Best for: Fast OCR with region selection"
            ;;
        "Fast")
            gum style --foreground 75 "🚀 Speed Optimized Script"
            echo "• Remote file listing (no bulk downloads)"
            echo "• IP caching for instant reconnection"
            echo "• On-demand screenshot downloads"
            echo "• No crop or preprocessing (maximum speed)"
            echo "• Best for: Fast simple OCR without extras"
            ;;
        "Basic")
            gum style --foreground 75 "📋 Original Reliable Script"
            echo "• Downloads screenshots locally"
            echo "• Basic OCR functionality"
            echo "• Most reliable but slower"
            echo "• No advanced features"
            echo "• Best for: Simple reliable OCR"
            ;;
    esac
}

show_menu() {
    while true; do
        clear
        gum style --foreground 86 --bold "$SCRIPT_NAME v$VERSION"
        echo ""
        gum style --foreground 75 "Choose a Switch OCR script to run:"
        echo ""
        
        local scripts=()
        local script_files=()
        
        # Add available scripts
        if [[ -f "$SCRIPT_DIR/switch-ocr-enhanced.sh" ]]; then
            scripts+=("🔧 Enhanced (recommended)")
            script_files+=("switch-ocr-enhanced.sh")
        fi
        
        if [[ -f "$SCRIPT_DIR/switch-ocr-quick.sh" ]]; then
            scripts+=("⚡ Quick")
            script_files+=("switch-ocr-quick.sh")
        fi
        
        if [[ -f "$SCRIPT_DIR/switch-ocr-fast-crop.sh" ]]; then
            scripts+=("🚀 Fast + Crop")
            script_files+=("switch-ocr-fast-crop.sh")
        fi
        
        if [[ -f "$SCRIPT_DIR/switch-ocr-fast.sh" ]]; then
            scripts+=("🚀 Fast")
            script_files+=("switch-ocr-fast.sh")
        fi
        
        if [[ -f "$SCRIPT_DIR/switch-ocr.sh" ]]; then
            scripts+=("📋 Basic")
            script_files+=("switch-ocr.sh")
        fi
        
        scripts+=("❓ Show Script Info" "❌ Quit")
        
        if [[ ${#script_files[@]} -eq 0 ]]; then
            gum style --foreground 196 "No OCR scripts found in $SCRIPT_DIR"
            exit 1
        fi
        
        choice=$(printf '%s\n' "${scripts[@]}" | gum choose --height 10)
        
        case "$choice" in
            "🔧 Enhanced (recommended)")
                echo ""
                gum style --foreground 82 "Starting Enhanced OCR Script..."
                exec "$SCRIPT_DIR/switch-ocr-enhanced.sh"
                ;;
            "⚡ Quick")
                echo ""
                gum style --foreground 82 "Starting Quick OCR Script..."
                exec "$SCRIPT_DIR/switch-ocr-quick.sh"
                ;;
            "🚀 Fast + Crop")
                echo ""
                gum style --foreground 82 "Starting Fast + Crop OCR Script..."
                exec "$SCRIPT_DIR/switch-ocr-fast-crop.sh"
                ;;
            "🚀 Fast")
                echo ""
                gum style --foreground 82 "Starting Fast OCR Script..."
                exec "$SCRIPT_DIR/switch-ocr-fast.sh"
                ;;
            "📋 Basic")
                echo ""
                gum style --foreground 82 "Starting Basic OCR Script..."
                exec "$SCRIPT_DIR/switch-ocr.sh"
                ;;
            "❓ Show Script Info")
                clear
                gum style --foreground 86 --bold "Script Information"
                echo ""
                
                info_choice=$(printf '%s\n' "Enhanced" "Quick" "Fast + Crop" "Fast" "Basic" "← Back to Menu" | gum choose)
                
                case "$info_choice" in
                    "← Back to Menu")
                        continue
                        ;;
                    *)
                        clear
                        gum style --foreground 86 --bold "$info_choice Script"
                        echo ""
                        show_script_info "$info_choice"
                        echo ""
                        gum style --foreground 246 "Press Enter to continue..."
                        read -r
                        ;;
                esac
                ;;
            "❌ Quit"|"")
                gum style --foreground 75 "👋 Goodbye!"
                exit 0
                ;;
        esac
    done
}

main() {
    parse_args "$@"
    
    gum style --foreground 86 --bold "$SCRIPT_NAME v$VERSION"
    echo ""
    
    check_dependencies
    check_scripts
    
    # If enhanced script exists, make it the default for direct execution
    if [[ ${#@} -eq 0 ]] && [[ -f "$SCRIPT_DIR/switch-ocr-enhanced.sh" ]]; then
        show_menu
    else
        show_menu
    fi
}

main "$@"