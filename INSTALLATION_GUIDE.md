# Arch Linux + end-4/dots-hyprland Hardware-Aware Installer

Automated Arch Linux installation script with end-4's illogical-impulse dotfiles, featuring intelligent hardware detection and automatic configuration.

## Features

### Hardware Detection
- **CPU**: Intel/AMD detection with appropriate microcode installation
- **GPU**: NVIDIA/AMD/Intel detection with optimized driver installation
- **WiFi**: Automatic wireless tools installation
- **Bluetooth**: Automatic bluetooth stack setup
- **Laptop**: Power management (TLP, auto-cpufreq), touchpad gestures
- **Virtual Machine**: Guest agents for VMware, VirtualBox, QEMU/KVM
- **RAM**: zram setup for systems with <8GB RAM
- **Storage**: SSD optimizations (fstrim)

### Software Stack
- **WM**: Hyprland with end-4/dots-hyprland configuration
- **Shell**: bash (with zsh available) + starship prompt
- **Terminal**: kitty, foot
- **Widgets**: Quickshell-based illogical-impulse setup
- **File Manager**: yazi + dolphin
- **Editor**: neovim (fully configured)
- **Development**: git, lazygit, ripgrep, fd, fzf, bat, eza
- **Audio**: PipeWire + WirePlumber + pavucontrol-qt
- **Theme**: Material Design 3 with dynamic colors

## Quick Start

### 1. Boot Arch ISO
Download the latest Arch Linux ISO and boot from it.

### 2. Connect to Internet
```bash
# For WiFi
iwctl
[iwd]# station wlan0 connect "Your-Network"
[iwd]# exit

# Verify connection
ping -c 3 archlinux.org
```

### 3. Download and Run Installer
```bash
# Option 1: Download directly
curl -O https://raw.githubusercontent.com/yourusername/arch-hyprland-install/main/arch-hyprland-install.sh

# Option 2: Copy from USB
mount /dev/sdX1 /mnt
 cp /mnt/arch-hyprland-install.sh ~/
 cd ~

# Make executable and run
 chmod +x arch-hyprland-install.sh
 ./arch-hyprland-install.sh
```

### 4. Follow Prompts
The script will:
1. Detect your hardware automatically
2. Ask for disk, username, and timezone
3. Show a summary for confirmation
4. Proceed with automated installation (15-45 minutes)

### 5. Post-Installation
```bash
# After the script completes
 umount -R /mnt
 reboot

# Login and enjoy!
# Hyprland starts automatically on login
```

## Default Keybindings

Press `Super + /` in Hyprland to see the full keybind list. Common ones:

| Key | Action |
|-----|--------|
| `Super + Enter` | Open terminal |
| `Super + Space` | App launcher (fuzzel) |
| `Super + Q` | Close window |
| `Super + F` | Fullscreen |
| `Super + /` | Show keybinds |
| `Super + 1-0` | Switch workspace |
| `Super + Shift + 1-0` | Move window to workspace |
| `Super + Click` | Move/resize window |
| `Super + Arrow Keys` | Navigate windows |
| `Print` | Screenshot area |
| `Shift + Print` | Screenshot to file |

## Hardware-Specific Notes

### NVIDIA GPUs
The script will ask if you want proprietary NVIDIA drivers. Choose based on your needs:
- **Yes**: Better performance, but may have Wayland issues
- **No**: Uses nouveau (open source), more stable but slower

If you experience issues with proprietary drivers:
```bash
# Edit hyprland config
 nvim ~/.config/hypr/hyprland.conf

# Add to the top:
 env = WLR_NO_HARDWARE_CURSORS,1
 env = WLR_DRM_NO_ATOMIC,1
```

### Laptops
- **Touchpad**: 3-finger swipe for workspace switching
- **Power Management**: TLP enabled by default
- **Brightness**: Keys work automatically
- **Lid close**: Configured to suspend

