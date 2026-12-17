# OpenWrt Mirror

**Version 1.0.3 | RouteKernel**

[فارسی](#راهنمای-فارسی) | [English](#english)

A lightweight command-line utility for switching OpenWrt package repositories between the official download server and alternative mirrors, without changing the installed firmware.

## English

### Installation

Connect to your OpenWrt router via SSH as `root`. Run the following command **on the router**, not on your computer:

```sh
t=$(mktemp) && wget -O "$t" https://raw.githubusercontent.com/dreamboxone/openwrt-mirror/main/openwrt-mirror.sh && sh "$t" --install && rm -f "$t" && openwrt-mirror
```

Internet access to GitHub is required for installation. The command installs the utility at `/usr/bin/openwrt-mirror` and opens the menu. No LuCI interface or additional packages are required on a standard supported OpenWrt installation.

To open the menu again, run:

```sh
openwrt-mirror
```

To update the utility, run the installation command again.

### Usage

Use the Up/Down arrow keys or a number key to select an option, then press Enter to confirm. Press `q` to quit. If interactive key input is unavailable, type a number and press Enter. For the best display, use a terminal with at least 80 columns and 23 rows.

| Option | Source or action |
| --- | --- |
| 1 | Official OpenWrt server (restore default) |
| 2 | OpenWrt CDN |
| 3 | OpenWrt infrastructure mirror |
| 4 | RWTH Aachen mirror — Germany |
| 5 | Tetaneutral mirror — France |
| 6 | Official archive — old releases only |
| 7 | Refresh package lists (`apk update` or `opkg update`) |
| 8 | Refresh router and internet status |
| 0 | Exit |

An asterisk (`*`) indicates the currently configured source. After switching, select option **7** to test the package repositories. If the update fails, try another source or select **1** to restore the default.

### Features and compatibility

- Automatically detects the router's LAN IPv4 address, OpenWrt version, architecture and package manager.
- Supports standard OpenWrt installations using `opkg` or `apk`, including the 24.10 and 25.12 release families respectively.
- Green internet status indicates a successful HTTPS connectivity probe; red means the probes failed, not necessarily that all internet access is unavailable.
- Smooth keyboard navigation without clearing the entire screen on every selection.
- Switches recognized default repository URLs while retaining release, architecture, target and kernel-specific paths, custom feeds and package-signing settings.
- Creates a backup of the previous default feed configuration before each change.
- Allows repository switching offline once installed. Downloading packages still requires network access.

Mirror availability depends on the release and network. Snapshot repositories may not be available on every mirror; the archive cannot be selected for snapshots. This utility does not flash or upgrade firmware or automatically upgrade installed packages.

### Configuration files and backup

| Manager | Default repository file |
| --- | --- |
| APK | `/etc/apk/repositories.d/distfeeds.list` |
| OPKG | `/etc/opkg/distfeeds.conf` |

The backup is saved alongside the configuration file with the suffix `.openwrt-mirror.bak`. It contains the configuration immediately preceding the most recent successful change, not necessarily the factory default.

### Uninstall

Select option **1** first if you want to restore the standard OpenWrt source, then exit and run:

```sh
rm -f /usr/bin/openwrt-mirror
```

Removing the executable does not itself restore repository settings or remove backups.

---

## راهنمای فارسی

**OpenWrt Mirror** ابزاری سبک برای تغییر منبع دانلود بسته‌های OpenWrt به سرور اصلی یا میرورهای جایگزین است. این ابزار از طریق SSH اجرا می‌شود و نیازی به رابط LuCI ندارد.

### نصب

با SSH و نام کاربری `root` وارد روتر شوید و دستور زیر را در ترمینال خود روتر اجرا کنید:

```sh
t=$(mktemp) && wget -O "$t" https://raw.githubusercontent.com/dreamboxone/openwrt-mirror/main/openwrt-mirror.sh && sh "$t" --install && rm -f "$t" && openwrt-mirror
```

برای نصب اولیه، روتر باید به گیت‌هاب دسترسی داشته باشد. پس از نصب، منو به‌صورت خودکار باز می‌شود.

برای اجرای مجدد برنامه کافی است دستور زیر را وارد کنید:

```sh
openwrt-mirror
```

برای به‌روزرسانی خود برنامه، دستور نصب را دوباره اجرا کنید.

### نحوه استفاده

با کلیدهای جهت‌دار بالا و پایین یا کلیدهای عددی، گزینه موردنظر را انتخاب و با Enter تأیید کنید. با کلید `q` می‌توانید خارج شوید. در ترمینال‌هایی که کلیدهای جهت‌دار پشتیبانی نمی‌شوند، عدد و سپس Enter را وارد کنید. برای نمایش بهتر، از ترمینال با حداقل ۸۰ ستون و ۲۳ سطر استفاده کنید.

| شماره | توضیحات |
| --- | --- |
| ۱ | سرور اصلی OpenWrt و بازگشت به منبع پیش‌فرض |
| ۲ | CDN پروژه OpenWrt |
| ۳ | میرور زیرساخت OpenWrt |
| ۴ | میرور دانشگاه آخن آلمان |
| ۵ | میرور Tetaneutral فرانسه |
| ۶ | آرشیو رسمی برای نسخه‌های قدیمی |
| ۷ | به‌روزرسانی فهرست بسته‌ها |
| ۸ | بررسی مجدد وضعیت روتر و اینترنت |
| ۰ | خروج از برنامه |

علامت ستاره (`*`) منبع فعال را نشان می‌دهد. پس از تغییر منبع، گزینه **۷** را انتخاب کنید تا دریافت فهرست بسته‌ها آزمایش شود. اگر خطا دریافت کردید، میرور دیگری را امتحان کنید یا با گزینه **۱** به منبع اصلی برگردید.

### امکانات و نکات مهم

- تشخیص خودکار IP شبکه داخلی روتر، نسخه OpenWrt، معماری پردازنده و مدیر بسته.
- پشتیبانی از مدیران بسته `APK` و `OPKG`، از جمله خانواده نسخه‌های 25.12 و 24.10.
- نمایش سبز وضعیت اینترنت در صورت موفقیت آزمون HTTPS و قرمز در صورت شکست آزمون‌ها. قرمز بودن الزاماً به معنای قطع کامل اینترنت نیست.
- حرکت روان در منو بدون پاک شدن مکرر صفحه.
- حفظ مسیرهای مربوط به نسخه، معماری و کرنل، منابع سفارشی مانند زیرگذر و تنظیمات اعتبارسنجی امضای بسته‌ها.
- تهیه نسخه پشتیبان از تنظیمات قبلی قبل از تغییر منبع.
- امکان تغییر منبع پس از نصب حتی در حالت آفلاین.
- بدون فلش کردن یا ارتقای خودکار سیستم‌عامل یا بسته‌ها.

فایل تنظیمات در سیستم‌های APK برابر `/etc/apk/repositories.d/distfeeds.list` و در سیستم‌های OPKG برابر `/etc/opkg/distfeeds.conf` است. پشتیبان با پسوند `.openwrt-mirror.bak` در کنار آن ذخیره می‌شود و مربوط به تنظیمات قبل از آخرین تغییر است. همه میرورها الزاماً از تمام نسخه‌ها و Snapshotها پشتیبانی نمی‌کنند.

### حذف برنامه

اگر قصد دارید منبع اصلی OpenWrt را بازگردانید، ابتدا گزینه **۱** را انتخاب کنید. سپس از برنامه خارج شوید و دستور زیر را اجرا کنید:

```sh
rm -f /usr/bin/openwrt-mirror
```

حذف برنامه به‌تنهایی آدرس منابع یا فایل پشتیبان را تغییر نمی‌دهد.

---

## Community / ارتباط با ما

- [Telegram group | گروه تلگرام](https://t.me/routekernel1)
- [YouTube channel | کانال یوتیوب](https://youtube.com/@routekernel)
- [GitHub repository](https://github.com/dreamboxone/openwrt-mirror)
- [Report an issue | گزارش مشکل](https://github.com/dreamboxone/openwrt-mirror/issues)

## License / مجوز

Copyright (C) 2026 RouteKernel contributors.

Licensed under GPL-3.0-or-later. See [LICENSE](LICENSE) and [COPYRIGHT](COPYRIGHT).
