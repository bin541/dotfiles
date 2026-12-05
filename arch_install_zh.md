# 安装 Arch Linux

- 平台：笔记本电脑
- 架构：x86_64
- 固件：uefi
- 硬盘：ssd
- 引导：systemd-boot
- 内核：linux

## 0.准备
[下载](https://archlinux.org/download/)archlinux镜像文件

校验文件哈希值
```sh
sha256 archlinux-2027.1.1-x86_64.iso
```

使用 [Ventoy](https://www.ventoy.net) 制作安装u盘

进入uefi关闭安全启动并进入设定模式，同时清除原有密钥

使用iwctl连接无线网络
```sh
iwctl
    [iwd]# device list
    [iwd]# station DEVICE scan
    [iwd]# station DEVICE get-networks
    [iwd]# station DEVICE connect SSID
```

设置自身所在地区时区
```sh
timedatectl set-timezone Asia/Shanghai 
```

使用自身所在地区合适的下载镜像加速下载
```sh
echo 'Server = https://mirrors.aliyun.com/archlinux/$repo/os/$arch' > /etc/pacman.d/mirrorlist
```

更新本地仓库元数据并更新archlinux-keyring软件包
```sh
pacman -Syy archlinux-keyring
``` 

## 1.分区与加密
分区
```sh
cfdisk /dev/nvme0n1
```

设置密码加密nvme0n1p2分区并解密打开，加密的nvme0n1p2分区将被映射至/dev/cryptroot
```sh
cryptsetup luksFormat /dev/nvme0n1p2 
cryptsetup open /dev/nvme0n1p2 cryptroot
```

创建文件系统
```sh
mkfs.fat -F 32 /dev/nvme0n1p1
mkfs.ext4 /dev/mapper/cryptroot
```

挂载根分区与boot分区
```sh
mount /dev/mapper/cryptroot /mnt
mount --mkdir /dev/nvme0n1p1 /mnt/boot
```

查看分区结构
```sh
lsblk -f
NAME        FSTYPE      FSVER LABEL UUID                                 FSAVAIL FSUSE% MOUNTPOINTS
nvme0n1                                                                                 
├─nvme0n1p1 vfat        FAT32       FB20-D290                             442.9M    13% /boot
├─nvme0n1p2 crypto_LUKS 2           17403bc5-d9f0-4890-b8db-b12ba0c3c5e4                
└─root      ext4        1.0         146b289d-f442-4a11-b8cb-303cb9a3fb77    1.1T    16% /
```

## 2.交换文件
创建交换文件，根据物理内存容量选择大小
```sh
fallocate -l 16G /mnt/swapfile
chmod 600 /mnt/swapfile
mkswap /mnt/swapfile
swapon /mnt/swapfile
swapon --show
```

## 3.安装基本系统
- 安装处理器微码，intel-ucode或amd-ucode，虚拟机中无需安装微码
- linux-firmware包含所有平台固件，如果清楚自己电脑所需的详细固件包可单独安装，如：linux-firmware-amdgpu / linux-firmware-intel / ...
```sh
pacstrap -K /mnt base base-devel linux amd-ucode linux-firmware sbctl vim bash-completion ufw networkmanager bluez
``` 

将分区结构写入fstab文件
```sh
genfstab -U /mnt >> /mnt/etc/fstab
```

## 4.进入基本系统
```sh
arch-chroot /mnt
```

同步硬件时钟
```sh
ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime
hwclock --systohc
```

创建主机名
```sh
echo 'myarchlinux' > /etc/hostname
``` 

追加dns解析
```sh
vim /etc/hosts
127.0.0.1 localhost
::1 localhost
+127.0.1.1 myarchlinux.localdomain myarchlinux
``` 

设置语言
```sh
vim /etc/locale.gen
-#en_US.UTF-8 UTF-8
+en_US.UTF-8 UTF-8
locale-gen
echo 'LANG=en_US.UTF-8' > /etc/locale.conf
```

创建账户并加入wheel组
```sh
useradd -G wheel -m username
passwd username
visudo
-#%wheel ALL=(ALL:ALL) ALL
+%wheel ALL=(ALL:ALL) ALL
```

## 5.引导加载程序
*也可使用[统一内核映像UKI](https://wiki.archlinuxcn.org/wiki/%E7%BB%9F%E4%B8%80%E5%86%85%E6%A0%B8%E6%98%A0%E5%83%8F)从UEFI直接启动内核。*  
安装systemd-boot并创建loader.conf文件
```sh
bootctl install
vim /boot/loader/loader.conf
+default arch
+editor no
-#timeout 3
+timeout 0
```

创建启动条目
```sh
echo "PARTUUID=$(blkid -s PARTUUID -o value /dev/nvme0n1p2)" > /etc/arch.conf
vim /boot/loader/entries/arch.conf
+title   Arch Linux
+linux   /vmlinuz-linux
+initrd  /amd-ucode.img
+initrd  /initramfs-linux.img
+options root=PARTUUID=yourUUID rw quiet
```

*单块硬盘上安装系统可简化启动条目[GPT分区自动挂载](https://wiki.archlinuxcn.org/wiki/Systemd#GPT%E5%88%86%E5%8C%BA%E8%87%AA%E5%8A%A8%E6%8C%82%E8%BD%BD)*
```sh
vim /boot/loader/entries/arch.conf
+title   Arch Linux
+linux   /vmlinuz-linux
+initrd  /amd-ucode.img
+initrd  /initramfs-linux.img
+options rw quiet
```

## 6.initramfs
编辑/etc/mkinitcpio.conf文件，添加sd-encrypt参数
```sh
vim /etc/mkinitcpio.conf
-HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block filesystems fsck)
+HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block sd-encrypt filesystems fsck)
```

生成initramfs
```sh
mkinitcpio -P
```

## 7.安全启动
创建安全启动密钥并签名启动文件
```sh
sbctl status
sbctl create-keys
sbctl enroll-keys -m
sbctl sign -s /boot/vmlinuz-linux
sbctl sign -s /boot/EFI/BOOT/BOOTX64.EFI
sbctl sign -s /boot/EFI/systemd/systemd-bootx64.efi
```

## 8.TPM 可信平台模块 (需在安装完成的系统中执行)
绑定TPM芯片
```sh
systemd-cryptenroll --wipe-slot=tpm2 /dev/nvme0n1p2
systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 /dev/nvme0n1p2
```

## 9.服务
将防火墙、网络、蓝牙、时间同步，加入开机自启动
```sh
systemctl enable ufw NetworkManager bluetooth systemd-timesyncd
```

## 10.重启进入安装完成的系统
```sh
# 退出arch-chroot
exit

# 拔出u盘

# 重启系统
reboot
```

## dotfiles
*如果使用我的dotfiles，需补充一些软件*
```sh
pacman -S git

git clone https://github.com/bin541/dotfiles.git / git clone https://codeberg.org/bin541/dotfiles.git

cd ~/path/dotfiles

pacman -S --needed - < pkgs.list

# 使用stow管理配置文件
# 创建软链接
stow --adopt -t ~ .

# 删除软链接
stow -D -t ~ .

# 系统级服务开机自启动
systemctl enable keyd ollama

# 用户级服务开机自启动
systemctl --user enable --now mpd mpd-mpris
```
