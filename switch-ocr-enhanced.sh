#!/bin/bash

SCRIPT_NAME="Switch OCR Enhanced"
VERSION="1.0.0"
DEFAULT_COUNT=10
DEFAULT_LANGUAGE="spa"
SWITCH_IP=""
TEMP_DIR="/tmp/switch-ocr-enhanced"
SCREENSHOT_COUNT=$DEFAULT_COUNT
OCR_LANGUAGE=$DEFAULT_LANGUAGE
PREPROCESSING_METHOD="contrast"

usage() {
    cat << EOF
$SCRIPT_NAME v$VERSION

A fast TUI tool for OCR'ing Nintendo Switch screenshots with advanced preprocessing and crop functionality via FTP

Usage: $0 [OPTIONS]

Options:
    -c, --count NUMBER      Number of recent screenshots to show (default: $DEFAULT_COUNT)
    -l, --language LANG     OCR language: eng, jpn, spa (default: $DEFAULT_LANGUAGE)
    -i, --ip ADDRESS        Switch IP address (auto-detected if not provided)
    -p, --preprocess METHOD Preprocessing method: clean, contrast, threshold, adaptive, denoise, morphology, unsharp, level, despeckle, edge, none (default: contrast)
    -h, --help              Show this help message
    -v, --version           Show version information

Speed Optimizations:
    ⚡ Remote file listing (no bulk downloads)
    ⚡ IP caching for instant reconnection
    ⚡ On-demand screenshot download only when selected
    ⚡ Fast network scanning with reduced timeouts

Crop Features:
    ✂️  Interactive crop selection with flameshot
    ✂️  OCR on selected region for better accuracy
    ✂️  Option to skip crop and use full image

Preprocessing Features:
    🔧 Clean: Basic enhancement with grayscale and sharpening
    🔧 Contrast: High contrast with sigmoidal adjustment (default)
    🔧 Threshold: Black and white threshold for high contrast text
    🔧 Adaptive: Adaptive threshold for varying lighting conditions
    🔧 Denoise: Noise reduction with enhancement
    🔧 Morphology: Morphological operations to clean up text
    🔧 Unsharp: Unsharp mask for better text definition
    🔧 Level: Level adjustment for better contrast
    🔧 Despeckle: Remove speckles and noise
    🔧 Edge: Edge enhancement for text clarity

Supported Languages:
    eng - English
    jpn - Japanese  
    spa - Spanish

Examples:
    $0                          # Use defaults (contrast preprocessing)
    $0 -p clean                 # Use clean preprocessing
    $0 -p threshold             # Use threshold preprocessing for high contrast text
    $0 -p adaptive              # Use adaptive threshold for varying lighting
    $0 -p denoise               # Use noise reduction preprocessing
    $0 -p none                  # Disable preprocessing
    $0 -c 5 -l eng -p unsharp   # Show 5 screenshots, English OCR, unsharp preprocessing
    $0 --ip 192.168.1.100       # Use specific Switch IP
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
            -p|--preprocess)
                PREPROCESSING_METHOD="$2"
                if [[ ! "$PREPROCESSING_METHOD" =~ ^(clean|contrast|threshold|adaptive|denoise|morphology|unsharp|level|despeckle|edge|none)$ ]]; then
                    echo "Error: Preprocessing method must be one of: clean, contrast, threshold, adaptive, denoise, morphology, unsharp, level, despeckle, edge, none"
                    exit 1
                fi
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
    if ! command -v eog >/dev/null 2>&1 && ! command -v feh >/dev/null 2>&1 && ! command -v xviewer >/dev/null 2>&1; then
        missing_deps+=("eog, feh, or xviewer (image viewer)")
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
        echo "Please install the missing dependencies."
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
    
    # Ask user if they want to crop (output goes to stderr so it doesn't interfere with return value)
    echo "" >&2
    gum style --foreground 75 "Do you want to crop the screenshot before OCR?" >&2
    local crop_choice
    crop_choice=$(gum choose "Yes, crop with flameshot" "No, use full image")
    
    case "$crop_choice" in
        "Yes, crop with flameshot")
            gum style --foreground 75 "Opening image viewer and flameshot..." >&2
            gum style --foreground 246 "1. The image will open in a viewer" >&2
            gum style --foreground 246 "2. Use flameshot to select the region you want to OCR" >&2
            gum style --foreground 246 "3. Click the save button or press Ctrl+S to save the selection" >&2
            gum style --foreground 246 "4. Press ESC to cancel if you don't want to crop" >&2
            echo "" >&2
            gum style --foreground 75 "Press Enter when ready to start..." >&2
            read -r
            
            # Open the image in background viewer
            if command -v eog >/dev/null 2>&1; then
                eog -f "$input_file" &
                local viewer_pid=$!
            elif command -v feh >/dev/null 2>&1; then
                feh "$input_file" &
                local viewer_pid=$!
            elif command -v xviewer >/dev/null 2>&1; then
                xviewer "$input_file" &
                local viewer_pid=$!
            else
                gum style --foreground 196 "No image viewer found (eog, feh, or xviewer needed)" >&2
                echo "$input_file"
                return 0
            fi
            
            sleep 2  # Give viewer time to open
            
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
            ;;
        *)
            echo "$input_file"
            return 0
            ;;
    esac
}

