#!/bin/bash

SCRIPT_NAME="Switch OCR"
VERSION="1.0.0"
DEFAULT_COUNT=10
DEFAULT_LANGUAGE="spa"
SWITCH_IP=""
TEMP_DIR="/tmp/switch-ocr"
SCREENSHOT_COUNT=$DEFAULT_COUNT
OCR_LANGUAGE=$DEFAULT_LANGUAGE

usage() {
    cat << EOF
$SCRIPT_NAME v$VERSION

A TUI tool for OCR'ing Nintendo Switch screenshots via FTP

Usage: $0 [OPTIONS]

Options:
    -c, --count NUMBER      Number of recent screenshots to show (default: $DEFAULT_COUNT)
    -l, --language LANG     OCR language: eng, jpn, spa (default: $DEFAULT_LANGUAGE)
    -i, --ip ADDRESS        Switch IP address (auto-detected if not provided)
    -h, --help              Show this help message
    -v, --version           Show version information

Supported Languages:
    eng - English
    jpn - Japanese  
    spa - Spanish

Examples:
    $0                      # Use defaults (10 screenshots, Spanish OCR)
    $0 -c 5 -l eng          # Show 5 screenshots, use English OCR
    $0 --ip 192.168.1.100   # Use specific Switch IP
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -c|--count)
                SCREENSHOT_COUNT="$2"
                if ! [[ "$SCREENSHOT_COUNT" =~ ^[0-9]+$ ]] || [[ "$SCREENSHOT_COUNT" -lt 1 ]]; then
                    echo "Error: Screenshot count must be a positive number"
                    exit 1
                fi
                shift 2
                ;;
            -l|--language)
                OCR_LANGUAGE="$2"
                if [[ ! "$OCR_LANGUAGE" =~ ^(eng|jpn|spa)$ ]]; then
                    echo "Error: Language must be one of: eng, jpn, spa"
                    exit 1
                fi
                shift 2
                ;;
            -i|--ip)
                SWITCH_IP="$2"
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
                echo "Error: Unknown option $1"
                usage
                exit 1
                ;;
        esac
    done
}

