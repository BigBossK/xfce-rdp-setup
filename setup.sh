#!/bin/bash
# ============================================================
#  Linux 完整 Xfce 桌面 + xrdp + 中文 + 拼音 安装脚本
#  支持：Debian / Ubuntu / Fedora / RHEL / AlmaLinux /
#        Rocky Linux / openSUSE / Arch / Manjaro
#  用法: sudo bash setup.sh
# ============================================================

set -e

# ── 颜色输出 ────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BLUE='\033[0;34m'; BOLD='\033[1m'; NC='\033[0m'
info()    { echo -e "${CYAN}[INFO]${NC}  $1"; }
success() { echo -e "${GREEN}[OK]${NC}    $1"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $1"; }
error()   { echo -e "${RED}[ERR]${NC}   $1"; exit 1; }
step()    { echo -e "\n${BOLD}${BLUE}━━━ $1 ━━━${NC}"; }
divider() { echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"; }

# ── 必须以 root 运行 ─────────────────────────────────────────
[[ $EUID -ne 0 ]] && error "请用 sudo 或 root 运行此脚本"

# ════════════════════════════════════════════════════════════
# 系统检测
# ════════════════════════════════════════════════════════════
detect_os() {
    [ -f /etc/os-release ] || error "无法识别操作系统，缺少 /etc/os-release"
    . /etc/os-release
    OS_ID="${ID:-unknown}"
    OS_LIKE="${ID_LIKE:-}"
    OS_NAME="${PRETTY_NAME:-$ID}"
    OS_VER="${VERSION_ID:-}"

    if command -v apt &>/dev/null; then
        PKG_FAMILY="debian"
    elif command -v dnf &>/dev/null; then
        PKG_FAMILY="rhel"
    elif command -v zypper &>/dev/null; then
        PKG_FAMILY="opensuse"
    elif command -v pacman &>/dev/null; then
        PKG_FAMILY="arch"
    else
        error "不支持的包管理器，支持：apt / dnf / zypper / pacman"
    fi

    success "检测到系统: $OS_NAME  (家族: $PKG_FAMILY)"
}

# ════════════════════════════════════════════════════════════
# 包管理器封装
# ════════════════════════════════════════════════════════════
pkg_update() {
    case $PKG_FAMILY in
        debian)  apt update -y && apt upgrade -y ;;
        rhel)    dnf update -y ;;
        opensuse) zypper refresh && zypper update -y ;;
        arch)    pacman -Syu --noconfirm ;;
    esac
}

pkg_install() {
    case $PKG_FAMILY in
        debian)  apt install -y "$@" ;;
        rhel)    dnf install -y "$@" ;;
        opensuse) zypper install -y "$@" ;;
        arch)    pacman -S --noconfirm --needed "$@" ;;
    esac
}

# ── RHEL：启用 EPEL ──────────────────────────────────────────
setup_epel() {
    if [[ "$PKG_FAMILY" == "rhel" ]]; then
        info "启用 EPEL 仓库..."
        if ! rpm -q epel-release &>/dev/null; then
            case "$OS_ID" in
                fedora) info "Fedora 无需 EPEL" ;;
                rhel)
                    dnf install -y "https://dl.fedoraproject.org/pub/epel/epel-release-latest-${OS_VER%%.*}.noarch.rpm" || \
                    dnf install -y epel-release
                    # RHEL 还需启用 CRB
                    subscription-manager repos \
                        --enable "codeready-linux-builder-rhel-${OS_VER%%.*}-$(uname -m)-rpms" 2>/dev/null || \
                    dnf config-manager --set-enabled crb 2>/dev/null || true
                    ;;
                *)
                    dnf install -y epel-release || true
                    ;;
            esac
        fi
        success "EPEL 已启用"
    fi
}

