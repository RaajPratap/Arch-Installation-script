#!/bin/bash
#
# Arch Linux + Hyprland (end-4/dots-hyprland) Hardware-Aware Installer
# Automated installation with end-4's illogical-impulse dotfiles
#

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Logging functions
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_highlight() { echo -e "${CYAN}$1${NC}"; }

# Configuration
HOSTNAME="archdev"
USERNAME=""
TIMEZONE=""
DISK=""
DOTFILES_REPO="https://github.com/end-4/dots-hyprland.git"

# Hardware detection variables
CPU_VENDOR=""
GPU_VENDOR=""
GPU_DRIVERS=""
HAS_WIFI=false
HAS_BLUETOOTH=false
HAS_ETHERNET=false
IS_LAPTOP=false
IS_VM=false
RAM_GB=0

#######################################
# Hardware Detection
#######################################
detect_hardware() {
    log_info "Detecting hardware..."
    
    # Detect CPU
    if grep -q "Intel" /proc/cpuinfo; then
        CPU_VENDOR="intel"
        log_success "Detected Intel CPU"
    elif grep -q "AMD" /proc/cpuinfo; then
        CPU_VENDOR="amd"
        log_success "Detected AMD CPU"
    fi
    
    # Detect GPU
    if lspci | grep -i "vga\|3d\|display" | grep -qi "nvidia"; then
        GPU_VENDOR="nvidia"
        log_success "Detected NVIDIA GPU"
    elif lspci | grep -i "vga\|3d\|display" | grep -qi "amd\|ati"; then
        GPU_VENDOR="amd"
        log_success "Detected AMD GPU"
    elif lspci | grep -i "vga\|3d\|display" | grep -qi "intel"; then
        GPU_VENDOR="intel"
        log_success "Detected Intel GPU"
    fi
    
    # Check for WiFi
    if ip link | grep -q "wlan\|wlp" || lsusb | grep -qi "wireless\|wifi\|802.11"; then
        HAS_WIFI=true
        log_success "Detected WiFi adapter"
    fi
    
    # Check for Bluetooth
    if lsusb | grep -qi "bluetooth"; then
        HAS_BLUETOOTH=true
        log_success "Detected Bluetooth adapter"
    fi
    
    # Check for Ethernet
    if ip link | grep -q "eth\|enp"; then
        HAS_ETHERNET=true
        log_success "Detected Ethernet adapter"
    fi
    
    # Check if laptop
    if [ -d /sys/class/power_supply/BAT0 ] || [ -d /sys/class/power_supply/BAT1 ]; then
        IS_LAPTOP=true
        log_success "Detected laptop (battery present)"
    fi
    
    # Check if VM
    if systemd-detect-virt &>/dev/null; then
        IS_VM=true
        VM_TYPE=$(systemd-detect-virt)
        log_warn "Detected Virtual Machine: $VM_TYPE"
    fi
    
    # Detect RAM
    RAM_GB=$(free -g | awk '/^Mem:/{print $2}')
    log_success "Detected ${RAM_GB}GB RAM"
    
    log_success "Hardware detection complete"
}

