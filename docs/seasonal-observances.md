# Seasonal observances

The date engine now exposes Chanukah light counts (1–8, excluding the shamash),
Omer counts (1–49, including weeks and remainder), and the annual start of
V'tein Tal U'Matar. These are independent of holy-day periods; they must not
replace, extend or merge a Shabbat or Yom Tov period.

## Presentation and timing

- Each category has its own visibility and notification preference. The
  widget adds the currently relevant seasonal item(s), not a list of future
  nights; keep Shabbat/Yom Tov information available.
- Chanukah: show the appropriate number of lights for the coming/current
  evening. Default Chabad practice shortly after sunset; offer nightfall as
  a choice. Friday, explicitly before Shabbat lighting (not simultaneous);
  Saturday, after Shabbat ends and Havdalah according to home custom.
  Decide the exact weekday reminder offset and Friday lead time.
- Omer (display selection implemented): show one count. From local civil
  noon through the following early morning, use “Tonight's count will be”.
  In the morning before noon, use “Last night's count was” with the same
  number. Use sunrise only as an approximate, clearly daytime wording
  boundary, not a religious deadline. The number advances only at noon.
  A missed night can still be counted during the subsequent daytime without
  a blessing. If sunrise cannot be calculated, use neutral morning wording.
  Do not fabricate sunrise or a nightfall time.
- Ordinary nightfall for the Omer is distinct from Shabbat end. Chabad's
  published default is 6° for ordinary nightfall versus 8.5° for Shabbat
  and Yom Tov end. A separate ordinary-nightfall setting is proposed.
- V'tein Tal U'Matar: one notice at the first weekday Maariv of the season.
  Standard Israel date is the evening preceding 7 Cheshvan; standard
  Diaspora date is the evening of December 4 or 5 (adjusted in 2100).
  If Friday evening, the first use is Saturday evening. Prayer-region
  preference should be independent from the festival override; the
  standard local default and explicit override are proposed.
- One notification per individual occasion: each Chanukah night, each
  Omer count, one annual prayer switch. No repeated reminders by default.
  Use stable identifiers containing category and Hebrew date (or season),
  reconcile settings changes without repeat delivery. Offer a configurable
  option to deliver Omer reminders that fall within Shabbat/Yom Tov before
  the uninterrupted holy-day period begins. Reminder scheduling remains
  to be implemented.
- Include seasonal rows in date-range schedules and Shortcuts where enabled;
  widgets show only the present/coming occasion, not all future counts.

## References

- [Chabad, When to Light](https://www.chabad.org/holidays/chanukah/article_cdo/aid/105047/jewish/When-to-Light.htm)
- [Chabad, How to Count the Omer](https://www.chabad.org/library/article_cdo/aid/136110/jewish/Basic-Laws-of-Counting-the-Omer.htm)
- [Chabad, About Our Zmanim Calculations](https://www.chabad.org/library/article_cdo/aid/3209349/jewish/About-Our-Zmanim-Calculations.htm)
- [Chabad, Why Is the Prayer for Rain Based on the Civil Calendar?](https://www.chabad.org/library/article_cdo/aid/2060070/jewish/Why-Is-the-Prayer-for-Rain-Based-on-the-Civil-Calendar.htm)
- [Anash, Motzaei Shabbos: Start Saying V'sein Tal Umotor (2026)](https://anash.org/motzaei-shabbos-start-saying-vsein-tal-umotor/)

The standard dates do not attempt to resolve individual travel, regional
rain-prayer exceptions or alternative halachic practices.
