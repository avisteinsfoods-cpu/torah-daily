// Fixed data: locations, nusachim, quotes, tehillim cycles.

class Place {
  final String name;
  final double lat;
  final double lon;
  const Place(this.name, this.lat, this.lon);
}

const List<Place> places = [
  Place('Hendon', 51.5893, -0.2252),
  Place('Golders Green', 51.5724, -0.1941),
  Place('Stamford Hill', 51.5705, -0.0729),
  Place('Manchester', 53.4808, -2.2426),
];

class Nusach {
  final String name;
  final String? sefariaTitle; // null = not available yet
  final String note;
  const Nusach(this.name, this.sefariaTitle, this.note);
}

const List<Nusach> nusachim = [
  Nusach('Ashkenaz', 'Siddur Ashkenaz', ''),
  Nusach('Sefard', 'Siddur Sefard', ''),
  Nusach('Edot HaMizrach (Sephardi)', 'Siddur Edot HaMizrach', ''),
  Nusach('Chabad (Nusach Ari)', 'Weekday Siddur Chabad',
      'Weekday prayers only. For Shabbat use Sefard.'),
  Nusach('Baladi (Yemenite)', null,
      'Coming soon: we are still looking for a free digital Baladi tiklal.'),
];

class Quote {
  final String text;
  final String source;
  const Quote(this.text, this.source);
}

const List<Quote> quotes = [
  Quote('Return to Me, and I will return to you.', 'Malachi 3:7'),
  Quote('Open for Me an opening the size of a needle\'s eye, and I will open for you an opening as wide as a great hall.',
      'Shir HaShirim Rabbah 5:2'),
  Quote('Where ba\'alei teshuvah stand, even the completely righteous cannot stand.', 'Berachot 34b'),
  Quote('Hashem desires the heart.', 'Sanhedrin 106b'),
  Quote('Serve Hashem with joy; come before Him with song.', 'Tehillim 100:2'),
  Quote('This is the day Hashem has made; let us rejoice and be glad in it.', 'Tehillim 118:24'),
  Quote('Hashem is close to all who call to Him sincerely.', 'Tehillim 145:18'),
  Quote('Taste and see that Hashem is good.', 'Tehillim 34:9'),
  Quote('Hashem is my shepherd; I shall not lack.', 'Tehillim 23:1'),
  Quote('Turn from bad and do good; seek peace and chase after it.', 'Tehillim 34:15'),
  Quote('Who is wise? One who learns from every person.', 'Pirkei Avot 4:1'),
  Quote('Who is rich? One who is happy with what he has.', 'Pirkei Avot 4:1'),
  Quote('Greet every person with a cheerful face.', 'Pirkei Avot 1:15'),
  Quote('Say little and do much.', 'Pirkei Avot 1:15'),
  Quote('Make your Torah learning a fixed part of your day.', 'Pirkei Avot 1:15'),
  Quote('You don\'t have to finish the work, but you are not free to walk away from it.', 'Pirkei Avot 2:16'),
  Quote('If not now, when?', 'Pirkei Avot 1:14'),
  Quote('Don\'t judge your friend until you have stood in his place.', 'Pirkei Avot 2:4'),
  Quote('Love your fellow as yourself.', 'Vayikra 19:18'),
  Quote('Remember the Shabbat day to keep it holy.', 'Shemot 20:8'),
  Quote('Prayer is the service of the heart.', 'Taanit 2a'),
  Quote('It is a great mitzvah to always be happy.', 'Rebbe Nachman of Breslov'),
  Quote('More than the Jews have kept Shabbat, Shabbat has kept the Jews.', 'Ahad Ha\'am'),
  Quote('A little light pushes away a lot of darkness.', 'Chassidic saying'),
  Quote('Every day, let the words of Torah feel new to you.', 'Rashi, Devarim 6:6'),
  Quote('The whole world is a very narrow bridge, and the main thing is not to be afraid.', 'Rebbe Nachman of Breslov'),
];

Quote quoteForDate(DateTime d) {
  final day = DateTime(d.year, d.month, d.day).difference(DateTime(2024, 1, 1)).inDays;
  return quotes[day % quotes.length];
}

/// Monthly tehillim cycle by Hebrew day of month (1-30).
const Map<int, String> monthlyTehillim = {
  1: 'Psalms 1-9', 2: 'Psalms 10-17', 3: 'Psalms 18-22', 4: 'Psalms 23-28',
  5: 'Psalms 29-34', 6: 'Psalms 35-38', 7: 'Psalms 39-43', 8: 'Psalms 44-48',
  9: 'Psalms 49-54', 10: 'Psalms 55-59', 11: 'Psalms 60-65', 12: 'Psalms 66-68',
  13: 'Psalms 69-71', 14: 'Psalms 72-76', 15: 'Psalms 77-78', 16: 'Psalms 79-82',
  17: 'Psalms 83-87', 18: 'Psalms 88-89', 19: 'Psalms 90-96', 20: 'Psalms 97-103',
  21: 'Psalms 104-105', 22: 'Psalms 106-107', 23: 'Psalms 108-112', 24: 'Psalms 113-118',
  25: 'Psalms 119:1-96', 26: 'Psalms 119:97-176', 27: 'Psalms 120-134', 28: 'Psalms 135-139',
  29: 'Psalms 140-144', 30: 'Psalms 145-150',
};

/// Weekly cycle, index = DateTime.weekday (1 = Monday ... 7 = Sunday).
const Map<int, String> weeklyTehillim = {
  7: 'Psalms 1-29', 1: 'Psalms 30-50', 2: 'Psalms 51-72', 3: 'Psalms 73-89',
  4: 'Psalms 90-106', 5: 'Psalms 107-119', 6: 'Psalms 120-150',
};

const List<int> candleOptions = [15, 18, 20, 22, 30, 40];

/// 0 = tzeit (8.5 degrees), otherwise fixed minutes after sunset.
const Map<int, String> havdalahOptions = {
  0: 'Nightfall (tzeit, 8.5°)',
  42: '42 minutes after sunset',
  50: '50 minutes after sunset',
  72: '72 minutes (Rabbeinu Tam)',
};
