package com.shiaai.app

import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

/**
 * The Islamic date as the launcher plate shows it.
 *
 * The plate is drawn from RemoteViews in another process: it cannot ask Flutter
 * for the date, and a date written into the preferences would start to lag the
 * moment the app was not opened that morning. So the same calendar the app uses
 * lives here — the Umm al-Qura month starts for 1430–1480 AH with the
 * arithmetical (tabular) fallback outside them, plus the reader's moon-sighting
 * shift — and the plate computes today's date itself, every refresh and every
 * reboot.
 *
 * This table is generated from `app/lib/astro/hijri_calendar.dart`;
 * `scripts/check_hijri_parity.py` fails the build if the two ever disagree.
 */
object HijriCalendar {

    /** The month names as they are written in Urdu calendars. */
    val monthsUrdu = arrayOf(
        "محرم", "صفر", "ربیع الاول", "ربیع الثانی", "جمادی الاول", "جمادی الثانی",
        "رجب", "شعبان", "رمضان", "شوال", "ذی القعدہ", "ذی الحجہ",
    )

    /** The day the table starts at: 1 Muharram 1430. */
    private const val FIRST_YEAR = 1430

    /** Umm al-Qura month starts as Reduced Julian Days (JDN - 2400000). */
    private val MONTH_STARTS = intArrayOf(
        54830, 54859, 54889, 54919, 54948, 54977, 55007, 55036, 55066, 55095, 55125, 55154,  // 1430
        55184, 55213, 55243, 55273, 55302, 55332, 55361, 55391, 55420, 55450, 55479, 55508,  // 1431
        55538, 55567, 55597, 55627, 55657, 55686, 55716, 55745, 55775, 55804, 55834, 55863,  // 1432
        55892, 55922, 55951, 55981, 56011, 56040, 56070, 56100, 56129, 56159, 56188, 56218,  // 1433
        56247, 56276, 56306, 56335, 56365, 56394, 56424, 56454, 56483, 56513, 56543, 56572,  // 1434
        56601, 56631, 56660, 56690, 56719, 56749, 56778, 56808, 56837, 56867, 56897, 56926,  // 1435
        56956, 56985, 57015, 57044, 57074, 57103, 57133, 57162, 57192, 57221, 57251, 57280,  // 1436
        57310, 57340, 57369, 57399, 57429, 57458, 57487, 57517, 57546, 57576, 57605, 57634,  // 1437
        57664, 57694, 57723, 57753, 57783, 57813, 57842, 57871, 57901, 57930, 57959, 57989,  // 1438
        58018, 58048, 58077, 58107, 58137, 58167, 58196, 58226, 58255, 58285, 58314, 58343,  // 1439
        58373, 58402, 58432, 58461, 58491, 58521, 58551, 58580, 58610, 58639, 58669, 58698,  // 1440
        58727, 58757, 58786, 58816, 58845, 58875, 58905, 58934, 58964, 58994, 59023, 59053,  // 1441
        59082, 59111, 59141, 59170, 59200, 59229, 59259, 59288, 59318, 59348, 59377, 59407,  // 1442
        59436, 59466, 59495, 59525, 59554, 59584, 59613, 59643, 59672, 59702, 59731, 59761,  // 1443
        59791, 59820, 59850, 59879, 59909, 59939, 59968, 59997, 60027, 60056, 60086, 60115,  // 1444
        60145, 60174, 60204, 60234, 60264, 60293, 60323, 60352, 60381, 60411, 60440, 60469,  // 1445
        60499, 60528, 60558, 60588, 60618, 60647, 60677, 60707, 60736, 60765, 60795, 60824,  // 1446
        60853, 60883, 60912, 60942, 60972, 61002, 61031, 61061, 61090, 61120, 61149, 61179,  // 1447
        61208, 61237, 61267, 61296, 61326, 61356, 61385, 61415, 61445, 61474, 61504, 61533,  // 1448
        61563, 61592, 61621, 61651, 61680, 61710, 61739, 61769, 61799, 61828, 61858, 61888,  // 1449
        61917, 61947, 61976, 62006, 62035, 62064, 62094, 62123, 62153, 62182, 62212, 62242,  // 1450
        62271, 62301, 62331, 62360, 62390, 62419, 62448, 62478, 62507, 62537, 62566, 62596,  // 1451
        62625, 62655, 62685, 62715, 62744, 62774, 62803, 62832, 62862, 62891, 62921, 62950,  // 1452
        62980, 63009, 63039, 63069, 63099, 63128, 63157, 63187, 63216, 63246, 63275, 63305,  // 1453
        63334, 63363, 63393, 63423, 63453, 63482, 63512, 63541, 63571, 63600, 63630, 63659,  // 1454
        63689, 63718, 63747, 63777, 63807, 63836, 63866, 63895, 63925, 63955, 63984, 64014,  // 1455
        64043, 64073, 64102, 64131, 64161, 64190, 64220, 64249, 64279, 64309, 64339, 64368,  // 1456
        64398, 64427, 64457, 64486, 64515, 64545, 64574, 64603, 64633, 64663, 64692, 64722,  // 1457
        64752, 64782, 64811, 64841, 64870, 64899, 64929, 64958, 64987, 65017, 65047, 65076,  // 1458
        65106, 65136, 65166, 65195, 65225, 65254, 65283, 65313, 65342, 65371, 65401, 65431,  // 1459
        65460, 65490, 65520, 65549, 65579, 65608, 65638, 65667, 65697, 65726, 65755, 65785,  // 1460
        65815, 65844, 65874, 65903, 65933, 65963, 65992, 66022, 66051, 66081, 66110, 66140,  // 1461
        66169, 66199, 66228, 66258, 66287, 66317, 66346, 66376, 66405, 66435, 66465, 66494,  // 1462
        66524, 66553, 66583, 66612, 66641, 66671, 66700, 66730, 66760, 66789, 66819, 66849,  // 1463
        66878, 66908, 66937, 66967, 66996, 67025, 67055, 67084, 67114, 67143, 67173, 67203,  // 1464
        67233, 67262, 67292, 67321, 67351, 67380, 67409, 67439, 67468, 67497, 67527, 67557,  // 1465
        67587, 67617, 67646, 67676, 67705, 67735, 67764, 67793, 67823, 67852, 67882, 67911,  // 1466
        67941, 67971, 68000, 68030, 68060, 68089, 68119, 68148, 68177, 68207, 68236, 68266,  // 1467
        68295, 68325, 68354, 68384, 68414, 68443, 68473, 68502, 68532, 68561, 68591, 68620,  // 1468
        68650, 68679, 68708, 68738, 68768, 68797, 68827, 68857, 68886, 68916, 68946, 68975,  // 1469
        69004, 69034, 69063, 69092, 69122, 69152, 69181, 69211, 69240, 69270, 69300, 69330,  // 1470
        69359, 69388, 69418, 69447, 69476, 69506, 69535, 69565, 69595, 69624, 69654, 69684,  // 1471
        69713, 69743, 69772, 69802, 69831, 69861, 69890, 69919, 69949, 69978, 70008, 70038,  // 1472
        70067, 70097, 70126, 70156, 70186, 70215, 70245, 70274, 70303, 70333, 70362, 70392,  // 1473
        70421, 70451, 70481, 70510, 70540, 70570, 70599, 70629, 70658, 70687, 70717, 70746,  // 1474
        70776, 70805, 70835, 70864, 70894, 70924, 70954, 70983, 71013, 71042, 71071, 71101,  // 1475
        71130, 71159, 71189, 71218, 71248, 71278, 71308, 71337, 71367, 71397, 71426, 71455,  // 1476
        71485, 71514, 71543, 71573, 71602, 71632, 71662, 71691, 71721, 71751, 71781, 71810,  // 1477
        71839, 71869, 71898, 71927, 71957, 71986, 72016, 72046, 72075, 72105, 72135, 72164,  // 1478
        72194, 72223, 72253, 72282, 72311, 72341, 72370, 72400, 72429, 72459, 72489, 72518,  // 1479
        72548, 72577, 72607, 72637, 72666, 72695, 72725, 72754, 72784, 72813, 72843, 72872,  // 1480
        72902,  // 1481
    )