# ── Arch：安装 AUR 助手（yay） ───────────────────────────────
setup_aur() {
    if [[ "$PKG_FAMILY" == "arch" ]]; then
        if ! command -v yay &>/dev/null && ! command -v paru &>/dev/null; then
            info "安装 AUR 助手 yay..."
            pkg_install git base-devel
            local BUILD_USER=""
            # AUR 不能以 root 构建，找一个普通用户
            if [[ -n "$SUDO_USER" ]]; then
                BUILD_USER="$SUDO_USER"
            elif id nobody &>/dev/null; then
                BUILD_USER="nobody"
            else
                warn "无法找到非 root 用户构建 AUR 包，xrdp 需手动安装"
                AUR_AVAILABLE=false
                return
            fi
            local TMP_DIR
            TMP_DIR=$(mktemp -d)
            git clone https://aur.archlinux.org/yay.git "$TMP_DIR/yay"
            chown -R "$BUILD_USER:$BUILD_USER" "$TMP_DIR"
            sudo -u "$BUILD_USER" bash -c "cd '$TMP_DIR/yay' && makepkg -si --noconfirm"
            rm -rf "$TMP_DIR"
            success "yay 安装完成"
        fi
        AUR_AVAILABLE=true
    fi
}

aur_install() {
    if [[ "$AUR_AVAILABLE" == "true" ]]; then
        local AUR_USER="${SUDO_USER:-$(logname 2>/dev/null)}"
        sudo -u "$AUR_USER" yay -S --noconfirm --needed "$@"
    else
        warn "AUR 不可用，跳过: $*"
    fi
}

# ════════════════════════════════════════════════════════════
# 中文 Locale 配置
# ════════════════════════════════════════════════════════════
setup_locale() {
    info "配置中文 locale..."
    case $PKG_FAMILY in
        debian)
            pkg_install locales
            sed -i 's/# zh_CN.UTF-8 UTF-8/zh_CN.UTF-8 UTF-8/' /etc/locale.gen
            locale-gen
            update-locale LANG=zh_CN.UTF-8 LANGUAGE=zh_CN:zh LC_ALL=zh_CN.UTF-8
            ;;
        rhel)
            # Fedora/RHEL 通过 langpack 安装 locale
            if [[ "$OS_ID" == "fedora" ]]; then
                pkg_install langpacks-zh_CN glibc-langpack-zh
            else
                pkg_install glibc-langpack-zh
            fi
            localectl set-locale LANG=zh_CN.UTF-8
            ;;
        opensuse)
            # openSUSE locale 已预装，直接设置
            localectl set-locale LANG=zh_CN.UTF-8
            ;;
        arch)
            sed -i 's/#zh_CN.UTF-8 UTF-8/zh_CN.UTF-8 UTF-8/' /etc/locale.gen
            locale-gen
            localectl set-locale LANG=zh_CN.UTF-8
            ;;
    esac
    success "中文 locale 配置完成"
}

# ════════════════════════════════════════════════════════════
# 中文字体
# ════════════════════════════════════════════════════════════
install_fonts() {
    info "安装中文字体..."
    case $PKG_FAMILY in
        debian)
            pkg_install \
                fonts-noto-cjk \
                fonts-noto-cjk-extra \
                fonts-wqy-zenhei \
                fonts-wqy-microhei
            ;;
        rhel)
            pkg_install \
                google-noto-sans-cjk-fonts \
                google-noto-serif-cjk-fonts \
                wqy-zenhei-fonts \
                wqy-microhei-fonts
            ;;
        opensuse)
            pkg_install \
                google-noto-sans-cjk-fonts \
                google-noto-serif-cjk-fonts \
                wqy-zenhei \
                wqy-microhei
            ;;
        arch)
            pkg_install \
                noto-fonts-cjk \
                wqy-zenhei \
                wqy-microhei
            ;;
    esac
    success "中文字体安装完成"
}

