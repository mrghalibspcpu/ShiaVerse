# ShiaVerse 1.32.1

* Android version code 10048; update installation also requires the same signing
  certificate as the installed APK. The CI workflow checks this on an emulator.
* The dashboard labels, Ghurar al-Hikam moment, per-book Arabic visibility and
  Quran banner have been updated. Existing global script preferences remain for
  Quran/settings, while each other reader starts with both texts and can save its
  own choice.
* The weather badge uses Open-Meteo's current model estimate, for the same
  coordinates used by prayer times. Those coordinates are sent to Open-Meteo;
  a missing network response shows a dash, not a fabricated temperature. No
  weather service can guarantee 100% accuracy.
* The bundled Sada-e-Quran HTML is from the user-specified
  `sshashmicpu/hashverse` file. The host back action returns to the surah list;
  Quran text and streamed audio use the original online Al Quran Cloud API.
* Existing default-enabled prayer reminders schedule a rolling 30-day window,
  surviving process death and reboot where Android permits. A first-run prompt
  now requests notification and exact-alarm permissions. The bundled audio is
  the existing short CC0 **Allahu Akbar** excerpt, not a full Azan. Notification
  sound can still be suppressed by silent/DND, channel settings, battery
  restrictions, force-stop or denied permissions. Inexact scheduling can be late;
  reopen the app periodically to extend the 30-day window. This does not claim
  guaranteed silent-mode playback.
