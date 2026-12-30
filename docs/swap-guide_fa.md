<div dir="rtl" markdown="1">

# ساخت Swap در اوبونتو برای سرور کم‌رم Hiddify Manager

اگر Hiddify Manager روی یک سرور کم‌رم (مثلاً ۱ گیگابایت) کند می‌شود، هنگ می‌کند یا بعضی سرویس‌ها به‌خاطر کمبود رم بسته می‌شوند، ساختن Swap به پایدارتر شدن آن کمک می‌کند.

## Swap چیست؟

Swap فضایی روی دیسک است که وقتی رم پر می‌شود، سیستم‌عامل داده‌های کم‌استفاده را موقتاً به آن منتقل می‌کند. Swap مصرف رم برنامه‌ها را کم نمی‌کند و خیلی کندتر از رم است، اما می‌تواند از کرش کردن سرویس‌ها جلوگیری کند.

برای نصب یا به‌روزرسانی لازم نیست دستی Swap بسازید؛ نصب‌کننده اگر برای ساخت رابط ادمین رم کم داشته باشد، سعی می‌کند خودش یک Swap موقت بسازد. این راهنما برای Swap دائمی در زمان کار سرور است.

## ۱. بررسی وضعیت فعلی

</div>

```bash
sudo swapon --show
free -h
df -h /
```

<div dir="rtl" markdown="1">

- اگر `swapon --show` چیزی نشان داد، سرور همین حالا Swap دارد. اگر اندازه آن ۱ گیگابایت یا بیشتر است، کار دیگری لازم نیست.
- در خروجی `df` ببینید دیسک چقدر فضای خالی دارد. برای بیشتر سرورهای کوچک ۱ تا ۲ گیگابایت Swap کافی است. دیسک را با Swap بزرگ پر نکنید، چون پر شدن دیسک هم پنل را از کار می‌اندازد.

## ۲. ساخت فایل Swap دو گیگابایتی

اگر فایل `/swapfile` از قبل وجود دارد، این دستورها را اجرا نکنید و اول [حذف Swap](#حذف-swap) را ببینید.

</div>

```bash
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

<div dir="rtl" markdown="1">

اگر `fallocate` یا `swapon` خطا داد، فایل را با `dd` دوباره بسازید:

</div>

```bash
sudo rm -f /swapfile
sudo dd if=/dev/zero of=/swapfile bs=1M count=2048 status=progress
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

<div dir="rtl" markdown="1">

اگر باز هم `swapon` خطای `Operation not permitted` داد، احتمالاً نوع مجازی‌سازی سرور شما (مثل OpenVZ یا LXC) اجازه ساخت Swap نمی‌دهد. در این حالت فایل را با `sudo rm /swapfile` پاک کنید.

## ۳. بررسی

</div>

```bash
free -h
```

<div dir="rtl" markdown="1">

در ردیف `Swap` باید حدود `2.0Gi` دیده شود.

## ۴. دائمی کردن Swap

برای اینکه Swap بعد از راه‌اندازی مجدد سرور هم فعال بماند، آن را به `/etc/fstab` اضافه کنید. این دستور اگر خط از قبل وجود داشته باشد، آن را دوباره اضافه نمی‌کند:

</div>

```bash
grep -q '^/swapfile ' /etc/fstab || printf '\n/swapfile none swap sw 0 0\n' | sudo tee -a /etc/fstab
```

<div dir="rtl" markdown="1">

## حذف Swap

اگر می‌خواهید Swap را حذف کنید یا اندازه آن را عوض کنید، اول آن را غیرفعال و پاک کنید (و برای اندازه جدید، مرحله‌های بالا را دوباره انجام دهید). اگر رم خالی کافی نباشد، `swapoff` خطا می‌دهد؛ در این حالت ادامه ندهید.

</div>

```bash
sudo swapoff /swapfile && sudo rm /swapfile && sudo sed -i '\|^/swapfile |d' /etc/fstab
```
