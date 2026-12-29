# Samsung M2020 в Linux

Рабочая настройка CUPS для **Samsung Xpress M2020** (USB `04e8:3321`, язык SPL / QPDL).

Это GDI-принтер. Он не понимает IPP, PostScript и PCL. Для печати нужны:

1. CUPS
2. Сборка SpliX, которая читает **целую строку растра** (`header.cupsBytesPerLine`)
3. Очередь, созданная по USB-серийнику, без жёсткого повторного опроса USB

Рецепт проверен на CachyOS, CUPS `2.4.21`, ядро `7.4`, коммит SpliX `7a679e8`.

English version: [README.md](README.md)

## Почему обычные пакеты не печатают

| Что стоит | Что ломается |
| --- | --- |
| Нет CUPS | Задания некому принимать |
| AUR `splix 2.0.2-4` | SpliX 2.0.2 вызывает `cupsRasterReadPixels(..., lineSize)`. CUPS 2.4.21 принимает только длину `cupsBytesPerLine`, фильтр получает 0 пикселей. См. [CUPS #1857](https://github.com/OpenPrinting/cups/issues/1857) и [SpliX 10b1167](https://github.com/OpenPrinting/splix/commit/10b116752ab1fec938271f786fad5220d942f56b). |
| AUR `splix-git` | Всё ещё на `2.0.2.r3.g7a80218`, то есть **до** исправления растра |
| Поиск через USB-бэкенд CUPS | `lpinfo -v` может послать `SET_CONFIGURATION`. На этом M2020 это давало `Failed to set configuration 1 for 04e8:3321` и пустой device ID |
| `usbreset` | После сброса хоста принтер перестал перечисляться (`error -110`, `unable to enumerate USB device`), пока питание полностью не сняли |

CUPS 2.4.22 снова разрешит чтение нескольких целых строк, но SpliX 2.0.2 всё ещё читает **часть** строки. Поэтому git-исправление нужно и после обновления CUPS.

## Как опознать устройство

```text
USB:        04e8:3321 Samsung Electronics Co., Ltd M2020 Series
IEEE-1284:  MFG:Samsung;CMD:SPL,URF,...;MDL:M2020 Series;CID:SA_SPLV3_BW;MODE:SPL3
Протокол:   класс USB printer, двунаправленный, без IPP-over-USB
Драйвер:    SpliX rastertoqpdl, PPD m2020.ppd, QPDL SpecialBandWidth: True
```

## Arch Linux / CachyOS

```bash
git clone https://github.com/shmidtelson/samsung-m2020-linux.git
cd samsung-m2020-linux
./scripts/install-arch.sh
lp -d Samsung_M2020 /usr/share/cups/data/default-testpage.pdf
```

Если `sudo` недоступен, скрипты переходят на `pkexec`.

Ручная сборка пакета:

```bash
sudo pacman -S --needed base-devel git cups cups-filters ghostscript jbigkit recode
makepkg -f
sudo pacman -U --overwrite '*' splix-git-*.pkg.tar.zst
sudo systemctl enable --now cups
sudo ./scripts/add-queue.sh
```

Пакет конфликтует с AUR `splix`. После установки не ставьте AUR `splix`: откат вернёт сломанный фильтр 2.0.2.

## Другие дистрибутивы

Поставьте CUPS, компилятор C++, заголовки libcups, JBIG и Ghostscript, затем:

```bash
./scripts/build-generic.sh
sudo ./scripts/add-queue.sh
```

## Очередь без опроса USB

`scripts/add-queue.sh` читает sysfs (`04e8:3321`, серийник, IEEE-1284 ID) и вызывает `lpadmin` с явным URI:

```text
usb://Samsung/M2020%20Series?serial=<серийник>
```

Формат бумаги по умолчанию — **A4**. Другой размер: `PAGE_SIZE=Letter`.

## USB quirks

Все принтеры Samsung уже попадают под `0x04e8 soft-reset` в `/usr/share/cups/usb/org.cups.usb-quirks`.

Этот репозиторий дополнительно ставит:

```text
/usr/share/cups/usb/samsung-m2020.usb-quirks
0x04e8 0x3321 no-alt-set
```

CUPS **master** понимает `no-alt-set` и не шлёт лишние `SET_CONFIGURATION` / `SET_INTERFACE`. CUPS **2.4.21** этот флаг не разбирает: в бинарнике бэкенда нет строки `no-alt-set`, файл на этой версии игнорируется и пригодится после обновления CUPS. Проверка:

```bash
grep -a no-alt-set /usr/lib/cups/backend/usb
```

## Если принтер пропал с USB

Признаки: в `lsusb` больше нет `04e8:3321`, в журнале ядра `unable to enumerate USB device`.

1. Снимите задания печати.
2. Выключите принтер кнопкой.
3. Выньте USB-кабель.
4. Подождите не меньше 10 секунд, чтобы контроллер обесточился.
5. Подключите USB и включите принтер.
6. Убедитесь, что `lsusb -d 04e8:3321` снова видит устройство, **до** запуска поиска в CUPS.

Не запускайте `usbreset 04e8:3321`. Не отвязывайте USB-контроллер, пока принтер ещё виден и помогает простой переткнуть кабель.

## Диагностика

```bash
./scripts/check.sh
```

Полезные журналы:

```bash
journalctl -k -b | grep -E 'usb |usblp|04e8'
sudo tail -n 80 /var/log/cups/error_log
```

## Чего в репозитории нет

- Исходников SpliX: PKGBUILD скачивает OpenPrinting/splix на закреплённом коммите.
- Проприетарного Samsung Unified Linux Driver (`rastertospl`).
- Сброса USB-устройств.

## Лицензия

Скрипты упаковки и документация: MIT.

Сам SpliX остаётся под GPL-2.0-only, как его публикует OpenPrinting.
