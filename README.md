# Switch OCR Scripts

A collection of TUI tools for performing OCR on Nintendo Switch screenshots via FTP. Features multiple script variants optimized for different use cases - from basic OCR to advanced preprocessing and quick workflows.

## Features

- 🔍 **Multiple OCR Languages**: English, Japanese, Spanish
- ⚡ **Speed Optimized**: Remote file listing, IP caching, on-demand downloads
- ✂️ **Crop Support**: Interactive region selection with flameshot
- 🔧 **Image Preprocessing**: Advanced enhancement for better OCR accuracy
- 📋 **Clipboard Integration**: Automatic copying of OCR results
- 🎯 **TUI Interface**: Beautiful terminal interface with gum

## Quick Start

### Master Menu Script
Use `switch-ocr-menu.sh` to easily choose which script to run:

```bash
./switch-ocr-menu.sh    # Shows interactive menu with all available scripts
```

The menu presents all scripts with descriptions and lets you select the best one for your needs. The Enhanced script is recommended and highlighted as the default choice.

## Available Scripts

### 0. `switch-ocr-menu.sh` - Master Menu (Recommended)
Interactive menu to choose and launch any of the OCR scripts.

**Features:**
- Beautiful TUI interface showing all available scripts
- Script descriptions and recommendations
- Info panel explaining each script's features
- Enhanced script as default/recommended option

**Usage:**
```bash
./switch-ocr-menu.sh    # Launch interactive menu
```

### 1. `switch-ocr.sh` - Basic OCR
The original script with full screenshot downloads for reliable operation.

**Features:**
- Downloads screenshots locally for processing
- Basic OCR functionality with language selection
- Reliable but slower due to bulk downloads

**Usage:**
```bash
./switch-ocr.sh                    # Default settings
./switch-ocr.sh -c 5 -l eng        # Show 5 screenshots, English OCR
```

### 2. `switch-ocr-fast.sh` - Speed Optimized
Enhanced with performance optimizations for faster operation.

**Features:**
- Remote file listing (no bulk downloads)
- IP caching for instant reconnection
- On-demand screenshot download only when selected
- Fast network scanning with reduced timeouts

**Usage:**
```bash
./switch-ocr-fast.sh                # Default settings
./switch-ocr-fast.sh -c 10 -l spa  # Show 10 screenshots, Spanish OCR
```

### 3. `switch-ocr-fast-crop.sh` - Fast + Crop
Combines speed optimizations with flameshot crop functionality.

**Features:**
- All speed optimizations from fast script
- Interactive crop selection with flameshot
- OCR on selected region for better accuracy
- Option to skip crop and use full image

**Usage:**
```bash
./switch-ocr-fast-crop.sh           # Default settings with crop option
```

### 4. `switch-ocr-enhanced.sh` - Advanced Features
The most feature-rich script with preprocessing and all capabilities.

**Features:**
- Advanced ImageMagick preprocessing (clean, contrast, none)
- Command-line preprocessing selection
- All crop and speed features included
- "Refresh and OCR Most Recent" quick option

**Usage:**
```bash
./switch-ocr-enhanced.sh            # Default with contrast preprocessing
./switch-ocr-enhanced.sh -p clean   # Use clean preprocessing
./switch-ocr-enhanced.sh -p none    # Disable preprocessing
```

**Preprocessing Options:**
- **clean**: Basic enhancement with grayscale and sharpening
- **contrast**: High contrast with sigmoidal adjustment (default)
- **threshold**: Black and white threshold for high contrast text
- **adaptive**: Adaptive threshold for varying lighting conditions
- **denoise**: Noise reduction with enhancement
- **morphology**: Morphological operations to clean up text
- **unsharp**: Unsharp mask for better text definition
- **level**: Level adjustment for better contrast
- **despeckle**: Remove speckles and noise
- **edge**: Edge enhancement for text clarity
- **none**: Disable preprocessing

### 5. `switch-ocr-quick.sh` - Rapid Workflow
Streamlined script for quick successive OCR operations.

**Features:**
- Automatically gets latest screenshot
- Assumes crop is wanted (no prompts)
- Uses contrast preprocessing by default
- Copies to clipboard and shows in terminal
- Ask to repeat for quick successive operations