#######################################
# User Input
#######################################
get_user_input() {
    echo ""
    log_highlight "========================================"
    log_highlight "  Arch + end-4/dots-hyprland Installer"
    log_highlight "  Hardware-Aware Automated Setup"
    log_highlight "========================================"
    echo ""
    
    # Show detected hardware
    echo "Detected Hardware:"
    echo "  CPU: ${CPU_VENDOR:-unknown}"
    echo "  GPU: ${GPU_VENDOR:-unknown}"
    echo "  RAM: ${RAM_GB}GB"
    echo "  WiFi: $HAS_WIFI"
    echo "  Bluetooth: $HAS_BLUETOOTH"
    echo "  Laptop: $IS_LAPTOP"
    echo "  Virtual Machine: $IS_VM"
    echo ""
    
    # Get target disk
    echo "Available disks:"
    lsblk -d -o NAME,SIZE,TYPE,MODEL | grep disk
    echo ""
    read -p "Enter target disk (e.g., /dev/nvme0n1 or /dev/sda): " DISK
    
    if [ ! -b "$DISK" ]; then
        log_error "Invalid disk: $DISK"
        exit 1
    fi
    
    # Get username
    read -p "Enter username: " USERNAME
    if [ -z "$USERNAME" ]; then
        log_error "Username cannot be empty"
        exit 1
    fi
    
    # Get timezone
    echo ""
    echo "Finding timezone..."
    read -p "Enter your region (e.g., America, Europe, Asia): " REGION
    read -p "Enter your city (e.g., New_York, London, Tokyo): " CITY
    TIMEZONE="${REGION}/${CITY}"
    
    # Ask about NVIDIA if detected
    if [ "$GPU_VENDOR" = "nvidia" ]; then
        echo ""
        log_warn "NVIDIA GPU detected"
        echo "NVIDIA drivers can be problematic with Wayland/Hyprland."
        read -p "Install proprietary NVIDIA drivers? (yes/no): " INSTALL_NVIDIA
        if [ "$INSTALL_NVIDIA" = "yes" ]; then
            GPU_DRIVERS="proprietary"
        else
            GPU_DRIVERS="nouveau"
        fi
    fi
    
    # Summary
    echo ""
    log_highlight "========================================"
    log_highlight "  Installation Summary"
    log_highlight "========================================"
    echo "Target disk: $DISK"
    echo "Username: $USERNAME"
    echo "Timezone: $TIMEZONE"
    echo "CPU: $CPU_VENDOR"
    echo "GPU: $GPU_VENDOR"
    echo "GPU Driver: ${GPU_DRIVERS:-default}"
    echo "WiFi: $HAS_WIFI"
    echo "Bluetooth: $HAS_BLUETOOTH"
    echo "Laptop: $IS_LAPTOP"
    echo ""
    read -p "Proceed with installation? (yes/no): " CONFIRM
    
    if [ "$CONFIRM" != "yes" ]; then
        log_error "Installation cancelled"
        exit 1
    fi
}

#######################################
# Disk Partitioning
#######################################
partition_disk() {
    log_info "Partitioning disk $DISK..."
    
    # Warning
    echo ""
    log_warn "This will DESTROY all data on $DISK"
    echo "Press Ctrl+C within 5 seconds to cancel..."
    sleep 5
    
    # Check if NVMe
    if [[ "$DISK" == *"nvme"* ]]; then
        EFI_PART="${DISK}p1"
        ROOT_PART="${DISK}p2"
    else
        EFI_PART="${DISK}1"
        ROOT_PART="${DISK}2"
    fi
    
    # Wipe disk
    wipefs -af "$DISK"
    sgdisk -Zo "$DISK"
    
    # Create partitions
    # EFI partition: 1GB (generous for multiple kernels)
    sgdisk -n 0:0:+1GiB -t 0:ef00 -c 0:"EFI" "$DISK"
    # Root partition: remainder
    sgdisk -n 0:0:0 -t 0:8300 -c 0:"ROOT" "$DISK"
    
    # Format partitions
    log_info "Formatting partitions..."
    mkfs.fat -F32 "$EFI_PART"
    mkfs.btrfs -f "$ROOT_PART"
    
    log_success "Disk partitioning complete"
}

#######################################
# BTRFS Setup
#######################################
setup_btrfs() {
    log_info "Setting up BTRFS subvolumes..."
    
    # Mount root
    mount "$ROOT_PART" /mnt
    
    # Create subvolumes
    btrfs subvolume create /mnt/@
    btrfs subvolume create /mnt/@home
    btrfs subvolume create /mnt/@var
    btrfs subvolume create /mnt/@tmp
    btrfs subvolume create /mnt/@snapshots
    
    # Unmount
    umount /mnt
    
    # Mount subvolumes with optimal flags
    mount -o noatime,compress=zstd:3,space_cache=v2,discard=async,subvol=@ "$ROOT_PART" /mnt
    mkdir -p /mnt/{boot,home,var,tmp,.snapshots}
    mount -o noatime,compress=zstd:3,space_cache=v2,discard=async,subvol=@home "$ROOT_PART" /mnt/home
    mount -o noatime,compress=zstd:3,space_cache=v2,discard=async,subvol=@var "$ROOT_PART" /mnt/var
    mount -o noatime,compress=zstd:3,space_cache=v2,discard=async,subvol=@tmp "$ROOT_PART" /mnt/tmp
    mount -o noatime,compress=zstd:3,space_cache=v2,discard=async,subvol=@snapshots "$ROOT_PART" /mnt/.snapshots
    
    # Mount EFI
    mount "$EFI_PART" /mnt/boot
    
    log_success "BTRFS setup complete"
}

