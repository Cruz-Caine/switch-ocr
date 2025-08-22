# Switch OCR

A terminal-based tool for OCR'ing Nintendo Switch screenshots via FTP. Perfect for language learning - capture text from games and instantly copy it to your clipboard for translation or study.

![Language Learning](https://img.shields.io/badge/Language-Learning-brightgreen)
![Platform](https://img.shields.io/badge/Platform-Linux%20%7C%20WSL%20%7C%20Termux-blue)

## Features

- 🎮 **Auto-detect Nintendo Switch** via FTP server scanning
- 📱 **TUI Interface** with `gum` for easy screenshot selection
- 🔤 **Multi-language OCR** support (English, Japanese, Spanish)
- 📋 **Clipboard Integration** - instantly copy extracted text
- 🖼️ **Recent Screenshots** - view and select from newest captures
- 🌐 **Cross-platform** - works on Arch, Debian, Ubuntu, WSL, and Termux

## Prerequisites

### Nintendo Switch Setup

1. Install a homebrew FTP server on your Switch (like `ftpd` or `sys-ftpd`)
2. Configure FTP server with credentials (username: `cruz`, password: `password`)
3. Ensure your Switch and computer are on the same network
4. Start the FTP server on your Switch (runs on port 5000)

**Screenshot Location:** The tool automatically fetches screenshots from the emuMMC Album directory:
`emuMMC/RAW1/Nintendo/Album/YYYY/MM/DD/screenshot-files.jpg`

### System Requirements

The script automatically detects your platform and uses appropriate tools:

- **Linux/WSL**: Uses `xclip` or `wl-copy` for clipboard
- **Termux (Android)**: Uses `termux-clipboard-set` for clipboard

## Installation

### Arch Linux

```bash
# Install dependencies
sudo pacman -S gum tesseract tesseract-data-eng tesseract-data-jpn tesseract-data-spa lftp xclip

# For Wayland users, also install:
sudo pacman -S wl-clipboard
```

### Debian/Ubuntu/WSL

```bash
# Update package list
sudo apt update

# Install dependencies
sudo apt install gum tesseract-ocr tesseract-ocr-eng tesseract-ocr-jpn tesseract-ocr-spa lftp xclip

# If gum is not available via apt, install from GitHub releases:
curl -fsSL https://github.com/charmbracelet/gum/releases/latest/download/gum_*_linux_amd64.deb -o gum.deb
sudo dpkg -i gum.deb
rm gum.deb

# For Wayland users in WSL/Linux:
sudo apt install wl-clipboard
```

### Termux (Android)

```bash
# Update packages
pkg update

# Install dependencies
pkg install gum tesseract tesseract-dev lftp termux-api

# Install language packs
pkg install tesseract-eng tesseract-jpn tesseract-spa
```

### Manual Installation of Tesseract Language Data

If language packs aren't available through your package manager:

```bash
# Create tessdata directory
sudo mkdir -p /usr/share/tesseract-ocr/4.00/tessdata

# Download language files
cd /tmp
wget https://github.com/tesseract-ocr/tessdata/raw/main/eng.traineddata
wget https://github.com/tesseract-ocr/tessdata/raw/main/jpn.traineddata  
wget https://github.com/tesseract-ocr/tessdata/raw/main/spa.traineddata

# Install language files
sudo mv *.traineddata /usr/share/tesseract-ocr/4.00/tessdata/
```

## Usage

### Basic Usage

```bash
# Run with defaults (10 screenshots, Spanish OCR)
./switch-ocr.sh

# Specify number of screenshots and language
./switch-ocr.sh -c 5 -l eng

# Use specific Switch IP address
./switch-ocr.sh --ip 192.168.1.100
```

### Command Line Options

```
Options:
    -c, --count NUMBER      Number of recent screenshots to show (default: 10)
    -l, --language LANG     OCR language: eng, jpn, spa (default: spa)
    -i, --ip ADDRESS        Switch IP address (auto-detected if not provided)
    -h, --help              Show help message
    -v, --version           Show version information
```

### Language Codes

- `eng` - English
- `jpn` - Japanese  
- `spa` - Spanish (default)

## How It Works

1. **Discovery**: Automatically scans your network to find your Switch's FTP server (port 5000)
2. **Fetch**: Downloads the most recent screenshots from `emuMMC/RAW1/Nintendo/Album/` using recursive directory traversal
3. **Select**: Use the TUI interface to browse and select screenshots sorted by modification time
4. **OCR**: Performs text recognition using Tesseract OCR with language-specific models
5. **Copy**: Automatically copies extracted text to your clipboard for easy pasting

## Language Learning Workflow

1. Take screenshots of text in games using Switch's screenshot button
2. Run `switch-ocr.sh` on your computer
3. Select the screenshot containing text you want to study
4. Text is automatically copied to clipboard
5. Paste into translation apps, Anki, or study materials

## Troubleshooting

### Switch Not Detected

- Ensure FTP server is running on your Switch
- Check that both devices are on the same network
- Try specifying the IP manually with `-i` option
- Verify FTP server is running on port 5000

### OCR Not Working

- Ensure screenshots contain clear, readable text
- Try different OCR languages with `-l` option
- Check that tesseract language data is installed
- Screenshots with complex backgrounds may need preprocessing

### Dependencies Missing

```bash
# Check if dependencies are installed
which gum tesseract lftp xclip

# For Termux users, check:
which termux-clipboard-set
```

### Permission Issues

```bash
# Make script executable
chmod +x switch-ocr.sh

# If having clipboard issues on Linux:
echo "test" | xclip -selection clipboard
```

## Technical Details

- **FTP Client**: Uses `lftp` with mirror command for recursive directory synchronization
- **Screenshot Path**: `emuMMC/RAW1/Nintendo/Album/YYYY/MM/DD/*.jpg` (Nintendo's date-based organization)
- **OCR Engine**: Tesseract OCR with support for multiple languages
- **UI Framework**: Gum for beautiful terminal interfaces
- **Clipboard**: Cross-platform clipboard support (xclip/wl-copy/termux-api)
- **Network Discovery**: TCP port scanning on port 5000 to find Switch FTP servers

## Contributing

Feel free to submit issues, feature requests, or pull requests. This tool is designed specifically for language learning workflows.

## License

MIT License - feel free to modify and distribute.

---

**Perfect for language learners studying Japanese, Spanish, or English through gaming! 🎮📚**