# ════════════════════════════════════════════════════════════
# 完整 Xfce 桌面
# ════════════════════════════════════════════════════════════
install_desktop() {
    info "安装完整 Xfce 桌面环境..."
    case $PKG_FAMILY in
        debian)
            pkg_install \
                xorg \
                xfce4 xfce4-goodies \
                xfce4-terminal xfce4-power-manager xfce4-screensaver \
                xfce4-notifyd xfce4-taskmanager \
                xfce4-clipman-plugin xfce4-whiskermenu-plugin \
                dbus-x11 \
                thunar thunar-archive-plugin thunar-media-tags-plugin \
                file-roller gvfs gvfs-backends \
                mousepad ristretto evince engrampa \
                firefox-esr \
                network-manager network-manager-gnome \
                pulseaudio pavucontrol \
                lightdm lightdm-gtk-greeter lightdm-gtk-greeter-settings \
                at-spi2-core gnome-themes-extra \
                adwaita-icon-theme papirus-icon-theme
            ;;
        rhel)
            # 通过 Xfce 组安装核心
            dnf groupinstall -y "Xfce" 2>/dev/null || true
            pkg_install \
                xorg-x11-server-Xorg xorg-x11-xinit \
                xfce4-terminal xfce4-power-manager xfce4-screensaver \
                xfce4-notifyd xfce4-taskmanager \
                xfce4-clipman-plugin xfce4-whiskermenu-plugin \
                dbus-x11 \
                thunar thunar-archive-plugin \
                file-roller gvfs gvfs-fuse \
                mousepad ristretto evince \
                firefox \
                NetworkManager NetworkManager-gnome \
                pulseaudio pavucontrol \
                lightdm lightdm-gtk \
                adwaita-icon-theme papirus-icon-theme
            ;;
        opensuse)
            # 通过模式安装 Xfce
            zypper install -y -t pattern xfce 2>/dev/null || true
            pkg_install \
                xorg-x11-server \
                xfce4-terminal xfce4-power-manager xfce4-screensaver \
                xfce4-notifyd xfce4-taskmanager \
                xfce4-clipman-plugin xfce4-whiskermenu-plugin \
                thunar thunar-plugin-archive \
                file-roller gvfs \
                mousepad ristretto evince \
                MozillaFirefox \
                NetworkManager NetworkManager-gnome \
                pulseaudio pavucontrol \
                lightdm lightdm-gtk-greeter \
                adwaita-icon-theme papirus-icon-theme
            ;;
        arch)
            pkg_install \
                xorg-server xorg-xinit \
                xfce4 xfce4-goodies \
                xfce4-terminal xfce4-power-manager xfce4-screensaver \
                xfce4-notifyd xfce4-taskmanager \
                xfce4-clipman xfce4-whiskermenu-plugin \
                thunar thunar-archive-plugin \
                file-roller gvfs \
                mousepad ristretto evince \
                firefox \
                networkmanager network-manager-applet \
                pulseaudio pavucontrol \
                lightdm lightdm-gtk-greeter \
                adwaita-icon-theme papirus-icon-theme
            ;;
    esac
    success "Xfce 桌面安装完成"
}

# ════════════════════════════════════════════════════════════
# fcitx5 拼音输入法
# ════════════════════════════════════════════════════════════
install_ime() {
    info "安装 fcitx5 拼音输入法..."
    case $PKG_FAMILY in
        debian)
            pkg_install \
                fcitx5 fcitx5-chinese-addons \
                fcitx5-frontend-gtk3 fcitx5-frontend-gtk4 \
                fcitx5-frontend-qt5 fcitx5-config-qt \
                im-config
            im-config -n fcitx5
            ;;
        rhel)
            pkg_install \
                fcitx5 fcitx5-chinese-addons \
                fcitx5-gtk fcitx5-qt \
                fcitx5-configtool
            ;;
        opensuse)
            pkg_install \
                fcitx5 fcitx5-chinese-addons \
                fcitx5-gtk3 fcitx5-gtk4 \
                fcitx5-qt5 fcitx5-configtool
            ;;
        arch)
            pkg_install \
                fcitx5 fcitx5-chinese-addons \
                fcitx5-gtk3 fcitx5-qt5 \
                fcitx5-configtool
            ;;
    esac

    # /etc/environment：最底层环境变量，所有会话和应用均可读取（关键修复）
    cat > /etc/environment << 'EOF'
LANG=zh_CN.UTF-8
LC_ALL=zh_CN.UTF-8
GTK_IM_MODULE=fcitx5
QT_IM_MODULE=fcitx5
XMODIFIERS=@im=fcitx5
EOF

    # /etc/profile.d/fcitx5.sh：Shell 登录额外保障
    cat > /etc/profile.d/fcitx5.sh << 'EOF'
export GTK_IM_MODULE=fcitx5
export QT_IM_MODULE=fcitx5
export XMODIFIERS=@im=fcitx5
EOF
    chmod +x /etc/profile.d/fcitx5.sh

    success "fcitx5 安装完成"
}