#######################################
# Base Installation
#######################################
install_base() {
    log_info "Installing base system..."
    
    # Update mirrorlist (use reflector if available)
    if command -v reflector &> /dev/null; then
        reflector --latest 20 --protocol https --sort rate --save /etc/pacman.d/mirrorlist
    fi
    
    # Base packages
    BASE_PACKAGES="base base-devel linux linux-firmware grub efibootmgr btrfs-progs"
    
    # Additional kernels (for better hardware support)
    BASE_PACKAGES="$BASE_PACKAGES linux-headers"
    
    # CPU microcode
    if [ "$CPU_VENDOR" = "intel" ]; then
        BASE_PACKAGES="$BASE_PACKAGES intel-ucode"
    elif [ "$CPU_VENDOR" = "amd" ]; then
        BASE_PACKAGES="$BASE_PACKAGES amd-ucode"
    fi
    
    # VM guest agents
    if [ "$IS_VM" = true ]; then
        case "$VM_TYPE" in
            vmware)
                BASE_PACKAGES="$BASE_PACKAGES open-vm-tools"
                ;;
            virtualbox)
                BASE_PACKAGES="$BASE_PACKAGES virtualbox-guest-utils"
                ;;
            qemu|kvm)
                BASE_PACKAGES="$BASE_PACKAGES qemu-guest-agent spice-vdagent"
                ;;
        esac
    fi
    
    # Install base
    pacstrap /mnt $BASE_PACKAGES
    
    # Generate fstab
    genfstab -U /mnt >> /mnt/etc/fstab
    
    log_success "Base installation complete"
}

#######################################
# System Configuration
#######################################
configure_system() {
    log_info "Configuring system..."
    
    # Set timezone
    arch-chroot /mnt ln -sf "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
    arch-chroot /mnt hwclock --systohc
    
    # Locale
    echo "en_US.UTF-8 UTF-8" >> /mnt/etc/locale.gen
    arch-chroot /mnt locale-gen
    echo "LANG=en_US.UTF-8" > /mnt/etc/locale.conf
    
    # Hostname
    echo "$HOSTNAME" > /mnt/etc/hostname
    cat > /mnt/etc/hosts <<EOF
127.0.0.1   localhost
::1         localhost
127.0.1.1   $HOSTNAME.localdomain   $HOSTNAME
EOF
    
    # Enable services
    arch-chroot /mnt systemctl enable NetworkManager
    arch-chroot /mnt systemctl enable fstrim.timer
    
    # VM-specific services
    if [ "$IS_VM" = true ]; then
        case "$VM_TYPE" in
            vmware)
                arch-chroot /mnt systemctl enable vmtoolsd
                ;;
            virtualbox)
                arch-chroot /mnt systemctl enable vboxservice
                ;;
            qemu|kvm)
                arch-chroot /mnt systemctl enable qemu-guest-agent
                ;;
        esac
    fi
    
    # Set up pacman hooks for grub
    mkdir -p /mnt/etc/pacman.d/hooks
    cat > /mnt/etc/pacman.d/hooks/95-grub.hook <<'EOF'
[Trigger]
Type = Path
Operation = Install
Operation = Upgrade
Operation = Remove
Target = usr/lib/modules/*/vmlinuz

[Action]
Description = Updating GRUB configuration...
When = PostTransaction
Exec = /usr/bin/grub-mkconfig -o /boot/grub/grub.cfg
EOF
    
    log_success "System configuration complete"
}

#######################################
# Bootloader
#######################################
install_bootloader() {
    log_info "Installing GRUB..."
    
    # Install GRUB
    arch-chroot /mnt grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=GRUB --recheck
    
    # Configure GRUB
    if [ "$GPU_VENDOR" = "nvidia" ] && [ "$GPU_DRIVERS" = "proprietary" ]; then
        # Add NVIDIA DRM modeset for Wayland
        sed -i 's/GRUB_CMDLINE_LINUX_DEFAULT="[^"]*/& nvidia-drm.modeset=1/' /mnt/etc/default/grub
    fi
    
    if [ "$IS_VM" = true ]; then
        # Lower resolution for VMs
        sed -i 's/GRUB_GFXMODE=auto/GRUB_GFXMODE=1024x768x32/' /mnt/etc/default/grub
    fi
    
    # Generate config
    arch-chroot /mnt grub-mkconfig -o /boot/grub/grub.cfg
    
    log_success "GRUB installation complete"
}

