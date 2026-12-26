# Privacy

Sula goes online only for these, and each service sees your IP address:

| For | When | What is sent |
|---|---|---|
| Lyrics, from [LRCLIB](https://lrclib.net) | You open the media menu while something plays | Artist, title, album and length |
| Weather, from [Open-Meteo](https://open-meteo.com/en/terms) | Weather is in the bar or in a widget | Your city, or the city of your time zone, to about 11 km, and the names you search for |
| Updates, from GitHub | You open the settings or run `sula update`; every hour, unless **New versions** in **About** is set to **Do nothing** | Nothing about you |
| Calendars | You add a calendar by its link | The link, to the site it is on |
| Album covers | A player gives the address of a cover | The address, to the site it is on |
| Usage statistics, to Sula's server on Cloudflare | Once a week, only if you said yes | Versions of Sula, Hyprland and Quickshell, distribution, graphics brand, laptop or not, number of screens and of crashes |

Usage statistics have no ID, and your IP address is not stored. Answers are deleted within 30 days; only weekly totals are kept.
`sula telemetry show` shows what is sent, and `sula telemetry off` stops it. Questions: [open an issue](https://github.com/pedrolourencosilva/sula/issues).

Searching the web from the launcher opens your browser.