# ════════════════════════════════════════════════════════════
# xrdp 安装配置
# ════════════════════════════════════════════════════════════
install_xrdp() {
    info "安装 xrdp..."
    case $PKG_FAMILY in
        debian|rhel|opensuse)
            pkg_install xrdp
            ;;
        arch)
            if [[ "$AUR_AVAILABLE" == "true" ]]; then
                aur_install xrdp
            else
                error "Arch 系统需要 AUR 安装 xrdp，请手动安装后重新运行"
            fi
            ;;
    esac

    # 修改端口
    sed -i "s/^port=.*/port=$RDP_PORT/" /etc/xrdp/xrdp.ini

    # xrdp 会话启动脚本：加载环境变量后执行 .xsession
    cat > /etc/xrdp/startwm.sh << 'EOF'
#!/bin/sh
. /etc/environment
export LANG LC_ALL GTK_IM_MODULE QT_IM_MODULE XMODIFIERS
if [ -x "$HOME/.xsession" ]; then
    exec "$HOME/.xsession"
fi
exec startxfce4
EOF
    chmod +x /etc/xrdp/startwm.sh

    usermod -aG ssl-cert xrdp 2>/dev/null || true

    success "xrdp 配置完成（端口: $RDP_PORT）"
}

# ════════════════════════════════════════════════════════════
# 为指定用户配置 fcitx5 + .xsession
# 使用 printf 写入，避免 heredoc 在函数内缩进错位
# ════════════════════════════════════════════════════════════
configure_user_ime() {
    local UHOME="$1"
    local UNAME="$2"

    mkdir -p "$UHOME/.config/fcitx5"
    # 修复：确保 profile 是文件而非目录
    [ -d "$UHOME/.config/fcitx5/profile" ] && rm -rf "$UHOME/.config/fcitx5/profile"

    # fcitx5 输入法分组（拼音为默认）
    printf '%s\n' \
        '[Groups/0]' \
        'Name=默认' \
        'Default Layout=us' \
        'DefaultIM=pinyin' \
        '' \
        '[Groups/0/Items/0]' \
        'Name=pinyin' \
        'Layout=' \
        '' \
        '[Groups/0/Items/1]' \
        'Name=keyboard-us' \
        'Layout=' \
        '' \
        '[GroupOrder]' \
        '0=默认' \
        > "$UHOME/.config/fcitx5/profile"

    # fcitx5 快捷键与行为配置
    printf '%s\n' \
        '[Hotkey]' \
        'TriggerKeys=Control+space' \
        'EnumerateWithTriggerKeys=True' \
        'EnumerateSkipFirst=False' \
        '' \
        '[Behavior]' \
        'ActiveByDefault=True' \
        > "$UHOME/.config/fcitx5/config"

    # .xsession：xrdp 登录入口，加载环境变量后启动 fcitx5 和桌面
    printf '%s\n' \
        '#!/bin/bash' \
        '. /etc/environment' \
        'export LANG LC_ALL GTK_IM_MODULE QT_IM_MODULE XMODIFIERS' \
        '/usr/bin/fcitx5 -d' \
        'sleep 1' \
        'exec startxfce4' \
        > "$UHOME/.xsession"
    chmod +x "$UHOME/.xsession"

    # .profile 追加（避免重复写入）
    if ! grep -q 'fcitx5' "$UHOME/.profile" 2>/dev/null; then
        printf '\n%s\n%s\n%s\n%s\n' \
            '# fcitx5 输入法' \
            'export GTK_IM_MODULE=fcitx5' \
            'export QT_IM_MODULE=fcitx5' \
            'export XMODIFIERS=@im=fcitx5' \
            >> "$UHOME/.profile"
    fi

    # 修正文件归属
    if [[ "$UNAME" != "root" ]]; then
        chown -R "$UNAME:$UNAME" \
            "$UHOME/.config/fcitx5" \
            "$UHOME/.xsession" 2>/dev/null || true
    fi

    success "用户 $UNAME 的输入法配置完成"
}

# ════════════════════════════════════════════════════════════
# 交互式配置
# ════════════════════════════════════════════════════════════
clear
divider
echo -e "${BOLD}   Linux Xfce 桌面环境自动安装脚本${NC}"
echo -e "   支持: Debian / Ubuntu / Fedora / RHEL / AlmaLinux / Rocky / openSUSE / Arch / Manjaro"
divider
echo ""

# 先检测系统
detect_os
echo ""

