# Linux Xfce RDP 一键安装脚本

在主流 Linux 发行版上一键安装完整 Xfce 桌面环境，并配置 xrdp 远程访问、中文语言和拼音输入法。

## 支持的发行版

| 发行版 | 包管理器 | 版本 |
|--------|----------|------|
| Debian | apt | 11 / 12 / 13 |
| Ubuntu | apt | 20.04 / 22.04 / 24.04 |
| Fedora | dnf | 38 / 39 / 40+ |
| RHEL | dnf + EPEL | 8 / 9 |
| AlmaLinux | dnf + EPEL | 8 / 9 |
| Rocky Linux | dnf + EPEL | 8 / 9 |
| openSUSE | zypper | Leap / Tumbleweed |
| Arch Linux | pacman + AUR | Rolling |
| Manjaro | pacman + AUR | Latest |

## 功能特性

- ✅ 自动识别发行版，适配对应包管理器
- ✅ 完整 Xfce 桌面环境（含浏览器、文件管理、图片查看、PDF 阅读器等）
- ✅ xrdp 远程桌面（支持 Windows 远程桌面 / Remmina）
- ✅ 交互式自定义 RDP 端口（默认 3389）
- ✅ 中文语言环境（zh_CN.UTF-8）+ 中文字体
- ✅ fcitx5 拼音输入法（所有应用均可使用，已修复 xrdp 会话下输入法不生效问题）
- ✅ 可选添加多个 RDP 用户
- ✅ 自动配置防火墙（ufw / firewalld）

## 快速开始

```bash
# 下载脚本
wget https://raw.githubusercontent.com/BigBossK/xfce-rdp-setup/main/setup.sh

# 运行（需要 root 权限）
sudo bash setup.sh
```

或一行命令：

```bash
wget -qO- https://raw.githubusercontent.com/BigBossK/xfce-rdp-setup/main/setup.sh | sudo bash
```

## 安装过程

脚本启动后自动检测系统，然后进入交互向导：

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
   Linux Xfce 桌面环境自动安装脚本
   支持: Debian / Ubuntu / Fedora / RHEL / AlmaLinux / Rocky / openSUSE / Arch / Manjaro
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

[OK]    检测到系统: Debian GNU/Linux 13 (trixie)  (家族: debian)

【配置 1/2】RDP 端口设置
  默认端口: 3389（直接回车使用默认值）
  请输入 RDP 端口号:

【配置 2/2】添加 RDP 登录用户
  是否创建新用户用于 RDP 登录？(y/N，默认不创建)
```

### 安装步骤

| 步骤 | 内容 |
|------|------|
| 1/9 | 系统更新 |
| 2/9 | EPEL / AUR 准备（按发行版自动处理）|
| 3/9 | 中文语言配置 |
| 4/9 | 中文字体 |
| 5/9 | 完整 Xfce 桌面环境 |
| 6/9 | fcitx5 拼音输入法 |
| 7/9 | 为 root 配置输入法 |
| 8/9 | 创建 RDP 用户（可选）|
| 9/9 | xrdp 配置 + 服务启动 |

## 安装的软件包

### 桌面环境
- `xfce4` + `xfce4-goodies` - Xfce 核心及插件
- `xfce4-terminal` - 终端模拟器
- `xfce4-power-manager` - 电源管理
- `xfce4-taskmanager` - 任务管理器
- `xfce4-whiskermenu-plugin` - 应用菜单
- `lightdm` + greeter - 登录管理器

### 应用软件
- 浏览器（Debian/Ubuntu: `firefox-esr`，其他: `firefox`）
- `thunar` - 文件管理器
- `mousepad` - 文本编辑器
- `ristretto` - 图片查看器
- `evince` - PDF 阅读器
- `file-roller` / `engrampa` - 压缩包管理

### 系统支持
- `NetworkManager` + `nm-applet` - 网络管理
- `pulseaudio` + `pavucontrol` - 音频支持
- `gvfs` - 虚拟文件系统

### 输入法
- `fcitx5` + `fcitx5-chinese-addons` - 输入法框架 + 中文支持
- `fcitx5-config-qt` / `fcitx5-configtool` - 图形配置工具

## 连接方式

安装完成后使用以下信息连接：

**Windows 远程桌面（mstsc）：**
```
计算机: 服务器IP:3389
用户名: Linux用户名
密码:   Linux用户密码
```

**Linux Remmina：**
- 协议：RDP
- 服务器：`服务器IP:3389`

## 使用输入法

| 操作 | 快捷键 |
|------|--------|
| 切换中/英文 | `Ctrl + Space` |
| 翻页候选词 | `↑ / ↓` 方向键 |
| 打开图形配置 | 运行 `fcitx5-config-qt` |

> 首次登录后拼音默认激活，无需手动切换。

## 关于各发行版的特殊处理

| 发行版 | 特殊处理 |
|--------|---------|
| RHEL / AlmaLinux / Rocky | 自动启用 EPEL 仓库，RHEL 同时启用 CRB |
| Arch / Manjaro | 自动安装 yay AUR 助手，xrdp 从 AUR 构建安装 |
| openSUSE | 通过 `pattern xfce` 模式安装完整桌面 |
| Fedora / RHEL | 通过 `groupinstall Xfce` 组安装核心桌面 |

## 常见问题

**Q: 登录时提示 "User does not exist, or could not be authenticated"**

```bash
# 给 root 设置密码
sudo passwd root
```

**Q: 无法输入中文（所有软件都不行）**

在 RDP 桌面终端执行：
```bash
pkill fcitx5 && sleep 1 && fcitx5 -d
```
若仍无效，检查 `/etc/environment` 是否包含以下内容：
```bash
cat /etc/environment
# 应包含：
# GTK_IM_MODULE=fcitx5
# QT_IM_MODULE=fcitx5
# XMODIFIERS=@im=fcitx5
```

**Q: 修改 RDP 端口后无法连接**

```bash
# 检查端口监听
ss -tlnp | grep <端口号>

# ufw 放行
sudo ufw allow <端口号>/tcp

# firewalld 放行
sudo firewall-cmd --permanent --add-port=<端口号>/tcp && sudo firewall-cmd --reload
```

**Q: Arch 系统 xrdp 安装失败**

需要确保有非 root 用户（用于 AUR 构建），或手动从 AUR 安装 xrdp：
```bash
sudo pacman -S --needed git base-devel
git clone https://aur.archlinux.org/xrdp.git
cd xrdp && makepkg -si
```

**Q: 如何手动添加新用户并配置输入法**

```bash
sudo useradd -m -s /bin/bash 新用户名
sudo passwd 新用户名
sudo usermod -aG sudo 新用户名

# 复制输入法和桌面会话配置
sudo cp -r /root/.config/fcitx5 /home/新用户名/.config/
sudo cp /root/.xsession /home/新用户名/
sudo chown -R 新用户名:新用户名 /home/新用户名/.config/fcitx5 /home/新用户名/.xsession
```

## 许可证

MIT License - 详见 [LICENSE](LICENSE)