    /** Julian Day Number of a proleptic Gregorian date. */
    fun julianDayNumber(year: Int, month: Int, day: Int): Int {
        val a = (14 - month) / 12
        val y = year + 4800 - a
        val m = month + 12 * a - 3
        return day + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
    }

    /** (year, month, day) of a Julian Day Number. */
    fun fromJulianDay(julianDay: Int): IntArray {
        val reduced = julianDay - 2400000
        if (reduced >= MONTH_STARTS.first() && reduced < MONTH_STARTS.last()) {
            var low = 0
            var high = MONTH_STARTS.size - 2
            while (low < high) {
                val mid = (low + high + 1) shr 1
                if (MONTH_STARTS[mid] <= reduced) low = mid else high = mid - 1
            }
            val months = low + (FIRST_YEAR - 1) * 12
            return intArrayOf(months / 12 + 1, months % 12 + 1, reduced - MONTH_STARTS[low] + 1)
        }
        return tabular(julianDay)
    }

    /** The arithmetical Islamic calendar (Kuwaiti algorithm). */
    private fun tabular(julianDay: Int): IntArray {
        var l = julianDay - 1948440 + 10632
        val n = (l - 1) / 10631
        l = l - 10631 * n + 354
        val j = ((10985 - l) / 5316) * ((50 * l) / 17719) + (l / 5670) * ((43 * l) / 15238)
        l = l - ((30 - j) / 15) * ((17719 * j) / 50) - (j / 16) * ((15238 * j) / 43) + 29
        val month = (24 * l) / 709
        val day = l - (709 * month) / 24
        val year = 30 * n + j - 30
        return intArrayOf(year, month, day)
    }

    /** The Islamic date of a civil day, moved by [adjustDays] for the sighting. */
    fun forGregorian(year: Int, month: Int, day: Int, adjustDays: Int): IntArray =
        fromJulianDay(julianDayNumber(year, month, day) + adjustDays)

    /**
     * Today's date as the app prints it — `4 جمادی الاول 1448ھ`.
     *
     * This is the plate's fallback: normally the app publishes four hundred days
     * of its own lunar calendar (see `PrayerController`), because that calendar
     * reads the moon for the reader's own town and only it can agree with the
     * in-app card to the day. The table here covers a phone that has not had the
     * app opened for over a year.
     */
    fun label(now: Long, adjustDays: Int): String {
        val calendar = Calendar.getInstance(TimeZone.getDefault())
        calendar.timeInMillis = now
        val date = forGregorian(
            calendar.get(Calendar.YEAR),
            calendar.get(Calendar.MONTH) + 1,
            calendar.get(Calendar.DAY_OF_MONTH),
            adjustDays,
        )
        val monthName = monthsUrdu[(date[1] - 1).coerceIn(0, 11)]
        return "%d %s %dھ".format(Locale.ROOT, date[2], monthName, date[0])
    }
}
