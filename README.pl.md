[English](README.md) · **Polski**

# Skróty aplikacji

Skróty do programów w układzie plastra miodu na pulpicie [end4-pC](https://github.com/pctrade/end4-pC). Pięć ulubionych widać zawsze, po najechaniu pojawiają się kolorowe grupy.

| Czynność | Efekt |
|---|---|
| najechanie na widżet | pokazuje grupy |
| najechanie na grupę | pokazuje jej aplikacje pod spodem |
| **+** | dodanie aplikacji albo nowej grupy |
| lewy klik | uruchomienie |
| przytrzymanie lewego | przestawianie |
| przeciągnięcie ikony na grupę albo obok jej aplikacji | dodanie do grupy |
| przeciągnięcie ikony na **+** | nowa grupa z tą aplikacją |
| przeciągnięcie ikony z grupy na główne rzędy | wyjęcie z grupy |
| prawy klik na grupie | nazwa, kolor, ikona, usunięcie |
| prawy klik na aplikacji | menu: przeniesienie do grupy lub na główny plaster, nowa grupa, usunięcie |

Rozwijanie jest płynne i można je zawrócić w pół drogi, a plaster pod myszką rośnie i odsuwa sąsiadów. Przeciągnięcie za ikonę przesuwa cały widżet (przy swobodnym położeniu i odblokowanych widżetach).

![Zwinięty widżet](docs/closed.png)

![Jak to działa](docs/demo-pl.gif)

## Instalacja
```sh
./install.sh pl
```
Zrestartuj powłokę (Ctrl+Super+R) i dodaj skróty aplikacji z listy widżetów pulpitu.

Aktualizacja z pierwszej wersji: uruchom to samo polecenie instalacji jeszcze raz. Jeśli po przeładowaniu powłoki ikony są puste, zrestartuj ją (Ctrl+Super+R).

## Najlepiej działa na
Linuksie z end4-pC.

## Na czym testuję
- Fedora 45, Hyprland 0.57.2, quickshell-git 0.3.2, [end4-pC](https://github.com/pctrade/end4-pC)
- AMD Ryzen 7 9800X3D, Radeon RX 7900 XT/XTX, ASUS ROG STRIX X870-A GAMING WIFI
- Ekran 3440x1440

## Licencja
GPL-3.0, jak end4-pC.