# Image preprocessing functions using ImageMagick
preprocess_image() {
    local input_file="$1"
    local method="$2"
    local timestamp=$(date +%s%N)
    local output_file="$TEMP_DIR/preprocessed_${method}_${timestamp}.png"
    
    # Clean up any old preprocessed files first
    rm -f "$TEMP_DIR"/preprocessed_*.png 2>/dev/null
    
    case "$method" in
        "clean")
            # Basic cleanup: convert to grayscale, normalize, and slight sharpening
            magick "$input_file" \
                -colorspace Gray \
                -normalize \
                -sharpen 0x1 \
                "$output_file" 2>/dev/null
            ;;
        "contrast")
            # High contrast with sigmoidal adjustment for better text recognition
            magick "$input_file" \
                -colorspace Gray \
                -normalize \
                -sigmoidal-contrast 10,50% \
                -sharpen 0x1 \
                "$output_file" 2>/dev/null
            ;;
        "threshold")
            # Black and white threshold for high contrast text
            magick "$input_file" \
                -colorspace Gray \
                -normalize \
                -threshold 50% \
                "$output_file" 2>/dev/null
            ;;
        "adaptive")
            # Adaptive threshold for varying lighting conditions
            magick "$input_file" \
                -colorspace Gray \
                -adaptive-threshold 15x15+10% \
                "$output_file" 2>/dev/null
            ;;
        "denoise")
            # Noise reduction with slight sharpening
            magick "$input_file" \
                -colorspace Gray \
                -normalize \
                -noise-reduction \
                -enhance \
                -sharpen 0x1 \
                "$output_file" 2>/dev/null
            ;;
        "morphology")
            # Morphological operations to clean up text
            magick "$input_file" \
                -colorspace Gray \
                -normalize \
                -morphology Close Rectangle:1x1 \
                -sharpen 0x1 \
                "$output_file" 2>/dev/null
            ;;
        "unsharp")
            # Unsharp mask for better text definition
            magick "$input_file" \
                -colorspace Gray \
                -normalize \
                -unsharp 0x1+1.0+0.05 \
                "$output_file" 2>/dev/null
            ;;
        "level")
            # Level adjustment for better contrast
            magick "$input_file" \
                -colorspace Gray \
                -normalize \
                -level 10%,90% \
                -sharpen 0x1 \
                "$output_file" 2>/dev/null
            ;;
        "despeckle")
            # Remove speckles and noise
            magick "$input_file" \
                -colorspace Gray \
                -normalize \
                -despeckle \
                -enhance \
                "$output_file" 2>/dev/null
            ;;
        "edge")
            # Edge enhancement for text clarity
            magick "$input_file" \
                -colorspace Gray \
                -normalize \
                -edge 1 \
                -negate \
                -threshold 80% \
                "$output_file" 2>/dev/null
            ;;
        *)
            # Fallback: simple grayscale conversion
            magick "$input_file" \
                -colorspace Gray \
                "$output_file" 2>/dev/null
            ;;
    esac
    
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
    local input_image="$1"
    local final_image="$input_image"
    local output_file="$TEMP_DIR/ocr_result.txt"
    
    # Apply preprocessing based on command line option
    if [[ "$PREPROCESSING_METHOD" != "none" ]]; then
        gum style --foreground 75 "Applying $PREPROCESSING_METHOD preprocessing..." >&2
        local preprocessed_image
        preprocessed_image=$(preprocess_image "$input_image" "$PREPROCESSING_METHOD")
        
        if [[ -f "$preprocessed_image" ]]; then
            final_image="$preprocessed_image"
            gum style --foreground 82 "✓ Preprocessing completed" >&2
        else
            gum style --foreground 196 "⚠ Preprocessing failed, using original image" >&2
        fi
    fi
    
    # Debug information
    echo "DEBUG: Using image: $final_image" >&2
    echo "DEBUG: Image exists: $(ls -la "$final_image" 2>/dev/null || echo 'NO')" >&2
    echo "DEBUG: Output file base: ${output_file%.*}" >&2
    
    # Perform OCR with enhanced PSM options
    gum spin --title "Performing OCR..." -- bash -c "tesseract '$final_image' '${output_file%.*}' -l '$OCR_LANGUAGE' --psm 6 2>&1"
    
    # Try different PSM if first attempt fails or produces poor results
    if [[ ! -f "$output_file" ]] || [[ ! -s "$output_file" ]]; then
        gum spin --title "Retrying OCR with different settings..." -- bash -c "tesseract '$final_image' '${output_file%.*}' -l '$OCR_LANGUAGE' --psm 8 2>&1"
    fi
    
    # If still no output, try PSM 3 (fully automatic page segmentation)
    if [[ ! -f "$output_file" ]] || [[ ! -s "$output_file" ]]; then
        gum spin --title "Final OCR attempt..." -- bash -c "tesseract '$final_image' '${output_file%.*}' -l '$OCR_LANGUAGE' --psm 3 2>&1"
    fi
    
    if [[ -f "$output_file" ]]; then
        local text
        text=$(cat "$output_file")
        if [[ -n "$text" ]]; then
            echo "$text" | $CLIPBOARD_CMD
            gum style --foreground 82 "✓ Text copied to clipboard!"
            echo ""
            gum style --border normal --padding "1 2" --margin "1 0" "$text"
            
            # Show preprocessing info if used
            if [[ "$final_image" != "$input_image" ]]; then
                echo ""
                gum style --foreground 246 "Used preprocessing: $(basename "$final_image" | sed 's/preprocessed_//' | sed 's/\.png//')"
            fi
        else
            gum style --foreground 196 "✗ No text detected in image"
            if [[ "$final_image" != "$input_image" ]]; then
                gum style --foreground 246 "Try a different preprocessing method"
            fi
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
        gum style --foreground 75 "Switch IP: $SWITCH_IP | Language: $OCR_LANGUAGE | Count: $SCREENSHOT_COUNT | Preprocessing: $PREPROCESSING_METHOD"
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
            
            # Add menu options at the beginning
            local menu_options=("⚡ Refresh and OCR Most Recent" "🔄 Refresh" "❌ Quit")
            screenshots=("${menu_options[@]}" "${screenshots[@]}")
            
            gum style --foreground 75 "Select a screenshot to OCR:"
            choice=$(printf '%s\n' "${screenshots[@]}" | gum choose --height 15)
        fi
        
        case "$choice" in
            "⚡ Refresh and OCR Most Recent")
                fetch_screenshots
                if [[ -s "$TEMP_DIR/remote_paths.txt" ]]; then
                    # Get the most recent screenshot (first in list)
                    local latest_remote_path
                    latest_remote_path=$(head -1 "$TEMP_DIR/remote_paths.txt")
                    
                    # Download and process it
                    local downloaded_file
                    downloaded_file=$(download_screenshot "$latest_remote_path")
                    
                    if [[ -n "$downloaded_file" ]] && [[ -f "$downloaded_file" ]]; then
                        # Crop workflow
                        local final_file
                        final_file=$(crop_screenshot "$downloaded_file")
                        
                        if [[ -n "$final_file" ]] && [[ -f "$final_file" ]]; then
                            perform_ocr "$final_file"
                        else
                            gum style --foreground 196 "✗ Failed to process screenshot"
                        fi
                        
                        echo ""
                        gum style --foreground 75 "Press Enter to continue..."
                        read -r
                    else
                        gum style --foreground 196 "✗ Failed to download latest screenshot"
                        echo ""
                        gum style --foreground 75 "Press Enter to continue..."
                        read -r
                    fi
                fi
                ;;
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
                # Need to adjust index since menu options were prepended to screenshots array
                local selected_remote_path=""
                local menu_option_count=3  # Number of menu options prepended
                for i in "${!screenshots[@]}"; do
                    if [[ "${screenshots[$i]}" == "$choice" ]]; then
                        # Adjust index to account for prepended menu options
                        local path_index=$((i - menu_option_count))
                        if [[ $path_index -ge 0 ]]; then
                            selected_remote_path="${screenshot_paths[$path_index]}"
                        fi
                        break
                    fi
                done
                
                if [[ -n "$selected_remote_path" ]]; then
                    # Download on demand (SPEED OPTIMIZATION)
                    local downloaded_file
                    downloaded_file=$(download_screenshot "$selected_remote_path")
                    
                    if [[ -n "$downloaded_file" ]] && [[ -f "$downloaded_file" ]]; then
                        # Crop workflow
                        local final_file
                        final_file=$(crop_screenshot "$downloaded_file")
                        
                        if [[ -n "$final_file" ]] && [[ -f "$final_file" ]]; then
                            perform_ocr "$final_file"
                        else
                            gum style --foreground 196 "✗ Failed to process screenshot"
                        fi
                        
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
    # Clean up all temporary files
    rm -f "$TEMP_DIR"/selected_screenshot*.jpg 2>/dev/null
    rm -f "$TEMP_DIR"/cropped_screenshot*.png 2>/dev/null
    rm -f "$TEMP_DIR"/preprocessed_*.png 2>/dev/null
    rm -f "$TEMP_DIR"/ocr_result.txt 2>/dev/null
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
        gum style --foreground 196 "✗ Cannot connect to Switch at $SWITCH_IP:5000"
        gum style --foreground 75 "Make sure the FTP server is running on your Switch"
        exit 1
    fi
    
    gum style --foreground 82 "✓ Connected to Switch FTP server"
    
    if [[ "$PREPROCESSING_METHOD" == "none" ]]; then
        gum style --foreground 246 "⚠ Image preprocessing disabled"
    else
        gum style --foreground 75 "🔧 Using $PREPROCESSING_METHOD preprocessing for enhanced OCR"
    fi
    
    fetch_screenshots
    show_tui
    cleanup
}

trap cleanup EXIT
main "$@"