# 🍌 Bananacci Volume

**Enhanced Windows volume control with visual feedback**

Bananacci Volume provides an improved volume control experience with 13 smooth steps and visual banana emoji feedback.

## 🎯 The Problem This Solves

Ever tried to find the perfect volume on a powerful audio system, only to discover that Windows gives you a brutal choice between "whisper quiet" and "wake the neighbors"? 

**The Issue with Default Windows Volume:**
- **Extreme ranges**: With high-end speakers, you might need only 0-2% volume, but Windows doesn't give you enough granularity in that critical low range
- **Too many steps**: Default Windows volume has ~50 increments - navigating through them is tedious and inhuman
- **Poor feedback**: The tiny system volume indicator disappears instantly and shows confusing percentages

**The 🍌 Solution:**
- **Smart 13-step curve**: Carefully designed volume levels that give you precision where you need it most
- **Visual feedback**: Large, clear banana emojis that show exactly where you are
- **Smooth transitions**: No jarring volume jumps - everything fades beautifully
- **Delightfully absurd**: Because computing should be fun, not frustrating

## Known Issues
- **Increased banana consumption**: Being constantly reminded of bananas makes me want to constantly eat them. 

## ✨ Features

- **🍌 Visual Feedback**: See your volume level with 0-13 large full-color banana emojis
- **🔥 Pick Your Own Emoji**: Not a banana person? Swap in any emoji from Settings. Changes apply instantly, and **Undo changes** puts back what you had
- **🎛️ 13-Step Control**: 13 steps up from mute, one banana each (1%, 3%, 5%, 8%, 13%, 21%, 32%, 44%, 57%, 70%, 83%, 92%, 100%)
- **🎵 Smooth Fading**: Beautiful volume transitions instead of jarring jumps
- **🔊 Auto-Unmute**: Automatically unmutes when you increase from 0%
- **⚡ Rapid Response**: Hold down volume keys for quick adjustments
- **🍌 Transparent Display**: Clean, modern interface that doesn't interfere with your work
- **🚀 One-Click Install**: Download one file, double-click, done. No admin rights or extra software needed
- **🔁 Starts with Windows**: On by default; toggle it from the tray icon's right-click menu

## 🚀🚀 Quick Start

### For Everyone (Recommended)

