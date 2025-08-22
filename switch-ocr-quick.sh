#!/bin/bash

SCRIPT_NAME="Switch OCR Quick"
VERSION="1.0.0"
DEFAULT_LANGUAGE="spa"
SWITCH_IP=""
TEMP_DIR="/tmp/switch-ocr-quick"
OCR_LANGUAGE=$DEFAULT_LANGUAGE

usage() {
    cat << EOF
$SCRIPT_NAME v$VERSION

Quick OCR tool - gets latest screenshot, crops, preprocesses with contrast, and outputs to terminal

Usage: $0 [OPTIONS]

Options:
    -l, --language LANG     OCR language: eng, jpn, spa (default: $DEFAULT_LANGUAGE)
    -i, --ip ADDRESS        Switch IP address (auto-detected if not provided)
    -h, --help              Show this help message
    -v, --version           Show version information

Features:
    ⚡ Automatically gets the latest screenshot
    ✂️  Interactive crop with flameshot
    🔧 Contrast preprocessing for better OCR
    📋 Copies to clipboard and shows in terminal
    🔄 Ask to repeat for quick successive OCR operations

Examples:
    $0                      # Use defaults (Spanish OCR)
    $0 -l eng               # Use English OCR
    $0 --ip 192.168.1.100   # Use specific Switch IP
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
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
    command -v magick >/dev/null 2>&1 || missing_deps+=("imagemagick (magick command)")
    
    # Check for image viewer (needed for crop functionality)
    if ! command -v feh >/dev/null 2>&1 && ! command -v eog >/dev/null 2>&1 && ! command -v xviewer >/dev/null 2>&1; then
        missing_deps+=("feh, eog, or xviewer (image viewer)")
    fi
    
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
        echo "On Arch Linux: sudo pacman -S gum tesseract tesseract-data-eng tesseract-data-spa lftp flameshot imagemagick feh xclip"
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

fetch_latest_screenshot() {
    local ftp_url="ftp://cruz:password@${SWITCH_IP}:5000"
    
    # Get remote file listing (same as fast scripts but count=1)
    gum spin --title "Getting latest screenshot..." -- bash -c "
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
        done | sort -rn | head -1 > '$TEMP_DIR/remote_screenshots.txt'
    "
    
    # Parse the remote listing to create our screenshot info
    if [[ -s "$TEMP_DIR/remote_screenshots.txt" ]]; then
        true > "$TEMP_DIR/recent_screenshots.txt"
        true > "$TEMP_DIR/remote_paths.txt"
        
        while read -r line; do
            if [[ -n "$line" ]]; then
                timestamp=$(echo "$line" | cut -d' ' -f1)
                remote_path=$(echo "$line" | cut -d' ' -f2-)
                # Clean up the path (remove ./ prefix)
                clean_path=$(echo "$remote_path" | sed 's|^./||')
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
    local timestamp=$(date +%s%N)
    local local_file="$TEMP_DIR/selected_screenshot_${timestamp}.jpg"
    local ftp_url="ftp://cruz:password@${SWITCH_IP}:5000"
    
    # Clean up any old downloaded files first
    rm -f "$TEMP_DIR"/selected_screenshot*.jpg 2>/dev/null
    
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

crop_screenshot() {
    local input_file="$1"
    local timestamp=$(date +%s%N)
    local cropped_file="$TEMP_DIR/cropped_screenshot_${timestamp}.png"
    
    # Clean up any old crop files first
    rm -f "$TEMP_DIR"/cropped_screenshot*.png 2>/dev/null
    
    # Automatically start cropping workflow
    gum style --foreground 75 "Opening image viewer and flameshot..." >&2
    gum style --foreground 246 "Select the region you want to OCR, then save (Ctrl+S) or press ESC to use full image" >&2
    echo "" >&2
    
    # Open the image in background viewer
    if command -v feh >/dev/null 2>&1; then
        feh "$input_file" &
        local viewer_pid=$!
    elif command -v eog >/dev/null 2>&1; then
        eog -f "$input_file" &
        local viewer_pid=$!
    elif command -v xviewer >/dev/null 2>&1; then
        xviewer "$input_file" &
        local viewer_pid=$!
    else
        gum style --foreground 196 "No image viewer found (feh, eog, or xviewer needed)" >&2
        echo "$input_file"
        return 0
    fi
    
    sleep 1.5  # Give viewer time to open
    
    # Use flameshot to crop from screen
    if flameshot gui --path "$cropped_file" 2>/dev/null; then
        # Kill the image viewer
        kill $viewer_pid 2>/dev/null || true
        
        if [[ -f "$cropped_file" ]]; then
            gum style --foreground 82 "✓ Crop saved successfully" >&2
            echo "$cropped_file"
            return 0
        fi
    fi
    
    # Kill the image viewer if still running
    kill $viewer_pid 2>/dev/null || true
    
    gum style --foreground 196 "Crop cancelled or failed, using full image" >&2
    echo "$input_file"
    return 0
}

preprocess_image() {
    local input_file="$1"
    local timestamp=$(date +%s%N)
    local output_file="$TEMP_DIR/preprocessed_contrast_${timestamp}.png"
    
    # Clean up any old preprocessed files first
    rm -f "$TEMP_DIR"/preprocessed_*.png 2>/dev/null
    
    gum spin --title "Applying contrast preprocessing..." -- magick "$input_file" \
        -colorspace Gray \
        -normalize \
        -sigmoidal-contrast 10,50% \
        -sharpen 0x1 \
        "$output_file" 2>/dev/null
    
    if [[ -f "$output_file" ]]; then
        echo "$output_file"
        return 0
    else
        # If preprocessing fails, return original file
        echo "$input_file"
        return 1
    fi
}

perform_ocr() {
    local image_file="$1"
    local timestamp=$(date +%s%N)
    local output_file="$TEMP_DIR/ocr_result_${timestamp}.txt"
    
    # Clean up any old OCR files first
    rm -f "$TEMP_DIR"/ocr_result*.txt 2>/dev/null
    
    gum spin --title "Performing OCR..." -- bash -c "tesseract '$image_file' '${output_file%.*}' -l '$OCR_LANGUAGE' --psm 6 2>&1"
    
    # Try different PSM if first attempt fails
    if [[ ! -f "$output_file" ]] || [[ ! -s "$output_file" ]]; then
        gum spin --title "Retrying OCR..." -- bash -c "tesseract '$image_file' '${output_file%.*}' -l '$OCR_LANGUAGE' --psm 8 2>&1"
    fi
    
    # Final attempt with PSM 3
    if [[ ! -f "$output_file" ]] || [[ ! -s "$output_file" ]]; then
        gum spin --title "Final OCR attempt..." -- bash -c "tesseract '$image_file' '${output_file%.*}' -l '$OCR_LANGUAGE' --psm 3 2>&1"
    fi
    
    if [[ -f "$output_file" ]]; then
        local text
        text=$(cat "$output_file")
        if [[ -n "$text" ]]; then
            echo "$text" | $CLIPBOARD_CMD
            gum style --foreground 82 "✓ Text copied to clipboard!"
            echo ""
            gum style --foreground 75 --bold "OCR Result:"
            gum style --border normal --padding "1 2" --margin "1 0" "$text"
            echo ""
        else
            gum style --foreground 196 "✗ No text detected in image"
        fi
        rm -f "$output_file"
    else
        gum style --foreground 196 "✗ OCR failed"
    fi
}

do_ocr_cycle() {
    clear
    gum style --foreground 86 --bold "$SCRIPT_NAME v$VERSION"
    gum style --foreground 75 "Language: $OCR_LANGUAGE | Switch IP: $SWITCH_IP"
    echo ""
    
    # Get latest screenshot using same logic as fast scripts
    fetch_latest_screenshot
    
    if [[ ! -s "$TEMP_DIR/remote_paths.txt" ]]; then
        gum style --foreground 196 "✗ Failed to get latest screenshot"
        return 1
    fi
    
    # Get the latest screenshot path
    local latest_remote_path
    latest_remote_path=$(head -1 "$TEMP_DIR/remote_paths.txt")
    
    # Download the latest screenshot
    local downloaded_file
    downloaded_file=$(download_screenshot "$latest_remote_path")
    
    if [[ -z "$downloaded_file" ]] || [[ ! -f "$downloaded_file" ]]; then
        gum style --foreground 196 "✗ Failed to download screenshot"
        return 1
    fi
    
    gum style --foreground 82 "✓ Got latest screenshot"
    
    # Crop the screenshot
    local cropped_image
    cropped_image=$(crop_screenshot "$downloaded_file")
    
    if [[ -z "$cropped_image" ]] || [[ ! -f "$cropped_image" ]]; then
        gum style --foreground 196 "✗ Failed to process screenshot"
        return 1
    fi
    
    # Preprocess with contrast
    local processed_image
    processed_image=$(preprocess_image "$cropped_image")
    
    if [[ -f "$processed_image" ]]; then
        gum style --foreground 82 "✓ Preprocessing completed"
    fi
    
    # Perform OCR
    perform_ocr "$processed_image"
    
    return 0
}

cleanup() {
    # Clean up all temporary files
    rm -f "$TEMP_DIR"/selected_screenshot*.jpg 2>/dev/null
    rm -f "$TEMP_DIR"/cropped_screenshot*.png 2>/dev/null
    rm -f "$TEMP_DIR"/preprocessed_*.png 2>/dev/null
    rm -f "$TEMP_DIR"/ocr_result*.txt 2>/dev/null
    rm -f "$TEMP_DIR"/remote_screenshots.txt 2>/dev/null
    rm -f "$TEMP_DIR"/recent_screenshots.txt 2>/dev/null
    rm -f "$TEMP_DIR"/remote_paths.txt 2>/dev/null
    rm -rf "$TEMP_DIR"
}

main() {
    parse_args "$@"
    
    check_dependencies
    setup_temp_dir
    
    if ! detect_switch_ip; then
        SWITCH_IP=$(gum input --placeholder "Enter Switch IP address")
        if [[ -z "$SWITCH_IP" ]]; then
            gum style --foreground 196 "Error: Switch IP is required"
            exit 1
        fi
    fi
    
    # Quick connection test
    if ! timeout 2 bash -c "echo > /dev/tcp/$SWITCH_IP/5000" 2>/dev/null; then
        gum style --foreground 196 "✗ Cannot connect to Switch at $SWITCH_IP:5000"
        gum style --foreground 75 "Make sure the FTP server is running on your Switch"
        exit 1
    fi
    
    # Main loop
    while true; do
        if do_ocr_cycle; then
            echo ""
            if gum confirm "Do another OCR?"; then
                continue
            else
                break
            fi
        else
            echo ""
            gum style --foreground 75 "Press Enter to continue..."
            read -r
            if gum confirm "Try again?"; then
                continue
            else
                break
            fi
        fi
    done
    
    gum style --foreground 75 "👋 Goodbye!"
    cleanup
}

trap cleanup EXIT
main "$@"