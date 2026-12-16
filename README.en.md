<div align="center">

# 🔑 Sésame

**Install Linux or Windows without a USB stick or DVD, in a few clicks.**

[![Tests](https://github.com/Brj04/sesame/actions/workflows/tests.yml/badge.svg)](https://github.com/Brj04/sesame/actions/workflows/tests.yml)
[![MIT License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
![Windows 10 | 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?logo=windows&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-UEFI-FCC624?logo=linux&logoColor=black)
![Status: beta](https://img.shields.io/badge/status-beta-orange)

[Version française](README.md)

<img src="docs/demo.gif" alt="Sésame demo" width="720">

</div>

Sésame puts the installer **directly on your hard drive**, then reboots into it **once**. No USB stick to buy or flash, no Rufus or Etcher, no boot-menu key to hunt for.

> The interface is in French for now; an English version is on the roadmap.

## Features

- **A simple window** on Windows (double-click) and on Linux, plus a text mode.
- **12 systems downloaded automatically** from their official sites (Ubuntu, Linux Mint, Kubuntu, Xubuntu, Fedora, Debian, Rocky Linux, AlmaLinux, Kali, Parrot, Arch…), plus guided Windows 11/10 downloads from Microsoft's official page, **SHA-256 verified**, resumable. Or bring your own ISO (Windows, Fedora, Mint…).
- **You choose where the installer goes**, and Sésame **recommends** the best spot and explains why. Existing data is never erased.
- **Partition-free mode** on Linux: GRUB boots the ISO file directly.
- **Safe**: automatic rollback on failure, BitLocker and Fast Startup handled, a **Clean up** button removes everything.
- **Automated tests** on Linux and Windows for every change.

> **Status: beta.** Try it in a virtual machine first, and [tell us](https://github.com/Brj04/sesame/issues/new/choose) how it went on your PC.

## Quick start

**Windows**: download the project, open the `windows` folder and **double-click `Sesame.bat`**.

**Linux**:

```bash
git clone https://github.com/Brj04/sesame.git && cd sesame
./sesame-gui.sh              # graphical window
sudo ./sesame.sh --simulation  # check everything without changing anything
```

Requirements: a **UEFI** PC with a **GPT** disk, and roughly the ISO size + 1 GB of space.

## How it works

1. Sésame downloads and verifies the image (or uses yours).
2. It creates a small temporary `SESAME` partition where you choose (unallocated space, or by shrinking an NTFS partition), copies the installer into it and adds a **one-time** UEFI boot entry. On Linux with GRUB, it can instead add a GRUB entry that boots the ISO file directly.
3. You reboot into the installer and install as usual.
4. Afterwards, **Clean up** removes the partition and gives the space back.

Technical details: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) (French).

## Credits

Inspired by **[hop](https://github.com/Arjun-Ingole/hop)** by Arjun Ingole (MIT), whose field-tested notes provided several rules used here.

## License

[MIT](LICENSE) © 2026 Bassolé René Junior. Provided "as is", without warranty: back up your data.