**Usage:**
```bash
./switch-ocr-quick.sh               # Quick OCR workflow
./switch-ocr-quick.sh -l eng        # Quick OCR with English
```

## Installation

### Dependencies

**Core Requirements:**
```bash
# Arch Linux
sudo pacman -S gum tesseract tesseract-data-eng tesseract-data-spa lftp flameshot imagemagick feh xclip

# Ubuntu/Debian
sudo apt install gum tesseract-ocr tesseract-ocr-eng tesseract-ocr-spa lftp flameshot imagemagick feh xclip

# macOS
brew install gum tesseract lftp flameshot imagemagick feh
```

**Individual Tools:**
- `gum` - TUI components and styling
- `tesseract` - OCR engine with language data
- `lftp` - FTP client for Switch communication
- `flameshot` - Screenshot and crop tool (enhanced/crop scripts)
- `imagemagick` - Image preprocessing (enhanced script)
- `eog`/`feh`/`xviewer` - Image viewer (crop scripts, eog preferred)
- `xclip`/`wl-copy` - Clipboard management

### Setup

#### Easy Installation (Recommended)

1. **Clone or download the scripts**
2. **Install dependencies** (see above)
3. **Run the installer:**
   ```bash
   ./install.sh
   ```
4. **Set up Nintendo Switch FTP server** (ftpd homebrew app)

**💡 Pro Tip:** While the scripts can auto-detect your Switch's IP address, this feature is unreliable and can be slow. For best results, check your Switch's network settings (System Settings → Internet) to get the IP address and use the `-i` option:

```bash
switch-ocr -i 192.168.1.XXX    # Replace XXX with your Switch's actual IP
```

After installation, you can use these convenient commands:
- `switch-ocr` - Master menu (recommended)
- `switch-ocr-enhanced` - Advanced features
- `switch-ocr-quick` - Rapid workflow
- `switch-ocr-fast-crop` - Fast + crop
- `switch-ocr-fast` - Speed optimized
- `switch-ocr-basic` - Original reliable

#### Manual Setup

1. **Clone or download the scripts**
2. **Make executable:**
   ```bash
   chmod +x switch-ocr*.sh
   ```
3. **Install dependencies** (see above)
4. **Set up Nintendo Switch FTP server** (ftpd homebrew app)

## Usage Guide

### Common Options

All scripts support these common options:

- `-c, --count NUMBER` - Number of recent screenshots to show (default: 10)
- `-l, --language LANG` - OCR language: eng, jpn, spa (default: spa)
- `-i, --ip ADDRESS` - Switch IP address (auto-detected if not provided)
- `-h, --help` - Show help message
- `-v, --version` - Show version information

### Enhanced Script Options

The enhanced script (`switch-ocr-enhanced.sh`) includes additional options:

- `-p, --preprocess METHOD` - Preprocessing method: clean, contrast, threshold, adaptive, denoise, morphology, unsharp, level, despeckle, edge, none (default: contrast)

### Workflow Examples

**Basic OCR:**
```bash
./switch-ocr.sh -l eng              # English OCR, show 10 recent screenshots
```

**Quick crop workflow:**
```bash
./switch-ocr-fast-crop.sh           # Fast script with crop capability
```

**Advanced preprocessing:**
```bash
./switch-ocr-enhanced.sh -p contrast -l eng  # Contrast enhancement + English
./switch-ocr-enhanced.sh -p threshold        # High contrast black/white threshold
./switch-ocr-enhanced.sh -p adaptive         # Adaptive threshold for varying lighting
./switch-ocr-enhanced.sh -p denoise          # Noise reduction for pixelated screenshots
```

**Rapid successive OCR:**
```bash
./switch-ocr-quick.sh               # Get latest → crop → OCR → repeat
```

## Performance Comparison

| Script | Speed | Features | Use Case |
|--------|-------|----------|----------|
| `switch-ocr.sh` | ⭐⭐ | Basic | Reliable, simple OCR |
| `switch-ocr-fast.sh` | ⭐⭐⭐⭐ | Speed optimized | Fast OCR without crop |
| `switch-ocr-fast-crop.sh` | ⭐⭐⭐⭐ | Speed + crop | Fast OCR with region selection |
| `switch-ocr-enhanced.sh` | ⭐⭐⭐ | All features | Advanced OCR with preprocessing |
| `switch-ocr-quick.sh` | ⭐⭐⭐⭐⭐ | Rapid workflow | Quick successive operations |