#######################################
# User Setup
#######################################
setup_user() {
    log_info "Setting up user $USERNAME..."
    
    # Create user
    arch-chroot /mnt useradd -m -G wheel,audio,video,input,network -s /bin/bash "$USERNAME"
    
    # Set passwords
    echo ""
    log_highlight "Set ROOT password:"
    arch-chroot /mnt passwd
    
    echo ""
    log_highlight "Set password for $USERNAME:"
    arch-chroot /mnt passwd "$USERNAME"
    
    # Enable sudo for wheel
    echo "%wheel ALL=(ALL:ALL) ALL" > /mnt/etc/sudoers.d/wheel
    chmod 440 /mnt/etc/sudoers.d/wheel
    
    # Add sudoers.d file for specific commands without password (optional)
    cat > /mnt/etc/sudoers.d/10-${USERNAME} <<EOF
${USERNAME} ALL=(ALL) NOPASSWD: /usr/bin/pacman -Syu
${USERNAME} ALL=(ALL) NOPASSWD: /usr/bin/systemctl *
EOF
    chmod 440 /mnt/etc/sudoers.d/10-${USERNAME}
    
    log_success "User setup complete"
}

#######################################
# Package Installation - end-4/dots-hyprland dependencies
#######################################
install_packages() {
    log_info "Installing end-4/dots-hyprland dependencies..."
    
    # Core system
    PACKAGES="networkmanager iwd pipewire pipewire-pulse pipewire-jack wireplumber"
    
    # Audio
    PACKAGES="$PACKAGES pavucontrol-qt cava playerctl"
    
    # GPU drivers (hardware-specific)
    case $GPU_VENDOR in
        nvidia)
            if [ "$GPU_DRIVERS" = "proprietary" ]; then
                PACKAGES="$PACKAGES nvidia nvidia-utils nvidia-settings"
                # Add NVIDIA-specific environment variables later
            else
                PACKAGES="$PACKAGES mesa"
            fi
            ;;
        amd)
            PACKAGES="$PACKAGES mesa vulkan-radeon xf86-video-amdgpu"
            ;;
        intel)
            PACKAGES="$PACKAGES mesa vulkan-intel xf86-video-intel"
            ;;
        *)
            PACKAGES="$PACKAGES mesa"
            ;;
    esac
    
    # Hyprland ecosystem
    PACKAGES="$PACKAGES hyprland hyprsunset hypridle hyprlock hyprpicker hyprshot"
    PACKAGES="$PACKAGES wl-clipboard cliphist"
    
    # Terminal and shell
    PACKAGES="$PACKAGES kitty fish foot"
    
    # Development tools
    PACKAGES="$PACKAGES neovim tmux yazi btop git ripgrep fd fzf bat eza lazygit"
    PACKAGES="$PACKAGES jq bc curl wget rsync go-yq"
    
    # Quickshell dependencies
    PACKAGES="$PACKAGES qt6-base qt6-declarative qt6-5compat qt6-avif-image-plugin"
    PACKAGES="$PACKAGES qt6-imageformats qt6-multimedia qt6-positioning"
    PACKAGES="$PACKAGES qt6-quicktimeline qt6-sensors qt6-svg qt6-tools"
    PACKAGES="$PACKAGES qt6-translations qt6-virtualkeyboard qt6-wayland"
    PACKAGES="$PACKAGES kirigami kdialog syntax-highlighting"
    
    # Widgets and tools
    PACKAGES="$PACKAGES fuzzel wlogout imagemagick slurp swappy wf-recorder"
    PACKAGES="$PACKAGES tesseract tesseract-data-eng songrec translate-shell"
    PACKAGES="$PACKAGES libqalculate upower wtype ydotool"
    
    # Fonts
    PACKAGES="$PACKAGES ttf-jetbrains-mono-nerd ttf-material-symbols-variable-git"
    PACKAGES="$PACKAGES ttf-readex-pro ttf-rubik-vf ttf-twemoji otf-space-grotesk"
    
    # Themes
    PACKAGES="$PACKAGES adw-gtk-theme-git breeze breeze-plus darkly-bin"
    
    # KDE integration
    PACKAGES="$PACKAGES bluedevil gnome-keyring plasma-nm polkit-kde-agent"
    PACKAGES="$PACKAGES dolphin systemsettings"
    
    # Portals
    PACKAGES="$PACKAGES xdg-desktop-portal xdg-desktop-portal-kde"
    PACKAGES="$PACKAGES xdg-desktop-portal-gtk xdg-desktop-portal-hyprland"
    
    # Utilities
    PACKAGES="$PACKAGES polkit-gnome xdg-utils xdg-user-dirs starship matugen-bin"
    PACKAGES="$PACKAGES brightnessctl ddcutil geoclue"
    
    # Python environment
    PACKAGES="$PACKAGES uv clang gtk4 libadwaita libsoup3 libportal-gtk4"
    PACKAGES="$PACKAGES gobject-introspection"
    
    # WiFi
    if [ "$HAS_WIFI" = true ]; then
        PACKAGES="$PACKAGES iwd wireless_tools"
    fi
    
    # Bluetooth
    if [ "$HAS_BLUETOOTH" = true ]; then
        PACKAGES="$PACKAGES bluez bluez-utils"
    fi
    
    # Laptop specific
    if [ "$IS_LAPTOP" = true ]; then
        PACKAGES="$PACKAGES tlp acpid"
    fi
    
    # Install essential packages first (without AUR)
    log_info "Installing core packages..."
    arch-chroot /mnt pacman -S --needed --noconfirm $PACKAGES || true
    
    # Install yay for AUR packages
    log_info "Installing yay (AUR helper)..."
    arch-chroot /mnt bash -c "
        cd /tmp
        su - ${USERNAME} -c 'git clone https://aur.archlinux.org/yay-bin.git'
        su - ${USERNAME} -c 'cd /tmp/yay-bin && makepkg -si --noconfirm'
    "
    
    # Install AUR packages
    log_info "Installing AUR packages..."
    AUR_PACKAGES="ttf-material-symbols-variable-git adw-gtk-theme-git breeze-plus"
    AUR_PACKAGES="$AUR_PACKAGES darkly-bin matugen-bin otf-space-grotesk"
    
    for pkg in $AUR_PACKAGES; do
        log_info "Installing $pkg..."
        arch-chroot /mnt su - "$USERNAME" -c "yay -S --needed --noconfirm $pkg" || log_warn "Failed to install $pkg"
    done
    
    log_success "Package installation complete"
}