1. **[Download BananacciVolume-Setup.exe](https://github.com/nicktobolski/bananacci/releases/latest/download/BananacciVolume-Setup.exe)**

2. **Double-click it.** That's it: no setup screens and no admin rights needed. Bananacci installs, adds itself to the Start menu, starts with Windows from now on, and launches right away. Press your volume keys to see the bananas.

> **"Windows protected your PC"?** Windows shows this the first time you run a new app that isn't code-signed. Click **More info** → **Run anyway**. You only need to do this once.

To update, download and run the latest installer the same way; your settings are kept.

Prefer not to install anything? Download the `BananacciVolume-vX.X.X.zip` from the [Releases](https://github.com/nicktobolski/bananacci/releases) page instead, extract it, and run `BananacciVolume.exe` from wherever you like.

> **Set up an older version by hand?** If you made your own startup shortcut for a previous version, delete it (press `Win+R`, type `shell:startup`) so Bananacci doesn't start twice.

### For Developers

1. **Clone the repository**:
   ```bash
   git clone https://github.com/nicktobolski/bananacci.git
   cd bananacci
   ```

2. **Run the source script** (requires AutoHotkey v2):
   - Install AutoHotkey v2 from [autohotkey.com](https://www.autohotkey.com/)
   - Double-click `BananacciVolume.ahk`

## 🎮 How to Use

- **Volume Up Key**: Increase volume (shows more bananas)
- **Volume Down Key**: Decrease volume (shows fewer bananas)
- **Hold Keys**: Rapidly adjust volume by holding down the keys
- **Right-click the tray icon** (bottom-right of the taskbar) for:
  - **Settings...** (or just double-click the tray icon): choose the emoji the volume bar is made of. Pick a preset, type or paste one, or click **Open emoji picker...** to choose from every emoji Windows has. Your pick shows on the overlay and is saved right away, with no Save button needed. **Undo changes** puts back whatever you had when you opened Settings
  - **Start with Windows**: check or uncheck to control whether Bananacci launches when you sign in
  - **Uninstall...**: removes Bananacci completely (it's also listed under **Settings › Apps**)
  - **Exit**: closes Bananacci until you open it again from the Start menu

## 📊 Volume Levels

| Bananas | Volume Range | Description |
|---------|-------------|-------------|
| 🍌🍌🍌🍌🍌🍌🍌🍌🍌🍌🍌🍌🍌 | 92-100% | Maximum volume |
| 🍌🍌🍌🍌🍌🍌🍌🍌🍌🍌🍌🍌  | 83-91% | Very high |
| 🍌🍌🍌🍌🍌🍌🍌🍌🍌🍌🍌   | 70-82% | High volume |
| 🍌🍌🍌🍌🍌🍌🍌🍌🍌🍌    | 57-69% | Medium-high |
| 🍌🍌🍌🍌🍌🍌🍌🍌🍌     | 44-56% | Medium |
| 🍌🍌🍌🍌🍌🍌🍌🍌      | 32-43% | Medium-low |
| 🍌🍌🍌🍌🍌🍌🍌       | 21-31% | Low-medium |
| 🍌🍌🍌🍌🍌🍌        | 13-20% | Low |
| 🍌🍌🍌🍌🍌         | 8-12% | Very low |
| 🍌🍌🍌🍌          | 5-7% | Quiet |
| 🍌🍌🍌           | 3-4% | Very quiet |
| 🍌🍌            | 1-2% | Whisper |
| 🍌             | >0-1% | Barely audible |
|               | 0% | Muted |

## 🛠️ System Requirements

- **Windows 10/11** (tested on Windows 10)
- **Volume keys** on your keyboard


## 🔧 Troubleshooting

### Executable won't run
- Make sure you're on Windows 10/11
- If you see "Windows protected your PC", click **More info** → **Run anyway**
- If your browser blocks the download, choose **Keep** from its downloads list
- Check Windows Defender isn't blocking it

### Volume keys not working
- Check if other software is using the volume keys
- Try restarting the executable
- Ensure the program is running (check system tray)

### Bananas not appearing
- Ensure your keyboard has volume control keys
- Check that the program is running
- Try pressing volume keys to trigger the display

### Performance issues
- Close other volume control software that might conflict
- Restart the executable if it becomes unresponsive

## 🎨 Customization

**Change the emoji** without touching any code: open **Settings...** from the tray icon. Your choice is saved in `%APPDATA%\Bananacci Volume\settings.ini` and kept when you update.

For anything else, you'll need to modify the source code and recompile:

1. **Edit `BananacciVolume.ahk`** with your changes
2. **Install AutoHotkey v2** for compilation
3. **Use the compiler**: `Ahk2Exe.exe /in BananacciVolume.ahk /out BananacciVolume.exe`

### Change Emoji Size
`global BANANA_SIZE := 0.8` near the top of the script. `1.0` is the original 36pt size; the overlay resizes itself to fit.

### Change the Drop Shadow
In `CreateShadowResources()`, `2.5 * scale` is the blur and `0.3` (in `shadowColor`) is the opacity.

### Change Display Position
`global OVERLAY_GAP := 36` is the gap (in pixels at 100% scaling) between the overlay and the taskbar, or the bottom of the screen when the taskbar is hidden.

## 📝 Version History

### v1.2.0
- **One-click installer** (`BananacciVolume-Setup.exe`): per-user, no admin rights, no setup screens; adds a Start menu shortcut and a Settings › Apps entry
- **Start with Windows** on by default, toggled from the tray icon's right-click menu
- **Uninstall** from the tray menu or Settings › Apps
- Running a newer installer updates in place and keeps your Start-with-Windows choice
- Portable ZIP still available for people who'd rather not install

### v1.1.0
- **Full-color banana emoji** rendered with Direct2D, with clean transparent edges
- Subtle drop shadow behind the bananas
- **Standalone executable** - no AutoHotkey installation required
- Improved startup experience - shows current volume immediately
- Better GitHub Actions workflow with automatic compilation
- Enhanced installer script

### v1.0.0
- Initial release
- 13-step volume control
- Smooth volume fading
- Banana emoji visual feedback
- Auto-unmute functionality
- Transparent GUI

## 🚀 Development

### Building from Source

1. **Clone the repository**:
   ```bash
   git clone https://github.com/nicktobolski/bananacci.git
   cd bananacci
   ```

2. **Install AutoHotkey v2** for compilation

3. **Compile to executable**:
   ```bash
   "C:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe" /in BananacciVolume.ahk /out BananacciVolume.exe
   ```

### Automated Builds

The project uses GitHub Actions to automatically:
- Compile the .ahk file to .exe
- Create releases with proper versioning (push a tag like `v1.2.0`)
- Build the one-click installer from `installer/BananacciVolume.iss` with [Inno Setup](https://jrsoftware.org/isinfo.php)
- Attach `BananacciVolume-Setup.exe` and a portable ZIP to each release

## 🤝 Contributing

Found a bug or have an idea? We'd love to hear from you.

1. Open an issue on GitHub
2. Describe the problem or feature request
3. We'll get back to you as soon as possible

## 📄 License

This project is open source and available under the MIT License. Feel free to use, modify, and distribute.

## 🙏 Acknowledgments

- Built with AutoHotkey v2
- Inspired by the need for better volume control
- Made with 🍌 and ❤️

---

**Enjoy your bananas 🍌**