# ── RDP 端口 ─────────────────────────────────────────────────
echo -e "${BOLD}【配置 1/2】RDP 端口设置${NC}"
echo -e "  默认端口: ${YELLOW}3389${NC}（直接回车使用默认值）"
read -rp "  请输入 RDP 端口号: " INPUT_PORT
if [[ -z "$INPUT_PORT" ]]; then
    RDP_PORT=3389
elif [[ "$INPUT_PORT" =~ ^[0-9]+$ ]] && (( INPUT_PORT >= 1 && INPUT_PORT <= 65535 )); then
    RDP_PORT=$INPUT_PORT
else
    warn "端口号无效，使用默认端口 3389"
    RDP_PORT=3389
fi
success "RDP 端口设置为: $RDP_PORT"
echo ""

# ── 添加 RDP 用户 ─────────────────────────────────────────────
echo -e "${BOLD}【配置 2/2】添加 RDP 登录用户${NC}"
echo -e "  是否创建新用户用于 RDP 登录？(y/N，默认不创建)"
read -rp "  请输入选择: " ADD_USER_CHOICE
ADD_USER_CHOICE=${ADD_USER_CHOICE:-n}

NEW_USERS=()
if [[ "$ADD_USER_CHOICE" =~ ^[Yy]$ ]]; then
    while true; do
        echo ""
        read -rp "  请输入用户名（直接回车结束添加）: " NEW_USERNAME
        [[ -z "$NEW_USERNAME" ]] && break

        if id "$NEW_USERNAME" &>/dev/null; then
            warn "用户 '$NEW_USERNAME' 已存在，跳过创建"
            NEW_USERS+=("$NEW_USERNAME:")
        else
            read -rsp "  请输入密码: " NEW_PASSWORD
            echo ""
            read -rsp "  确认密码: " NEW_PASSWORD_CONFIRM
            echo ""
            if [[ "$NEW_PASSWORD" != "$NEW_PASSWORD_CONFIRM" ]]; then
                warn "两次密码不一致，跳过用户 '$NEW_USERNAME'"
                continue
            fi
            if [[ ${#NEW_PASSWORD} -lt 4 ]]; then
                warn "密码太短（至少4位），跳过用户 '$NEW_USERNAME'"
                continue
            fi
            NEW_USERS+=("$NEW_USERNAME:$NEW_PASSWORD")
            success "用户 '$NEW_USERNAME' 已加入待创建列表"
        fi

        read -rp "  继续添加用户？(y/N): " CONTINUE_ADD
        [[ ! "$CONTINUE_ADD" =~ ^[Yy]$ ]] && break
    done
fi

# ── 确认配置 ─────────────────────────────────────────────────
echo ""
divider
echo -e "${BOLD}  安装配置确认${NC}"
divider
echo -e "  系统        : ${YELLOW}$OS_NAME${NC}"
echo -e "  包管理器    : ${YELLOW}$PKG_FAMILY${NC}"
echo -e "  RDP 端口    : ${YELLOW}$RDP_PORT${NC}"
if [[ ${#NEW_USERS[@]} -gt 0 ]]; then
    echo -e "  创建用户    : ${YELLOW}${NEW_USERS[*]%%:*}${NC}"
else
    echo -e "  创建用户    : ${YELLOW}不创建新用户${NC}"
fi
divider
echo ""
read -rp "  确认以上配置并开始安装？(Y/n): " CONFIRM
CONFIRM=${CONFIRM:-y}
[[ ! "$CONFIRM" =~ ^[Yy]$ ]] && { echo "已取消安装。"; exit 0; }
echo ""
info "开始安装，请耐心等待..."

# ════════════════════════════════════════════════════════════
# 主安装流程
# ════════════════════════════════════════════════════════════

step "1/9  系统更新"
pkg_update
success "系统更新完成"

step "2/9  EPEL / AUR 准备"
AUR_AVAILABLE=false
setup_epel
[[ "$PKG_FAMILY" == "arch" ]] && setup_aur

step "3/9  中文语言配置"
setup_locale

step "4/9  中文字体"
install_fonts

step "5/9  完整 Xfce 桌面环境"
install_desktop

step "6/9  fcitx5 拼音输入法"
install_ime

step "7/9  为 root 配置输入法"
configure_user_ime "/root" "root"

step "8/9  创建 RDP 用户"
if [[ ${#NEW_USERS[@]} -gt 0 ]]; then
    for ENTRY in "${NEW_USERS[@]}"; do
        UNAME="${ENTRY%%:*}"
        UPASS="${ENTRY#*:}"

        if ! id "$UNAME" &>/dev/null; then
            useradd -m -s /bin/bash "$UNAME"
            [[ -n "$UPASS" ]] && echo "$UNAME:$UPASS" | chpasswd
            usermod -aG sudo,wheel "$UNAME" 2>/dev/null || \
                usermod -aG sudo "$UNAME" 2>/dev/null || \
                usermod -aG wheel "$UNAME" 2>/dev/null || true
            success "用户 '$UNAME' 创建成功"
        else
            info "用户 '$UNAME' 已存在，跳过创建"
        fi

        configure_user_ime "/home/$UNAME" "$UNAME"
    done
else
    info "跳过用户创建"
fi

# 骨架目录（新建用户自动继承 .xsession）
printf '%s\n' \
    '#!/bin/bash' \
    '. /etc/environment' \
    'export LANG LC_ALL GTK_IM_MODULE QT_IM_MODULE XMODIFIERS' \
    '/usr/bin/fcitx5 -d' \
    'sleep 1' \
    'exec startxfce4' \
    > /etc/skel/.xsession
chmod +x /etc/skel/.xsession

step "9/9  xrdp + 服务启动"
install_xrdp

# 防火墙
if command -v ufw &>/dev/null && ufw status | grep -q "Status: active"; then
    ufw allow "$RDP_PORT/tcp" && ufw reload
    success "ufw 已放行端口 $RDP_PORT"
elif command -v firewall-cmd &>/dev/null && systemctl is-active firewalld &>/dev/null; then
    firewall-cmd --permanent --add-port="$RDP_PORT/tcp"
    firewall-cmd --reload
    success "firewalld 已放行端口 $RDP_PORT"
else
    warn "未检测到活动的防火墙，如有需要请手动放行端口 $RDP_PORT"
fi

# 启动服务
systemctl enable --now lightdm  2>/dev/null || true
systemctl enable --now xrdp
systemctl enable --now NetworkManager 2>/dev/null || \
    systemctl enable --now network-manager 2>/dev/null || true
systemctl restart xrdp
success "全部服务已启动"

# ════════════════════════════════════════════════════════════
# 安装完成摘要
# ════════════════════════════════════════════════════════════
echo ""
divider
echo -e "${BOLD}${GREEN}   安装完成！${NC}"
divider
echo -e "  系统        : ${YELLOW}$OS_NAME${NC}"
echo -e "  RDP 端口    : ${YELLOW}$RDP_PORT${NC}"
echo -e "  xrdp 状态   : ${YELLOW}$(systemctl is-active xrdp)${NC}"
echo -e "  监听端口    : ${YELLOW}$(ss -tlnp | grep ":$RDP_PORT" | awk '{print $4}' | head -1)${NC}"
echo -e "  系统语言    : ${YELLOW}zh_CN.UTF-8${NC}"
echo -e "  输入法      : ${YELLOW}fcitx5 拼音${NC}"
echo ""
echo -e "${BOLD}  连接方式（Windows 远程桌面 / Remmina）:${NC}"
echo -e "  地址        : ${CYAN}$(hostname -I | awk '{print $1}'):$RDP_PORT${NC}"
if [[ ${#NEW_USERS[@]} -gt 0 ]]; then
    echo -e "  可用账号    :"
    for ENTRY in "${NEW_USERS[@]}"; do
        echo -e "              ${CYAN}${ENTRY%%:*}${NC}"
    done
fi
echo ""
echo -e "${YELLOW}  使用提示:${NC}"
echo -e "  · 输入法切换  : ${CYAN}Ctrl+Space${NC}"
echo -e "  · 输入法配置  : ${CYAN}fcitx5-config-qt${NC}（在 RDP 桌面终端运行）"
echo -e "  · 建议重启后再连接以确保所有配置完全生效"
divider
echo ""
read -rp "  是否立即重启？(Y/n): " DO_REBOOT
DO_REBOOT=${DO_REBOOT:-y}
if [[ "$DO_REBOOT" =~ ^[Yy]$ ]]; then
    info "系统将在 3 秒后重启..."
    sleep 3
    reboot
else
    warn "请记得手动重启: sudo reboot"
fi