#######################################
# Hardware-Specific Configuration
#######################################
configure_hardware() {
    log_info "Configuring hardware-specific settings..."
    
    # NVIDIA configuration
    if [ "$GPU_VENDOR" = "nvidia" ] && [ "$GPU_DRIVERS" = "proprietary" ]; then
        log_info "Configuring NVIDIA drivers..."
        
        # Enable DRM KMS
        mkdir -p /mnt/etc/modprobe.d
        echo "options nvidia-drm modeset=1" > /mnt/etc/modprobe.d/nvidia.conf
        
        # Add to mkinitcpio
        arch-chroot /mnt sed -i 's/MODULES=()/MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)/' /etc/mkinitcpio.conf
        arch-chroot /mnt mkinitcpio -P
        
        # Environment variables for Wayland
        mkdir -p /mnt/etc/environment
        cat >> /mnt/etc/environment <<'EOF'
LIBVA_DRIVER_NAME=nvidia
__GLX_VENDOR_LIBRARY_NAME=nvidia
EOF
    fi
    
    # Laptop power management
    if [ "$IS_LAPTOP" = true ]; then
        log_info "Configuring laptop power management..."
        
        # Enable TLP
        arch-chroot /mnt systemctl enable tlp
        
        # Enable auto-cpufreq if available
        arch-chroot /mnt pacman -S --needed --noconfirm auto-cpufreq 2>/dev/null || true
        if arch-chroot /mnt which auto-cpufreq &>/dev/null; then
            arch-chroot /mnt systemctl enable auto-cpufreq
        fi
        
        # Laptop-specific Hyprland settings
        mkdir -p /mnt/home/$USERNAME/.config/hypr
        cat >> /mnt/home/$USERNAME/.config/hypr/hyprland.conf <<EOF

# Laptop-specific settings
# Touchpad gestures
gestures {
    workspace_swipe = true
    workspace_swipe_fingers = 3
}

# Dim screen on battery
 decoration {
    dim_inactive = true
    dim_strength = 0.1
 }
EOF
    fi
    
    # Bluetooth
    if [ "$HAS_BLUETOOTH" = true ]; then
        arch-chroot /mnt systemctl enable bluetooth
    fi
    
    # High memory systems - enable zram
    if [ "$RAM_GB" -lt 8 ]; then
        log_info "Low RAM detected (${RAM_GB}GB), installing zram..."
        arch-chroot /mnt pacman -S --needed --noconfirm zram-generator
        cat > /mnt/etc/systemd/zram-generator.conf <<EOF
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
EOF
        arch-chroot /mnt systemctl daemon-reload
        arch-chroot /mnt systemctl start /dev/zram0 2>/dev/null || true
    fi
    
    # SSD optimizations
    if lsblk -d -o NAME,ROTA | grep -q "0"; then
        log_info "SSD detected, enabling optimizations..."
        systemctl enable fstrim.timer --root=/mnt
    fi
    
    log_success "Hardware configuration complete"
}