### Virtual Machines
Guest agents are installed automatically:
- **VMware**: open-vm-tools
- **VirtualBox**: virtualbox-guest-utils  
- **QEMU/KVM**: qemu-guest-agent, spice-vdagent

## Troubleshooting

### Hyprland doesn't start
```bash
# Check logs
 cat ~/.local/share/hyprland/hyprland.log

# Common fixes for NVIDIA
 export WLR_NO_HARDWARE_CURSORS=1
 Hyprland

# For VMs or stubborn hardware
 export WLR_RENDERER_ALLOW_SOFTWARE=1
 Hyprland
```

### Audio not working
```bash
# Check PipeWire status
 systemctl --user status pipewire wireplumber

# Restart audio
 systemctl --user restart pipewire wireplumber
```

### WiFi not detected
```bash
# Check adapter
 ip link

# If missing firmware
 sudo pacman -S linux-firmware

# Restart NetworkManager
 sudo systemctl restart NetworkManager
```

### Bluetooth not working
```bash
# Check service
 systemctl status bluetooth

# Start if not running
 sudo systemctl enable --now bluetooth

# Check adapter
 bluetoothctl list
```

## Customization

### Changing Theme Colors
The dotfiles use Material Design 3 with automatic color generation:
1. Change wallpaper → colors update automatically
2. Or run: `matugen` to regenerate

### Adding/Removing Packages
Edit the script's `install_packages()` function before running, or install later:
```bash
# Using pacman
 sudo pacman -S package-name

# Using yay (AUR)
 yay -S aur-package
```

### Modifying Keybindings
```bash
 nvim ~/.config/hypr/keybinds.conf

# After editing, reload:
# Press Super + Shift + C (or restart Hyprland)
```

## Post-Install Recommendations

### Essential AUR Packages
```bash
 yay -S brave-bin # Browser
 yay -S visual-studio-code-bin # VS Code
 yay -S slack-desktop # Communication
 yay -S discord # Gaming/Chat
```

### Development Environment
```bash
# Install Node.js
 sudo pacman -S nodejs npm

# Install Python tools
 sudo pacman -S python python-pip uv

# Install Docker
 sudo pacman -S docker docker-compose
 sudo systemctl enable --now docker
 sudo usermod -aG docker $USER
```

### Gaming (Optional)
```bash
 yay -S steam lutris wine-staging
# For NVIDIA:
 yay -S nvidia-utils lib32-nvidia-utils
```

## File Structure

```
/home/username/
├── .config/
│   ├── hypr/          # Hyprland config
│   ├── quickshell/    # Quickshell widgets
│   ├── kitty/         # Terminal config
│   ├── fish/          # Shell config
│   ├── nvim/          # Neovim config
│   └── ...
├── dots-hyprland/     # Dotfiles repository
└── Pictures/
    └── wallpapers/    # Wallpapers (auto-colored)
```

## Updating

### Update System
```bash
 sudo pacman -Syu
```

### Update Dotfiles
```bash
 cd ~/dots-hyprland
 git pull
 ./setup install
```

### Update AUR Packages
```bash
 yay -Sua
```

## Uninstalling

To remove the dotfiles:
```bash
 cd ~/dots-hyprland
 ./setup uninstall
```

To completely remove everything:
```bash
# WARNING: This removes all configs!
 rm -rf ~/.config/hypr ~/.config/quickshell ~/.config/kitty
 rm -rf ~/dots-hyprland
```

## Support

- **end-4/dots-hyprland**: https://github.com/end-4/dots-hyprland
- **Documentation**: https://ii.clsty.link
- **Discord**: https://discord.gg/GtdRBXgMwq

## License

This installer script is provided as-is. The end-4/dots-hyprland dotfiles are licensed under GPL-3.0.

## Credits

- **end-4**: Original dotfiles creator
- **clsty**: Install script improvements
- **Arch Linux**: The best rolling release distro
