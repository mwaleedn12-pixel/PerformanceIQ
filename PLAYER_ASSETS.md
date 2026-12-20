# Player asset registry

The shipped [Babar Azam portrait](https://commons.wikimedia.org/wiki/File:Babar_Azam.png) is a Pakistan Cricket on YouTube screenshot, 2018, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The PNG is unmodified. Flutter crops the display to a circle. The [Cricsheet register](https://cricsheet.org/register/people.csv) identifies the player as 8a75e999. The bundled Inter font is provided under assets/OFL.txt.

[Virat Kohli January 2015 (cropped)](https://commons.wikimedia.org/wiki/File:Virat_Kohli_January_2015_(cropped).jpg) by NAPARAZZI, [CC BY-SA 2.0](https://creativecommons.org/licenses/by-sa/2.0/). The downloaded JPEG is unchanged. Flutter displays a circular crop for Cricsheet ID ba607b88.

Use the player ID in assets/images/players/registry.json for every licensed portrait. The registry includes the author, source and license. Long press the portrait to see credits. The app uses Flutter's memory cache. Missing or failed images show initials. A configured Supabase player_assets record can override the local mapping.

Four ID-linked birth dates and styles use the [ICC Champions Trophy 2025 media guide](https://images.icc-cricket.com/image/upload/prd/ckaurwlyy95snl3502m1.pdf). Unknown biographical fields display an em dash.