#######################################
# Dotfiles Installation - end-4/dots-hyprland
#######################################
install_dotfiles() {
    log_info "Installing end-4/dots-hyprland..."
    
    USER_HOME="/mnt/home/$USERNAME"
    
    # Clone the repository as user
    log_info "Cloning dots-hyprland repository..."
    arch-chroot /mnt su - "$USERNAME" -c "
        cd /home/$USERNAME
        git clone $DOTFILES_REPO
        cd dots-hyprland
    "
    
    # Run the installer
    log_info "Running dots-hyprland installer..."
    log_warn "This may take 10-30 minutes depending on your hardware..."
    
    # Run installation in chroot as the user
    arch-chroot /mnt su - "$USERNAME" -c "
        cd /home/$USERNAME/dots-hyprland
        ./setup install --skip-greeting 2>&1 | tee /tmp/dots-install.log
    " || {
        log_error "Installation failed! Check /tmp/dots-install.log"
        log_info "You can manually retry by running: cd ~/dots-hyprland && ./setup install"
        return 1
    }
    
    log_success "Dotfiles installation complete"
}

#######################################
# Post-Installation
#######################################
post_install() {
    log_info "Running post-installation tasks..."
    
    # Set fish as default shell if desired
    # arch-chroot /mnt chsh -s /usr/bin/fish "$USERNAME"
    
    # Ensure proper ownership
    arch-chroot /mnt chown -R "$USERNAME:$USERNAME" "/home/$USERNAME"
    
    # Create welcome message
    cat > /mnt/etc/motd <<EOF

╔══════════════════════════════════════════════════════════╗
║                                                          ║
║   Welcome to Arch Linux + end-4/dots-hyprland!          ║
║                                                          ║
║   Default keybinds:                                      ║
║   • Super + /         = Show keybind list               ║
║   • Super + Enter     = Terminal                        ║
║   • Super + Space     = App launcher                    ║
║   • Super + Q         = Close window                    ║
║   • Super + 1-0       = Switch workspace                ║
║                                                          ║
╚══════════════════════════════════════════════════════════╝

EOF
    
    log_success "Post-installation complete"
}

#######################################
# Main
#######################################
main() {
    log_highlight ""
    log_highlight "========================================"
    log_highlight "  Arch + end-4/dots-hyprland Installer"
    log_highlight "  Hardware-Aware Automated Setup"
    log_highlight "========================================"
    log_highlight ""
    
    # Check if running as root
    if [ "$EUID" -ne 0 ]; then
        log_error "Please run as root"
        exit 1
    fi
    
    # Check if in live environment
    if [ ! -f /etc/arch-release ]; then
        log_error "This script must be run from Arch Linux live ISO"
        exit 1
    fi
    
    # Check internet connection
    if ! ping -c 1 archlinux.org &>/dev/null; then
        log_error "No internet connection. Please connect to the internet first."
        exit 1
    fi
    
    # Detect hardware first
    detect_hardware
    
    # Get user input
    get_user_input
    
    # Installation steps
    log_info "Starting installation..."
    
    partition_disk
    setup_btrfs
    install_base
    configure_system
    install_bootloader
    setup_user
    install_packages
    configure_hardware
    install_dotfiles
    post_install
    
    echo ""
    log_highlight "========================================"
    log_success "Installation complete!"
    log_highlight "========================================"
    echo ""
    echo "Next steps:"
    echo "1. Unmount: umount -R /mnt"
    echo "2. Reboot: reboot"
    echo "3. Login as $USERNAME"
    echo "4. Hyprland will start automatically"
    echo ""
    echo "Post-login:"
    echo "- Press Super + / to see all keybindings"
    echo "- Run 'yazi' for file manager"
    echo "- Check ~/.config/hypr/ for configuration"
    echo ""
    log_warn "If Hyprland doesn't start, check:"
    echo "  - GPU drivers (especially NVIDIA)"
    echo "  - Logs: cat ~/.local/share/hyprland/hyprland.log"
    echo ""
}

main "$@"