check_dependencies() {
    local missing_deps=()
    
    # Check for required tools
    command -v gum >/dev/null 2>&1 || missing_deps+=("gum")
    command -v tesseract >/dev/null 2>&1 || missing_deps+=("tesseract")
    command -v lftp >/dev/null 2>&1 || missing_deps+=("lftp")
    
    # Check clipboard tool based on platform
    if command -v termux-clipboard-set >/dev/null 2>&1; then
        CLIPBOARD_CMD="termux-clipboard-set"
    elif command -v xclip >/dev/null 2>&1; then
        CLIPBOARD_CMD="xclip -selection clipboard"
    elif command -v wl-copy >/dev/null 2>&1; then
        CLIPBOARD_CMD="wl-copy"
    else
        missing_deps+=("xclip or wl-copy")
    fi
    
    if [[ ${#missing_deps[@]} -gt 0 ]]; then
        echo "Error: Missing required dependencies:"
        printf '  %s\n' "${missing_deps[@]}"
        echo ""
        echo "Please install the missing dependencies. See README.md for installation instructions."
        exit 1
    fi
}

detect_switch_ip() {
    if [[ -n "$SWITCH_IP" ]]; then
        return 0
    fi
    
    gum spin --title "Detecting Switch IP..." -- bash -c "
        # Try to find Switch via FTP port scan on common network ranges
        for network in '192.168.1' '192.168.0' '10.0.0' '172.16.0'; do
            for i in {1..254}; do
                ip=\"\$network.\$i\"
                if timeout 1 bash -c \"echo > /dev/tcp/\$ip/5000\" 2>/dev/null; then
                    # Test if it responds to FTP
                    if echo 'quit' | timeout 3 lftp -u cruz,password \"ftp://\$ip:5000\" 2>/dev/null | grep -q '220'; then
                        echo \"\$ip\" > /tmp/switch_ip
                        break 2
                    fi
                fi
            done
        done
    "
    
    if [[ -f /tmp/switch_ip ]]; then
        SWITCH_IP=""
        SWITCH_IP=$(cat /tmp/switch_ip)
        rm -f /tmp/switch_ip
        return 0
    fi
    
    return 1
}

setup_temp_dir() {
    mkdir -p "$TEMP_DIR"
}

fetch_screenshots() {
    local ftp_url="ftp://cruz:password@${SWITCH_IP}:5000"
    local current_year
    local prev_year
    current_year=$(date +%Y)
    prev_year=$((current_year - 1))
    
    # Use mirror but only for recent years to limit download scope
    gum spin --title "Fetching recent screenshots..." -- bash -c "
        cd '$TEMP_DIR'
        rm -rf 20* 2>/dev/null || true
        
        lftp -c '
            open $ftp_url
            cd emuMMC/RAW1/Nintendo/Album
            
            # Only sync recent years to limit scope
            mirror --only-newer --include-glob=\"*.jpg\" $current_year $current_year 2>/dev/null || true
            mirror --only-newer --include-glob=\"*.jpg\" $prev_year $prev_year 2>/dev/null || true
            
            quit
        '
    "
    
    # Get the most recent screenshots from what we downloaded, sort by filename timestamp
    find "$TEMP_DIR" -name "*.jpg" -type f | \
        while IFS= read -r file; do
            basename_file=$(basename "$file")
            # Extract timestamp prefix for sorting (first 12 characters: YYYYMMDDHHMM)
            if [[ "$basename_file" =~ ^([0-9]{12}) ]]; then
                timestamp="${BASH_REMATCH[1]}"
                echo "$timestamp $file"
            else
                echo "000000000000 $file"
            fi
        done | \
        sort -rn | \
        head -n "$SCREENSHOT_COUNT" | \
        cut -d' ' -f2- > "$TEMP_DIR/recent_screenshots.txt"
    
    # Check if we found any screenshots
    if [[ ! -s "$TEMP_DIR/recent_screenshots.txt" ]]; then
        gum style --foreground 196 "No screenshots found in recent years ($prev_year-$current_year)"
        return 1
    fi
}

perform_ocr() {
    local screenshot="$1"
    local timestamp=$(date +%s%N)
    local output_file="$TEMP_DIR/ocr_result_${timestamp}.txt"
    
    # Clean up any old OCR files first
    rm -f "$TEMP_DIR"/ocr_result*.txt 2>/dev/null
    
    gum spin --title "Performing OCR..." -- tesseract "$screenshot" "${output_file%.*}" -l "$OCR_LANGUAGE" --psm 6
    
    if [[ -f "$output_file" ]]; then
        local text
        text=$(cat "$output_file")
        if [[ -n "$text" ]]; then
            echo "$text" | $CLIPBOARD_CMD
            gum style --foreground 82 "✓ Text copied to clipboard!"
            echo ""
            gum style --border normal --padding "1 2" --margin "1 0" "$text"
        else
            gum style --foreground 196 "✗ No text detected in image"
        fi
        rm -f "$output_file"
    else
        gum style --foreground 196 "✗ OCR failed"
    fi
}

show_tui() {
    while true; do
        clear
        gum style --foreground 86 --bold "$SCRIPT_NAME v$VERSION"
        echo ""
        gum style --foreground 75 "Switch IP: $SWITCH_IP | Language: $OCR_LANGUAGE | Count: $SCREENSHOT_COUNT"
        echo ""
        
        if [[ ! -f "$TEMP_DIR/recent_screenshots.txt" ]] || [[ ! -s "$TEMP_DIR/recent_screenshots.txt" ]]; then
            gum style --foreground 196 "No screenshots found. Make sure your Switch FTP server is running."
            echo ""
            choice=$(gum choose "Refresh" "Quit")
        else
            local screenshots=()
            local screenshot_paths=()
            while IFS= read -r line; do
                basename_file=$(basename "$line")
                # Extract timestamp from filename for display (YYYYMMDDHHMMSSMM format)
                if [[ "$basename_file" =~ ^([0-9]{4})([0-9]{2})([0-9]{2})([0-9]{2})([0-9]{2}) ]]; then
                    year="${BASH_REMATCH[1]}"
                    month="${BASH_REMATCH[2]}"
                    day="${BASH_REMATCH[3]}"
                    hour="${BASH_REMATCH[4]}"
                    minute="${BASH_REMATCH[5]}"
                    timestamp="$year-$month-$day $hour:$minute"
                    display_name="[$timestamp] $basename_file"
                else
                    display_name="$basename_file"
                fi
                screenshots+=("$display_name")
                screenshot_paths+=("$line")
            done < "$TEMP_DIR/recent_screenshots.txt"
            
            screenshots+=("🔄 Refresh" "❌ Quit")
            
            gum style --foreground 75 "Select a screenshot to OCR:"
            choice=$(printf '%s\n' "${screenshots[@]}" | gum choose --height 15)
        fi
        
        case "$choice" in
            "🔄 Refresh"|"Refresh")
                fetch_screenshots
                ;;
            "❌ Quit"|"Quit")
                break
                ;;
            "")
                break
                ;;
            *)
                # Find the full path for the selected screenshot
                local selected_screenshot=""
                for i in "${!screenshots[@]}"; do
                    if [[ "${screenshots[$i]}" == "$choice" ]]; then
                        selected_screenshot="${screenshot_paths[$i]}"
                        break
                    fi
                done
                
                if [[ -f "$selected_screenshot" ]]; then
                    perform_ocr "$selected_screenshot"
                    echo ""
                    gum style --foreground 75 "Press Enter to continue..."
                    read -r
                else
                    gum style --foreground 196 "✗ Screenshot file not found: $selected_screenshot"
                    echo ""
                    gum style --foreground 75 "Press Enter to continue..."
                    read -r
                fi
                ;;
        esac
    done
}

cleanup() {
    # Clean up all temporary files
    rm -f "$TEMP_DIR"/ocr_result*.txt 2>/dev/null
    rm -rf "$TEMP_DIR"
}

main() {
    parse_args "$@"
    
    gum style --foreground 86 --bold "$SCRIPT_NAME v$VERSION"
    echo ""
    
    check_dependencies
    setup_temp_dir
    
    if ! detect_switch_ip; then
        SWITCH_IP=$(gum input --placeholder "Enter Switch IP address")
        if [[ -z "$SWITCH_IP" ]]; then
            gum style --foreground 196 "Error: Switch IP is required"
            exit 1
        fi
    else
        gum style --foreground 82 "✓ Switch detected at $SWITCH_IP"
    fi
    
    # Test connection
    if ! timeout 5 bash -c "echo > /dev/tcp/$SWITCH_IP/5000" 2>/dev/null; then
        gum style --foreground 196 "✗ Cannot connect to Switch at $SWITCH_IP:5000"
        gum style --foreground 75 "Make sure the FTP server is running on your Switch"
        exit 1
    fi
    
    gum style --foreground 82 "✓ Connected to Switch FTP server"
    
    fetch_screenshots
    show_tui
    cleanup
}

trap cleanup EXIT
main "$@"