## Technical Details

### Speed Optimizations

1. **Remote File Listing**: Scripts use `lftp find` to list files remotely instead of downloading everything
2. **IP Caching**: Detected Switch IP is cached in `~/.switch-ocr-ip` for instant reconnection
3. **On-Demand Downloads**: Screenshots are only downloaded when selected
4. **Fast Network Scanning**: Reduced timeouts and prioritized IP ranges
5. **Unique File Naming**: Timestamp-based naming prevents conflicts and stale data reuse

### Image Preprocessing

The enhanced script offers multiple preprocessing methods optimized for different OCR scenarios:

1. **Clean**: Basic enhancement with grayscale and sharpening
2. **Contrast**: High contrast with sigmoidal adjustment (default) 
3. **Threshold**: Black and white threshold for high contrast text
4. **Adaptive**: Adaptive threshold for varying lighting conditions
5. **Denoise**: Noise reduction with enhancement for pixelated screenshots
6. **Morphology**: Morphological operations to clean up text artifacts
7. **Unsharp**: Unsharp mask for better text definition
8. **Level**: Level adjustment for better overall contrast
9. **Despeckle**: Remove speckles and noise while preserving text
10. **Edge**: Edge enhancement for text clarity
11. **None**: No preprocessing applied

### Crop Functionality

Crop-enabled scripts use this workflow:
1. Open downloaded screenshot in image viewer (eog preferred, feh/xviewer as fallbacks)
2. Launch flameshot for region selection
3. Save cropped region or cancel to use full image
4. Proceed with OCR on selected area

## Troubleshooting

### Common Issues

**"No screenshots found"** or **"Cannot connect to Switch"**
- Ensure Switch FTP server is running (ftpd homebrew)
- Check network connectivity
- **Manual IP is recommended:** Check your Switch's network settings (System Settings → Internet) and use `-i IP_ADDRESS`
- Auto-detection is unreliable and slow - manual IP specification works much better

**"OCR failed"**
- Check if tesseract language data is installed
- Try different preprocessing methods (enhanced script)
- Ensure image contains readable text

**"Cannot connect to Switch"**
- Verify FTP server is running on Switch
- Check firewall settings
- Try manual IP specification with `-i` option

**Crop functionality not working**
- Install required image viewer (eog preferred, feh/xviewer as alternatives)
- Ensure flameshot is properly installed
- Check display/X11 environment

### Performance Issues

**Slow screenshot listing**
- Use fast variants (`-fast.sh` scripts)
- Check network latency to Switch
- Clear IP cache: `rm ~/.switch-ocr-ip`

**Poor OCR accuracy**
- Try different preprocessing methods (enhanced script)
- Use crop functionality for better region selection
- Verify correct language selection

## Installation & Removal

### Easy Installation
```bash
./install.sh                   # Install to ~/.local/bin
./install.sh -d /usr/local/bin # Install system-wide (requires sudo)
```

### Uninstallation
```bash
./uninstall.sh                 # Remove with confirmation
./uninstall.sh -f              # Force remove without confirmation
```

The installer creates convenient symlinks so you can run commands like `switch-ocr` from anywhere.

## File Structure

```
switch-ocr/
├── install.sh                 # Easy installer script
├── uninstall.sh               # Clean uninstaller script
├── switch-ocr-menu.sh         # Master menu script (recommended entry point)
├── switch-ocr-enhanced.sh     # Advanced with preprocessing (default choice)
├── switch-ocr-quick.sh        # Rapid workflow script
├── switch-ocr-fast-crop.sh    # Fast + crop functionality
├── switch-ocr-fast.sh         # Speed optimized version
├── switch-ocr.sh              # Basic OCR script
└── README.md                  # This documentation
```

## Contributing

When modifying scripts:
1. Follow existing naming conventions
2. Use unique timestamp-based filenames for temporary files
3. Implement proper cleanup in trap handlers
4. Test with different Switch configurations
5. Update this README for new features

## License

These scripts are provided as-is for educational and personal use.