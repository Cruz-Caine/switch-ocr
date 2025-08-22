#!/bin/bash

SCRIPT_NAME="Switch OCR Interactive"
VERSION="1.0.0"
DEFAULT_COUNT=10
DEFAULT_LANGUAGE="spa"
SWITCH_IP=""
TEMP_DIR="/tmp/switch-ocr-interactive"
SCREENSHOT_COUNT=$DEFAULT_COUNT
OCR_LANGUAGE=$DEFAULT_LANGUAGE

usage() {
    cat << EOF
$SCRIPT_NAME v$VERSION

Fast TUI tool with interactive flameshot cropping for Nintendo Switch screenshots

Usage: $0 [OPTIONS]

Options:
    -c, --count NUMBER      Number of recent screenshots to show (default: $DEFAULT_COUNT)
    -l, --language LANG     OCR language: eng, jpn, spa (default: $DEFAULT_LANGUAGE)
    -i, --ip ADDRESS        Switch IP address (auto-detected if not provided)
    -h, --help              Show this help message
    -v, --version           Show version information

Interactive Workflow:
    1. Select screenshot from TUI menu
    2. Flameshot opens - draw rectangle around text area  
    3. OCR is performed on selected area
    4. Text copied to clipboard

Speed Optimizations:
    ⚡ Remote file listing (no bulk downloads)
    ⚡ IP caching for instant reconnection
    ⚡ On-demand screenshot download
    ⚡ Interactive area selection with flameshot

Supported Languages:
    eng - English
    jpn - Japanese  
    spa - Spanish

Examples:
    $0                      # Interactive crop, Spanish OCR
    $0 -l eng               # Interactive crop, English OCR
    $0 -c 5 -l jpn          # Show 5 screenshots, Japanese OCR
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
    
    command -v gum >/dev/null 2>&1 || missing_deps+=("gum")
    command -v tesseract >/dev/null 2>&1 || missing_deps+=("tesseract")
    command -v lftp >/dev/null 2>&1 || missing_deps+=("lftp")
    command -v flameshot >/dev/null 2>&1 || missing_deps+=("flameshot")
    
    # Check clipboard tool based on platform
    if command -v termux-clipboard-set >/dev/null 2>&1; then
        CLIPBOARD_CMD="termux-clipboard-set"
    elif command -v wl-copy >/dev/null 2>&1; then
        CLIPBOARD_CMD="wl-copy"
    elif command -v xclip >/dev/null 2>&1; then
        CLIPBOARD_CMD="xclip -selection clipboard"
    else
        missing_deps+=("xclip or wl-copy")
    fi
    
    if [[ ${#missing_deps[@]} -gt 0 ]]; then
        echo "Error: Missing required dependencies:"
        printf '  %s\n' "${missing_deps[@]}"
        echo ""
        echo "Please install the missing dependencies:"
        echo "  flameshot - for interactive area selection"
        echo "  See README.md for full installation instructions."
        exit 1
    fi
}

detect_switch_ip() {
    if [[ -n "$SWITCH_IP" ]]; then
        return 0
    fi
    
    # Try cached IP first for instant connection
    local cache_file="$HOME/.switch-ocr-ip"
    if [[ -f "$cache_file" ]]; then
        local cached_ip
        cached_ip=$(cat "$cache_file")
        if timeout 1 bash -c "echo > /dev/tcp/$cached_ip/5000" 2>/dev/null; then
            SWITCH_IP="$cached_ip"
            return 0
        fi
    fi
    
    gum spin --title "Finding Switch..." -- bash -c "
        # Fast scan with reduced timeout, prioritize common ranges
        for network in '192.168.1' '192.168.0' '10.0.0' '172.16.0'; do
            # Check common IP ranges first
            for i in {100..150} {1..99} {151..254}; do
                ip=\"\$network.\$i\"
                if timeout 0.3 bash -c \"echo > /dev/tcp/\$ip/5000\" 2>/dev/null; then
                    # Test if it responds to FTP
                    if echo 'quit' | timeout 1 lftp -u cruz,password \"ftp://\$ip:5000\" 2>/dev/null >/dev/null; then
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
        # Cache the working IP for next time
        echo "$SWITCH_IP" > "$cache_file"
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
    
    # Get remote file listing instead of downloading everything (SPEED OPTIMIZATION)
    gum spin --title "Getting screenshot list..." -- bash -c "
        # Get raw file list from lftp
        lftp -c '
            open $ftp_url
            cd emuMMC/RAW1/Nintendo/Album
            find . -name \"*.jpg\"
            quit
        ' 2>/dev/null | while IFS= read -r filepath; do
            if [[ -n \"\$filepath\" ]]; then
                filename=\$(basename \"\$filepath\")
                # Extract timestamp from filename (first 12 digits: YYYYMMDDHHMM)
                if [[ \"\$filename\" =~ ^([0-9]{12}) ]]; then
                    timestamp=\"\${BASH_REMATCH[1]}\"
                    echo \"\$timestamp \$filepath\"
                fi
            fi
        done | sort -rn | head -n $SCREENSHOT_COUNT > '$TEMP_DIR/remote_screenshots.txt'
    "
    
    # Parse the remote listing to create our screenshot lists
    if [[ -s "$TEMP_DIR/remote_screenshots.txt" ]]; then
        true > "$TEMP_DIR/recent_screenshots.txt"
        true > "$TEMP_DIR/remote_paths.txt"
        
        while read -r line; do
            if [[ -n "$line" ]]; then
                timestamp=$(echo "$line" | cut -d' ' -f1)
                remote_path=$(echo "$line" | cut -d' ' -f2-)
                # Clean up the path (remove ./ prefix)
                clean_path=${remote_path#"./"}
                filename=$(basename "$clean_path")
                
                # Format timestamp for display
                if [[ "$timestamp" =~ ^([0-9]{4})([0-9]{2})([0-9]{2})([0-9]{2})([0-9]{2}) ]]; then
                    year="${BASH_REMATCH[1]}"
                    month="${BASH_REMATCH[2]}"
                    day="${BASH_REMATCH[3]}"
                    hour="${BASH_REMATCH[4]}"
                    minute="${BASH_REMATCH[5]}"
                    display_name="[$year-$month-$day $hour:$minute] $filename"
                else
                    display_name="$filename"
                fi
                
                echo "$display_name" >> "$TEMP_DIR/recent_screenshots.txt"
                echo "$clean_path" >> "$TEMP_DIR/remote_paths.txt"
            fi
        done < "$TEMP_DIR/remote_screenshots.txt"
    fi
    
    # Check if we found any screenshots
    if [[ ! -s "$TEMP_DIR/recent_screenshots.txt" ]]; then
        gum style --foreground 196 "No recent screenshots found"
        return 1
    fi
}

download_screenshot() {
    local remote_path="$1"
    local local_file="$TEMP_DIR/selected_screenshot.jpg"
    local ftp_url="ftp://cruz:password@${SWITCH_IP}:5000"
    
    gum spin --title "Downloading screenshot..." -- lftp -c "
        open $ftp_url
        cd emuMMC/RAW1/Nintendo/Album
        get \"$remote_path\" -o \"$local_file\"
        quit
    " 2>/dev/null
    
    if [[ -f "$local_file" ]]; then
        echo "$local_file"
        return 0
    fi
    
    return 1
}

interactive_crop() {
    local input_image="$1"
    local cropped_image="$TEMP_DIR/cropped_screenshot.jpg"
    
    gum style --foreground 75 "🔥 Draw rectangle around text area to OCR..."
    
    # Use flameshot to interactively select and crop area
    flameshot gui --raw "$input_image" --path "$TEMP_DIR" --filename "cropped_screenshot" 2>/dev/null
    
    # Check if cropped image was created
    if [[ -f "$cropped_image" ]]; then
        echo "$cropped_image"
        return 0
    else
        gum style --foreground 196 "⚠ No area selected, using full image"
        echo "$input_image"
        return 0
    fi
}

perform_ocr() {
    local screenshot="$1"
    local output_file="$TEMP_DIR/ocr_result.txt"
    
    # Apply interactive cropping with flameshot
    local image_to_ocr
    image_to_ocr=$(interactive_crop "$screenshot")
    
    gum spin --title "Performing OCR..." -- tesseract "$image_to_ocr" "${output_file%.*}" -l "$OCR_LANGUAGE" --psm 6
    
    if [[ -f "$output_file" ]]; then
        local text
        text=$(cat "$output_file")
        if [[ -n "$text" ]]; then
            echo "$text" | $CLIPBOARD_CMD
            gum style --foreground 82 "✓ Text copied to clipboard!"
            gum style --foreground 75 "🖱️ Cropped with flameshot"
            echo ""
            gum style --border normal --padding "1 2" --margin "1 0" "$text"
        else
            gum style --foreground 196 "✗ No text detected in selected area"
            gum style --foreground 75 "💡 Try selecting a different region with more text"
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
        gum style --foreground 75 "Switch IP: $SWITCH_IP | Language: $OCR_LANGUAGE | Interactive: flameshot"
        echo ""
        
        if [[ ! -f "$TEMP_DIR/recent_screenshots.txt" ]] || [[ ! -s "$TEMP_DIR/recent_screenshots.txt" ]]; then
            gum style --foreground 196 "No screenshots found. Make sure your Switch FTP server is running."
            echo ""
            choice=$(gum choose "Refresh" "Quit")
        else
            local screenshots=()
            local screenshot_paths=()
            while IFS= read -r line; do
                screenshots+=("$line")
            done < "$TEMP_DIR/recent_screenshots.txt"
            
            while IFS= read -r line; do
                screenshot_paths+=("$line")
            done < "$TEMP_DIR/remote_paths.txt"
            
            screenshots+=("🔄 Refresh" "❌ Quit")
            
            gum style --foreground 75 "Select a screenshot to interactively crop and OCR:"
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
                # Find the remote path for the selected screenshot
                local selected_remote_path=""
                for i in "${!screenshots[@]}"; do
                    if [[ "${screenshots[$i]}" == "$choice" ]]; then
                        selected_remote_path="${screenshot_paths[$i]}"
                        break
                    fi
                done
                
                if [[ -n "$selected_remote_path" ]]; then
                    # Download on demand (SPEED OPTIMIZATION)
                    local downloaded_file
                    downloaded_file=$(download_screenshot "$selected_remote_path")
                    
                    if [[ -n "$downloaded_file" ]] && [[ -f "$downloaded_file" ]]; then
                        perform_ocr "$downloaded_file"
                        echo ""
                        gum style --foreground 75 "Press Enter to continue..."
                        read -r
                    else
                        gum style --foreground 196 "✗ Failed to download screenshot"
                        echo ""
                        gum style --foreground 75 "Press Enter to continue..."
                        read -r
                    fi
                fi
                ;;
        esac
    done
}

cleanup() {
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
    
    # Quick connection test
    if ! timeout 2 bash -c "echo > /dev/tcp/$SWITCH_IP/5000" 2>/dev/null; then
        gum style --foreground 196 "✗ Cannot Switch at $SWITCH_IP:5000"
        gum style --foreground 75 "Make sure the FTP server is running on your Switch"
        exit 1
    fi
    
    gum style --foreground 82 "✓ Connected to Switch FTP server"
    gum style --foreground 75 "🔥 Flameshot ready for interactive cropping"
    
    fetch_screenshots
    show_tui
    cleanup
}

trap cleanup EXIT
main "$@"