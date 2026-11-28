import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await auth.load(); // restore the signed-in account before the first frame
  runApp(const DhanApp());
}

/* ═══════════════════════════════════════════════════════════════
   DHA'N (ظعن) – social travel discovery & planning
   Single-file preview build (will be split into modules later).
   ═══════════════════════════════════════════════════════════════ */

/* ───────────────────────── THEMING ─────────────────────────
   Two themes the user can switch between (palette icon):
   • Festive  – light, sunny, playful
   • Midnight – dark, cinematic
*/

enum ThemeKind { festive, midnight }

final ValueNotifier<ThemeKind> themeKind = ValueNotifier(ThemeKind.midnight);

class DhanColors extends ThemeExtension<DhanColors> {
  final Color bg, surface, surface2, text, muted, line, accent, onAccent, accent2, star;
  final TextStyle heading;

  const DhanColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.text,
    required this.muted,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.accent2,
    required this.star,
    required this.heading,
  });

  @override
  DhanColors copyWith() => this;

  @override
  DhanColors lerp(ThemeExtension<DhanColors>? other, double t) {
    if (other is! DhanColors) return this;
    return DhanColors(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accent2: Color.lerp(accent2, other.accent2, t)!,
      star: Color.lerp(star, other.star, t)!,
      heading: t < 0.5 ? heading : other.heading,
    );
  }
}

extension Ctx on BuildContext {
  DhanColors get c => Theme.of(this).extension<DhanColors>()!;
  TextStyle h(double size, {Color? color, FontWeight? w}) => c.heading.copyWith(
        fontSize: size,
        color: color ?? c.text,
        fontWeight: w ?? FontWeight.w700,
      );
}

const kWhite = Colors.white;
const kWhite80 = Color(0xCCFFFFFF);

ThemeData buildTheme(ThemeKind kind) {
  final dark = kind == ThemeKind.midnight;

  final colors = dark
      ? DhanColors(
          bg: const Color(0xFF001524), // Ink Black
          surface: const Color(0xFF0A2236),
          surface2: const Color(0xFF123347),
          text: const Color(0xFFFFECD1), // Papaya Whip
          muted: const Color(0xFF8FA9B3),
          line: const Color(0x1FFFECD1),
          accent: const Color(0xFFFF7D00), // vivid orange
          onAccent: const Color(0xFF001524),
          accent2: const Color(0xFF15616D), // Stormy Teal
          star: const Color(0xFFFFA640),
          heading: isAr
              ? GoogleFonts.amiri(fontWeight: FontWeight.w700)
              : GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700),
        )
      : DhanColors(
          bg: const Color(0xFFFFECD1), // Papaya Whip
          surface: const Color(0xFFFFF8EE),
          surface2: const Color(0xFFF8DDB8),
          text: const Color(0xFF001524),
          muted: const Color(0xFF5E747D),
          line: const Color(0x1F001524),
          accent: const Color(0xFF15616D), // Stormy Teal
          onAccent: const Color(0xFFFFECD1),
          accent2: const Color(0xFFFF7D00), // vivid orange
          star: const Color(0xFFFF7D00),
          heading: isAr
              ? GoogleFonts.cairo(fontWeight: FontWeight.w700)
              : GoogleFonts.outfit(fontWeight: FontWeight.w700),
        );

  final base = ThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    useMaterial3: true,
  );
  // body text: the platform font in English, Cairo for Arabic
  final textTheme = base.textTheme.apply(
    bodyColor: colors.text,
    displayColor: colors.text,
    fontFamily: isAr ? GoogleFonts.cairo().fontFamily : null,
  );

  return base.copyWith(
    scaffoldBackgroundColor: colors.bg,
    textTheme: textTheme,
    colorScheme: base.colorScheme.copyWith(
      primary: colors.accent,
      secondary: colors.accent2,
      surface: colors.surface,
      onSurface: colors.text,
    ),
    splashFactory: NoSplash.splashFactory,
    extensions: [colors],
  );
}

class DhanApp extends StatelessWidget {
  const DhanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([themeKind, appLang]),
      builder: (_, _) => MaterialApp(
        title: "DHA'N",
        debugShowCheckedModeBanner: false,
        theme: buildTheme(themeKind.value),
        // Arabic turns the whole app right-to-left
        locale: Locale(appLang.value),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        // rebuild every screen in the new language, staying on the same tab
        home: AuthGate(key: ValueKey(appLang.value)),
      ),
    );
  }
}

/* ───────────────────────── LANGUAGE (English · العربية) ─────────────────────────
   English is the base language; everything visible goes through tr(), so switching
   to Arabic swaps the words and MaterialApp flips the layout right-to-left.
   Place names, descriptions and reviews stay as written. */

final ValueNotifier<String> appLang = ValueNotifier('en');

bool get isAr => appLang.value == 'ar';

/// Translates a fixed English UI string (returns it unchanged in English)
String tr(String en) => isAr ? (_ar[en] ?? en) : en;

/// Arabic number agreement: 1 مكان · 2 مكانان · 3–10 أماكن · 11+ مكانًا
String _arCount(int n, String one, String two, String few, String many) =>
    n == 1 ? '$one واحد' : n == 2 ? two : (n >= 3 && n <= 10) ? '$n $few' : '$n $many';

String nPlaces(int n, {bool caps = false}) {
  if (isAr) return _arCount(n, 'مكان', 'مكانان', 'أماكن', 'مكانًا');
  final s = '$n ${n == 1 ? 'place' : 'places'}';
  return caps ? s.toUpperCase() : s;
}

String nReviews(int n) => isAr ? '${compact(n)} تقييم' : '${compact(n)} reviews';

/// "3h", "2d", "1w", "1mo", "now" → "3 س", "2 ي", "1 أ", "1 ش", "الآن" in Arabic
String ago(String when) {
  if (!isAr) return when;
  if (when == 'now') return tr('now');
  final m = RegExp(r'^(\d+)\s*(mo|m|h|d|w)$').firstMatch(when);
  if (m == null) return when;
  const unit = {'m': 'د', 'h': 'س', 'd': 'ي', 'w': 'أ', 'mo': 'ش'};
  return '${m.group(1)} ${unit[m.group(2)]}';
}

/// Country name in the current language
String cn(String country) => isAr ? (_arCountries[country] ?? country) : country;

/// "City, Country" with the country translated
String loc(Place p) => isAr ? '${p.city}، ${cn(p.country)}' : '${p.city}, ${p.country}';

const _ar = <String, String>{
  // app & navigation
  "Home": "الرئيسية",
  "Explore": "استكشف",
  "Trips": "الرحلات",
  "Profile": "حسابي",
  "DHA'N picks": "اختيارات ظَعَنَ",
  "Recommended by DHA'N": "يوصي به ظَعَنَ",
  "About DHA'N": "عن ظَعَنَ",
  // accounts
  "Every journey starts with a place": "كل رحلة تبدأ بمكان",
  "Discover places, rate them like a critic and plan trips with travelers you trust.": "اكتشف الأماكن، قيّمها كناقد محترف، وخطّط رحلاتك مع مسافرين تثق بهم.",
  "Create account": "إنشاء حساب",
  "I already have an account": "لدي حساب بالفعل",
  "Explore without an account": "تصفّح بدون حساب",
  "Browsing without an account": "تتصفح بدون حساب",
  "By continuing you agree to our Terms and Privacy Policy.": "بالمتابعة فإنك توافق على الشروط وسياسة الخصوصية.",
  "Welcome back": "أهلًا بعودتك",
  "Log in to pick up your journeys where you left them.": "سجّل دخولك لتكمل رحلاتك من حيث توقفت.",
  "Email or username": "البريد الإلكتروني أو اسم المستخدم",
  "Password": "كلمة المرور",
  "Show password": "إظهار كلمة المرور",
  "Hide password": "إخفاء كلمة المرور",
  "Forgot password?": "نسيت كلمة المرور؟",
  "Password reset by email is coming soon": "استعادة كلمة المرور عبر البريد قريبًا",
  "Log in": "تسجيل الدخول",
  "New to DHA'N?": "جديد على ظَعَنَ؟",
  "Enter your email or username": "أدخل بريدك الإلكتروني أو اسم المستخدم",
  "Enter your password": "أدخل كلمة المرور",
  "Wrong email, username or password": "البيانات غير صحيحة، تأكد من البريد أو اسم المستخدم وكلمة المرور",
  "Create your account": "أنشئ حسابك",
  "Join travelers sharing the places worth the trip.": "انضم لمسافرين يشاركون الأماكن التي تستحق الرحلة.",
  "Full name": "الاسم الكامل",
  "Username": "اسم المستخدم",
  "Email": "البريد الإلكتروني",
  "Enter your name": "أدخل اسمك",
  "3–20 characters: letters, numbers, dot or underscore": "من 3 إلى 20 خانة: حروف إنجليزية أو أرقام أو نقطة أو _",
  "This username is taken": "اسم المستخدم مستخدم مسبقًا",
  "Enter a valid email": "أدخل بريدًا إلكترونيًا صحيحًا",
  "An account with this email already exists": "يوجد حساب بهذا البريد مسبقًا",
  "Use at least 8 characters": "استخدم 8 خانات على الأقل",
  "Weak": "ضعيفة",
  "Fair": "متوسطة",
  "Strong": "قوية",
  "I agree to the Terms of Service and Privacy Policy": "أوافق على شروط الخدمة وسياسة الخصوصية",
  "Already have an account?": "لديك حساب؟",
  "Log out": "تسجيل الخروج",
  "Log out?": "تسجيل الخروج؟",
  "You can log back in any time with your email or username.": "يمكنك العودة في أي وقت ببريدك الإلكتروني أو اسم المستخدم.",
  "On DHA'N": "على ظَعَنَ",
  "on DHA'N": "على ظَعَنَ",
  "FOUNDER OF DHA'N": "مؤسس ظَعَنَ",
  "Good morning": "صباح الخير",
  "Good afternoon": "مساء الخير",
  "Good evening": "مساء الخير",
  // categories & collections
  "Attractions": "معالم سياحية",
  "Attraction": "معلم سياحي",
  "Historical Places": "أماكن تاريخية",
  "Historical": "تاريخي",
  "Hidden Gems": "جواهر مخفية",
  "Hidden gem": "جوهرة مخفية",
  "Hidden gems": "جواهر مخفية",
  "Restaurants": "مطاعم",
  "Restaurant": "مطعم",
  "Places to Stay": "أماكن الإقامة",
  "Stay": "إقامة",
  "UNESCO": "يونسكو",
  "UNESCO World Heritage": "تراث اليونسكو العالمي",
  "Beaches": "شواطئ",
  "Best beaches": "أجمل الشواطئ",
  "Hiking": "هايكنج",
  "Hiking & trails": "هايكنج ومسارات",
  "Family": "عائلي",
  "Family days out": "نزهات عائلية",
  "Free": "مجاني",
  "Free to visit": "زيارة مجانية",
  "Mosques & Islamic heritage": "مساجد وتراث إسلامي",
  // continents
  "Africa": "أفريقيا",
  "Asia": "آسيا",
  "Europe": "أوروبا",
  "North America": "أمريكا الشمالية",
  "South America": "أمريكا الجنوبية",
  "Oceania": "أوقيانوسيا",
  // halal
  "HALAL": "حلال",
  "Halal restaurants": "مطاعم حلال",
  "Halal only": "حلال فقط",
  "✓ Halal only": "✓ حلال فقط",
  "Halal spots": "أماكن حلال",
  "Reported as halal by the community. Please confirm with the restaurant on arrival.":
      "أفاد المجتمع بأنه حلال. يُرجى التأكد من المطعم عند الوصول.",
  // home & feed
  "Following": "المتابَعة",
  "Follow": "متابعة",
  "Followers": "متابِع",
  "For you": "لك",
  "Top rated": "الأعلى تقييمًا",
  "See all": "عرض الكل",
  "See all ": "عرض الكل ",
  "Nothing here yet": "لا يوجد شيء بعد",
  "Follow travelers to see the places they visit and review.":
      "تابع المسافرين لترى الأماكن التي يزورونها ويقيّمونها.",
  "People you follow": "أشخاص تتابعهم",
  "Travelers to follow": "مسافرون قد تهتم بمتابعتهم",
  "Trending now": "الأكثر رواجًا الآن",
  "Trending": "رائج",
  "Best places to stay": "أفضل أماكن الإقامة",
  "Historical places": "أماكن تاريخية",
  " visited and reviewed": " زار المكان وقيّمه",
  "Google Maps": "خرائط Google",
  "Open in Google Maps": "افتح في خرائط Google",
  "Could not open Google Maps": "تعذّر فتح خرائط Google",
  "Liked by ": "أعجب به ",
  "Suggested by": "اقترحه",
  "Suggested by travelers": "اقتراحات المسافرين",
  "Notifications": "الإشعارات",
  // explore & search
  "Search places, cities or ideas like \"halal\"": "ابحث عن أماكن أو مدن أو أفكار مثل \"حلال\"",
  "COUNTRIES": "الدول",
  "CITIES": "المدن",
  "No places found": "لم يتم العثور على أماكن",
  "Try another name, city or category.": "جرّب اسمًا أو مدينة أو فئة أخرى.",
  "Top Countries": "أبرز الدول",
  "All countries": "كل الدول",
  "Everywhere": "كل مكان",
  "Explore by region": "استكشف حسب المنطقة",
  "Top Cities": "أبرز المدن",
  "Where to eat": "أين تأكل",
  "Popular travel lists": "قوائم سفر رائجة",
  "All": "الكل",
  "All places": "كل الأماكن",
  "Show more": "عرض المزيد",
  // filters & sorting
  "Country": "الدولة",
  "City": "المدينة",
  "Cities": "المدن",
  "All cities": "كل المدن",
  "Any city": "أي مدينة",
  "Sort by": "ترتيب حسب",
  "Filters": "الفلاتر",
  "RATING": "التقييم",
  "PRICE": "السعر",
  "Any": "أي",
  "Show results": "عرض النتائج",
  "Search": "بحث",
  "Clear": "مسح",
  "Clear filters": "مسح الفلاتر",
  "Popular": "الأشهر",
  "Most reviewed": "الأكثر تقييمًا",
  "A–Z": "أ–ي",
  "Most places": "الأكثر أماكن",
  "Nothing matches": "لا توجد نتائج",
  "Try another category or remove a filter.": "جرّب فئة أخرى أو أزل أحد الفلاتر.",
  "Try another country or remove a filter.": "جرّب دولة أخرى أو أزل أحد الفلاتر.",
  "PLACE": "مكان",
  "PLACES": "أماكن",
  // country & city pages
  "Countries": "الدول",
  "Search all countries": "ابحث في كل الدول",
  "No country found": "لم يتم العثور على دولة",
  "Check the spelling and try again.": "تحقق من الكتابة وحاول مرة أخرى.",
  "Check the spelling.": "تحقق من الكتابة.",
  "Places": "أماكن",
  "Avg rating": "متوسط التقييم",
  "Browse": "تصفّح",
  "Top picks": "أفضل الاختيارات",
  "No places added yet": "لم تُضَف أماكن بعد",
  "Places coming soon": "الأماكن قريبًا",
  "Travelers have not added places here yet.": "لم يُضف المسافرون أماكن هنا بعد.",
  "Plan a trip to": "خطط لرحلة إلى",
  // place page
  "Add to trip": "أضف إلى رحلة",
  "Add to list": "أضف إلى قائمة",
  "Mark visited": "زرته",
  "Visited": "تمت الزيارة",
  "Add favorite": "أضف للمفضلة",
  "Favorite": "مفضّل",
  "Reviews": "التقييمات",
  "Write a review": "اكتب تقييمًا",
  "No reviews yet": "لا توجد تقييمات بعد",
  "Be the first to share your experience.": "كن أول من يشارك تجربته.",
  "Recommends": "يوصي به",
  "Does not recommend": "لا يوصي به",
  // posting & reviewing
  "Share your experience": "شارك تجربتك",
  "Share your experience…": "شارك تجربتك…",
  "Review": "قيّم",
  "I recommend this place": "أوصي بهذا المكان",
  "Share": "مشاركة",
  "Post review": "نشر التقييم",
  "Tap the stars to rate this place first": "اضغط على النجوم لتقييم المكان أولًا",
  "Shared with the community": "تمت المشاركة مع المجتمع",
  "Review posted": "تم نشر التقييم",
  "Share an experience": "شارك تجربة",
  "Post to the community feed": "انشر في صفحة المجتمع",
  "Where were you?": "أين كنت؟",
  "Rate a place you visited": "قيّم مكانًا زرته",
  "Which place?": "أي مكان؟",
  "All places ": "كل الأماكن ",
  // trips
  "My Trips": "رحلاتي",
  "Plans you are building. Travel lists live in your profile.":
      "خططك التي تبنيها. قوائم السفر موجودة في حسابك.",
  "No trips yet": "لا توجد رحلات بعد",
  "Plan your first trip and add places from Explore.": "خطط لرحلتك الأولى وأضف أماكن من الاستكشاف.",
  "Plan a new trip": "خطط لرحلة جديدة",
  "Plan a trip": "خطط لرحلة",
  "Build an itinerary": "ابنِ خط سير",
  "ITINERARY": "خط السير",
  "Press and hold a place, then drag to reorder.": "اضغط مطولًا على المكان ثم اسحبه لتغيير الترتيب.",
  "Nothing planned yet": "لا يوجد شيء مخطط بعد",
  "Add places from Explore to build your itinerary.": "أضف أماكن من الاستكشاف لبناء خط سيرك.",
  "Add a place": "أضف مكانًا",
  "Add to": "أضف إلى",
  "Added": "تمت إضافة",
  "Added to": "تمت الإضافة إلى",
  "Already in": "موجود مسبقًا في",
  "Already in this trip": "موجود مسبقًا في هذه الرحلة",
  "Already in this list": "موجود مسبقًا في هذه القائمة",
  "Add to a trip": "أضف إلى رحلة",
  "New trip": "رحلة جديدة",
  "Edit trip": "تعديل الرحلة",
  "Name, destination and dates": "الاسم والوجهة والتواريخ",
  "Grow your itinerary": "وسّع خط سيرك",
  "Delete trip": "حذف الرحلة",
  "Remove it and its itinerary": "احذفها مع خط سيرها",
  "Delete trip?": "حذف الرحلة؟",
  "Cancel": "إلغاء",
  "Delete": "حذف",
  "Trip deleted": "تم حذف الرحلة",
  "NAME": "الاسم",
  "Trip name": "اسم الرحلة",
  "DESTINATION": "الوجهة",
  "DATES": "التواريخ",
  "Dates not set": "لم تُحدَّد التواريخ",
  "Save changes": "حفظ التغييرات",
  "Choose a country": "اختر دولة",
  "WHERE TO?": "إلى أين؟",
  "CITY": "المدينة",
  "WHAT ARE YOU LOOKING FOR?": "عن ماذا تبحث؟",
  "pick one or more": "اختر واحدًا أو أكثر",
  "BUDGET": "الميزانية",
  "restaurants and stays": "المطاعم والإقامة",
  "FOOD": "الطعام",
  "for restaurants": "للمطاعم",
  "MINIMUM RATING": "أدنى تقييم",
  "RECOMMENDED BY": "يوصي به",
  "Everyone": "الجميع",
  "Travelers": "المسافرون",
  "TRIP DETAILS": "تفاصيل الرحلة",
  "Trip name (optional)": "اسم الرحلة (اختياري)",
  "Pick dates (optional)": "اختر التواريخ (اختياري)",
  "MATCHING PLACES": "الأماكن المطابقة",
  "Clear all": "مسح الكل",
  "Select all": "تحديد الكل",
  "Pick a country first": "اختر دولة أولًا",
  "No places match yet": "لا توجد أماكن مطابقة بعد",
  "Choose a country first": "اختر دولة أولًا",
  "Trip created": "تم إنشاء الرحلة",
  "Create trip": "إنشاء الرحلة",
  // lists
  "New travel list": "قائمة سفر جديدة",
  "New list": "قائمة جديدة",
  "Curate places to share": "اجمع أماكن لمشاركتها",
  "A collection of places to share. Different from a trip plan.":
      "مجموعة أماكن للمشاركة، تختلف عن خطة الرحلة.",
  "List name (e.g. Best coffee in the world)": "اسم القائمة (مثلًا: أفضل قهوة في العالم)",
  "Create list": "إنشاء القائمة",
  "List created. Open it from your profile to add places.": "تم إنشاء القائمة. افتحها من حسابك لإضافة أماكن.",
  "Add to a travel list": "أضف إلى قائمة سفر",
  "Share with the community": "شارك مع المجتمع",
  "This list is empty": "هذه القائمة فارغة",
  "Add to this list": "أضف إلى هذه القائمة",
  "Save a copy to my lists": "احفظ نسخة في قوائمي",
  "Saved to your lists": "تم الحفظ في قوائمك",
  "shared": "مشتركة",
  "private": "خاصة",
  "by": "بواسطة",
  // profile
  "Favorite countries": "الدول المفضلة",
  "FAVORITE COUNTRIES": "الدول المفضلة",
  "Search countries": "ابحث عن دولة",
  "RECENT EXPERIENCES": "أحدث التجارب",
  "No experiences yet": "لا توجد تجارب بعد",
  "Nothing shared so far.": "لم تتم مشاركة شيء حتى الآن.",
  "Experiences": "تجارب",
  "Favorites": "المفضلة",
  "Edit profile": "تعديل الحساب",
  "Profile link copied": "تم نسخ رابط الحساب",
  "Profile updated": "تم تحديث الحساب",
  "Edit": "تعديل",
  "Name": "الاسم",
  "Bio": "نبذة",
  "Save": "حفظ",
  // settings
  "Appearance": "المظهر",
  "Festive or Midnight theme": "سمة احتفالية أو ليلية",
  "Choose how DHA'N looks. You can change it any time.": "اختر شكل ظَعَنَ. يمكنك تغييره في أي وقت.",
  "Festive": "احتفالية",
  "Light, sunny and playful": "فاتحة ومشمسة ومرحة",
  "Midnight": "ليلية",
  "Dark, cinematic and refined": "داكنة وسينمائية وأنيقة",
  "Language": "اللغة",
  "Privacy": "الخصوصية",
  "Your profile is public": "حسابك عام",
  "Version 1.0 · Social travel discovery & planning": "الإصدار 1.0 · اكتشاف السفر والتخطيط الاجتماعي",
  "Accept": "قبول",
  "started following you": "بدأ بمتابعتك",
  "liked your review of Kinkaku-ji": "أعجبه تقييمك لـ Kinkaku-ji",
  "added Fushimi Inari Shrine to her list": "أضافت Fushimi Inari Shrine إلى قائمتها",
  "commented on your experience at Hegra": "علّق على تجربتك في الحِجر",
  "Your rating": "تقييمك",
  "Not rated yet": "لم تقيّمها بعد",
  "Cities visited": "مدن زرتها",
  "Friends who've been": "أصدقاء زاروها",
  "None of your friends yet": "لم يزرها أصدقاؤك بعد",
  "When people you follow review places here, they appear here.": "عندما يقيّم من تتابعهم أماكن هنا، سيظهرون هنا.",
  "Open": "افتح",
  "Change your name and bio": "غيّر اسمك ونبذتك",
  "Name, bio and favorite countries": "الاسم والنبذة والدول المفضلة",
  "Add a country": "أضف دولة",
  "Choose up to 4 countries": "اختر حتى 4 دول",
  "Copy profile link": "نسخ رابط الحساب",
  "Where you've been": "الأماكن التي زرتها",
  "Edit review": "تعديل التقييم",
  "Rating, text, photo and visit date": "التقييم والنص والصورة وتاريخ الزيارة",
  "Delete review": "حذف التقييم",
  "Delete review?": "حذف التقييم؟",
  "Also removes it from the community feed": "يحذفه أيضًا من صفحة المجتمع",
  "Review deleted": "تم حذف التقييم",
  "Review updated": "تم تحديث التقييم",
  "WHEN DID YOU VISIT?": "متى زرته؟",
  "Add the month you visited": "أضف شهر زيارتك",
  "Rate a place, add your photo and share it": "قيّم مكانًا وأضف صورتك وشاركه",
  "WHICH PLACE?": "أي مكان؟",
  "Tap to rate": "اضغط للتقييم",
  "Terrible": "سيئ جدًا",
  "Poor": "ضعيف",
  "Okay": "مقبول",
  "Good": "جيد",
  "Excellent": "ممتاز",
  "YOUR REVIEW": "تقييمك المكتوب",
  "What did you love? Any tips for other travelers?": "ماذا أعجبك؟ هل لديك نصائح للمسافرين؟",
  "Shown with your review": "يظهر مع تقييمك",
  "Share to the community feed": "شارك في صفحة المجتمع",
  "Your followers will see it on Home": "سيراه متابعوك في الرئيسية",
  "Review posted and shared": "تم نشر التقييم ومشاركته",
  "No visited places yet": "لا توجد أماكن تمت زيارتها بعد",
  "Mark places you have been to.": "حدّد الأماكن التي زرتها.",
  "Nothing saved yet": "لا يوجد شيء محفوظ بعد",
  "Tap the bookmark on any place.": "اضغط على علامة الحفظ في أي مكان.",
  "No favorites yet": "لا توجد مفضلات بعد",
  "Tap \"Add favorite\" on places you love.": "اضغط \"أضف للمفضلة\" على الأماكن التي تحبها.",
  "Write your first review from the + button.": "اكتب أول تقييم لك من زر +.",
  "Choose from gallery": "اختر من المعرض",
  "Pick a photo you took": "اختر صورة التقطتها",
  "Take a photo": "التقط صورة",
  "Use your camera": "استخدم الكاميرا",
  "Could not open your photos": "تعذّر فتح الصور",
  "Choose a place first": "اختر مكانًا أولًا",
  "WHERE WERE YOU?": "أين كنت؟",
  "Search a place, city or country": "ابحث عن مكان أو مدينة أو دولة",
  "POPULAR PLACES": "أماكن شائعة",
  "Change": "تغيير",
  "PHOTOS": "الصور",
  "Add your photo": "أضف صورتك",
  "Optional": "اختياري",
  "Your photo": "صورتك",
  "Place photo": "صورة المكان",
  "Your photo shows first; the place photo stays in the post too.": "تظهر صورتك أولًا، وتبقى صورة المكان في المنشور أيضًا.",
  "YOUR RATING": "تقييمك",
  "YOUR STORY": "تجربتك",
  "Traveler photos": "صور المسافرين",
  "Saved": "المحفوظة",
  "Lists": "القوائم",
  "Then fine-tune what you want and choose the places for your trip.": "ثم حدّد ما تريده بدقة واختر أماكن رحلتك.",
  "now": "الآن",
};

const _arCountries = <String, String>{
  'Afghanistan': 'أفغانستان', 'Albania': 'ألبانيا', 'Algeria': 'الجزائر', 'Andorra': 'أندورا',
  'Angola': 'أنغولا', 'Antigua and Barbuda': 'أنتيغوا وباربودا', 'Argentina': 'الأرجنتين',
  'Armenia': 'أرمينيا', 'Australia': 'أستراليا', 'Austria': 'النمسا', 'Azerbaijan': 'أذربيجان',
  'Bahamas': 'جزر البهاما', 'Bahrain': 'البحرين', 'Bangladesh': 'بنغلاديش', 'Barbados': 'باربادوس',
  'Belarus': 'بيلاروسيا', 'Belgium': 'بلجيكا', 'Belize': 'بليز', 'Benin': 'بنين', 'Bhutan': 'بوتان',
  'Bolivia': 'بوليفيا', 'Bosnia and Herzegovina': 'البوسنة والهرسك', 'Botswana': 'بوتسوانا',
  'Brazil': 'البرازيل', 'Brunei': 'بروناي', 'Bulgaria': 'بلغاريا', 'Burkina Faso': 'بوركينا فاسو',
  'Burundi': 'بوروندي', 'Cambodia': 'كمبوديا', 'Cameroon': 'الكاميرون', 'Canada': 'كندا',
  'Cape Verde': 'الرأس الأخضر', 'Central African Republic': 'جمهورية أفريقيا الوسطى', 'Chad': 'تشاد',
  'Chile': 'تشيلي', 'China': 'الصين', 'Colombia': 'كولومبيا', 'Comoros': 'جزر القمر',
  'Costa Rica': 'كوستاريكا', 'Croatia': 'كرواتيا', 'Cuba': 'كوبا', 'Cyprus': 'قبرص',
  'Czechia': 'التشيك', 'DR Congo': 'الكونغو الديمقراطية', 'Denmark': 'الدنمارك', 'Djibouti': 'جيبوتي',
  'Dominica': 'دومينيكا', 'Dominican Republic': 'جمهورية الدومينيكان', 'East Timor': 'تيمور الشرقية',
  'Ecuador': 'الإكوادور', 'Egypt': 'مصر', 'El Salvador': 'السلفادور', 'Equatorial Guinea': 'غينيا الاستوائية',
  'Eritrea': 'إريتريا', 'Estonia': 'إستونيا', 'Eswatini': 'إسواتيني', 'Ethiopia': 'إثيوبيا', 'Fiji': 'فيجي',
  'Finland': 'فنلندا', 'France': 'فرنسا', 'Gabon': 'الغابون', 'Gambia': 'غامبيا', 'Georgia': 'جورجيا',
  'Germany': 'ألمانيا', 'Ghana': 'غانا', 'Greece': 'اليونان', 'Grenada': 'غرينادا', 'Guatemala': 'غواتيمالا',
  'Guinea': 'غينيا', 'Guinea-Bissau': 'غينيا بيساو', 'Guyana': 'غيانا', 'Haiti': 'هايتي',
  'Honduras': 'هندوراس', 'Hungary': 'المجر', 'Iceland': 'آيسلندا', 'India': 'الهند', 'Indonesia': 'إندونيسيا',
  'Iran': 'إيران', 'Iraq': 'العراق', 'Ireland': 'أيرلندا', 'Italy': 'إيطاليا', 'Ivory Coast': 'ساحل العاج',
  'Jamaica': 'جامايكا', 'Japan': 'اليابان', 'Jordan': 'الأردن', 'Kazakhstan': 'كازاخستان', 'Kenya': 'كينيا',
  'Kiribati': 'كيريباتي', 'Kuwait': 'الكويت', 'Kyrgyzstan': 'قيرغيزستان', 'Laos': 'لاوس', 'Latvia': 'لاتفيا',
  'Lebanon': 'لبنان', 'Lesotho': 'ليسوتو', 'Liberia': 'ليبيريا', 'Libya': 'ليبيا', 'Liechtenstein': 'ليختنشتاين',
  'Lithuania': 'ليتوانيا', 'Luxembourg': 'لوكسمبورغ', 'Madagascar': 'مدغشقر', 'Malawi': 'مالاوي',
  'Malaysia': 'ماليزيا', 'Maldives': 'جزر المالديف', 'Mali': 'مالي', 'Malta': 'مالطا',
  'Marshall Islands': 'جزر مارشال', 'Mauritania': 'موريتانيا', 'Mauritius': 'موريشيوس', 'Mexico': 'المكسيك',
  'Micronesia': 'ميكرونيزيا', 'Moldova': 'مولدوفا', 'Monaco': 'موناكو', 'Mongolia': 'منغوليا',
  'Montenegro': 'الجبل الأسود', 'Morocco': 'المغرب', 'Mozambique': 'موزمبيق', 'Myanmar': 'ميانمار',
  'Namibia': 'ناميبيا', 'Nauru': 'ناورو', 'Nepal': 'نيبال', 'Netherlands': 'هولندا', 'New Zealand': 'نيوزيلندا',
  'Nicaragua': 'نيكاراغوا', 'Niger': 'النيجر', 'Nigeria': 'نيجيريا', 'North Korea': 'كوريا الشمالية',
  'North Macedonia': 'مقدونيا الشمالية', 'Norway': 'النرويج', 'Oman': 'عُمان', 'Pakistan': 'باكستان',
  'Palau': 'بالاو', 'Palestine': 'فلسطين', 'Panama': 'بنما', 'Papua New Guinea': 'بابوا غينيا الجديدة',
  'Paraguay': 'باراغواي', 'Peru': 'بيرو', 'Philippines': 'الفلبين', 'Poland': 'بولندا', 'Portugal': 'البرتغال',
  'Qatar': 'قطر', 'Republic of the Congo': 'جمهورية الكونغو', 'Romania': 'رومانيا', 'Russia': 'روسيا',
  'Rwanda': 'رواندا', 'Saint Kitts and Nevis': 'سانت كيتس ونيفيس', 'Saint Lucia': 'سانت لوسيا',
  'Saint Vincent and the Grenadines': 'سانت فنسنت والغرينادين', 'Samoa': 'ساموا', 'San Marino': 'سان مارينو',
  'Saudi Arabia': 'السعودية', 'Senegal': 'السنغال', 'Serbia': 'صربيا', 'Seychelles': 'سيشل',
  'Sierra Leone': 'سيراليون', 'Singapore': 'سنغافورة', 'Slovakia': 'سلوفاكيا', 'Slovenia': 'سلوفينيا',
  'Solomon Islands': 'جزر سليمان', 'Somalia': 'الصومال', 'South Africa': 'جنوب أفريقيا',
  'South Korea': 'كوريا الجنوبية', 'South Sudan': 'جنوب السودان', 'Spain': 'إسبانيا', 'Sri Lanka': 'سريلانكا',
  'Sudan': 'السودان', 'Suriname': 'سورينام', 'Sweden': 'السويد', 'Switzerland': 'سويسرا', 'Syria': 'سوريا',
  'São Tomé and Príncipe': 'ساو تومي وبرينسيب', 'Taiwan': 'تايوان', 'Tajikistan': 'طاجيكستان',
  'Tanzania': 'تنزانيا', 'Thailand': 'تايلاند', 'Togo': 'توغو', 'Tonga': 'تونغا',
  'Trinidad and Tobago': 'ترينيداد وتوباغو', 'Tunisia': 'تونس', 'Turkey': 'تركيا',
  'Turkmenistan': 'تركمانستان', 'Tuvalu': 'توفالو', 'Uganda': 'أوغندا', 'Ukraine': 'أوكرانيا',
  'United Arab Emirates': 'الإمارات', 'United Kingdom': 'المملكة المتحدة', 'United States': 'الولايات المتحدة',
  'Uruguay': 'الأوروغواي', 'Uzbekistan': 'أوزبكستان', 'Vanuatu': 'فانواتو', 'Vatican City': 'الفاتيكان',
  'Venezuela': 'فنزويلا', 'Vietnam': 'فيتنام', 'Yemen': 'اليمن', 'Zambia': 'زامبيا', 'Zimbabwe': 'زيمبابوي',
};

/* ───────────────────────── DATA MODELS ───────────────────────── */

enum Cat { attraction, historical, gem, restaurant, stay }

Map<Cat, String> get catPlural => {for (final e in _catPluralEn.entries) e.key: tr(e.value)};
const _catPluralEn = {
  Cat.attraction: 'Attractions',
  Cat.historical: 'Historical Places',
  Cat.gem: 'Hidden Gems',
  Cat.restaurant: 'Restaurants',
  Cat.stay: 'Places to Stay',
};
Map<Cat, String> get catSingular => {for (final e in _catSingularEn.entries) e.key: tr(e.value)};
const _catSingularEn = {
  Cat.attraction: 'Attraction',
  Cat.historical: 'Historical',
  Cat.gem: 'Hidden gem',
  Cat.restaurant: 'Restaurant',
  Cat.stay: 'Stay',
};
const catIcon = {
  Cat.attraction: Icons.local_activity_rounded,
  Cat.historical: Icons.account_balance_rounded,
  Cat.gem: Icons.diamond_outlined,
  Cat.restaurant: Icons.restaurant_rounded,
  Cat.stay: Icons.hotel_rounded,
};

class Place {
  final String id, name, city, country, img, blurb, price;
  final bool halal;
  final Cat cat;
  final double rating;
  final int reviews;
  final List<String> tags;
  const Place({
    required this.id,
    required this.name,
    required this.city,
    required this.country,
    required this.cat,
    required this.img,
    required this.rating,
    required this.reviews,
    required this.blurb,
    this.price = '',
    this.halal = false,
    this.tags = const [],
  });
}

class Country {
  final String name, iso, continent;
  const Country(this.name, this.iso, this.continent);
  String get flag => String.fromCharCodes(iso.codeUnits.map((c) => 0x1F1E6 + c - 65));
}

class City {
  final String name, country, img, blurb;
  const City(this.name, this.country, this.img, this.blurb);
}

class Review {
  final String user, placeId, text, when;
  final int stars;
  final bool recommended;
  /// Local path of a photo the traveler attached
  final String? photo;
  /// Month the traveler visited (day is ignored)
  final DateTime? visited;
  const Review(this.user, this.placeId, this.stars, this.text, this.when,
      {this.recommended = true, this.photo, this.visited});
}

class TravelerUser {
  final String name, home, bio;
  final int followers;
  final List<String> favs;
  const TravelerUser(this.name, this.home, this.bio, this.followers, this.favs);

  /// Countries of their favourite cities, in order, without repeats
  List<String> get favCountries =>
      {for (final c in favs) cityByName(c).country}.toList();
}

class Post {
  final String user, placeId, text, when;
  final int stars, likes;
  /// Local path of a photo the traveler attached (the place photo is always kept too)
  final String? photo;
  const Post(this.user, this.placeId, this.stars, this.text, this.when, this.likes, {this.photo});
}

class Trip {
  String name, city, dates;
  final List<Place> places;
  Trip({required this.name, required this.city, required this.dates, required this.places});
}

class TravelList {
  String title;
  final String author;
  final int likes;
  bool isPublic;
  final List<Place> places;
  TravelList(this.title, this.places,
      {this.author = 'Mohammed', this.likes = 0, this.isPublic = true});
}

const _basePlaces = <Place>[
  // ── Landmarks & attractions
  Place(
    id: 'fushimi', name: 'Fushimi Inari Shrine', city: 'Kyoto', country: 'Japan',
    cat: Cat.historical, img: 'Fushimi_Inari-taisha', rating: 4.8, reviews: 12840,
    blurb: 'Thousands of vermilion torii gates wind up the sacred Mount Inari. Go at sunrise and the trail is almost yours alone.',
    tags: ['Hiking', 'Photography', 'Free entry'],
  ),
  Place(
    id: 'kinkaku', name: 'Kinkaku-ji', city: 'Kyoto', country: 'Japan',
    cat: Cat.historical, img: 'Kinkaku-ji', rating: 4.7, reviews: 9320,
    blurb: 'The Golden Pavilion mirrored in its pond. Beautiful in every season, unreal after fresh snow.',
    tags: ['Temple', 'Gardens', 'Iconic'],
  ),
  Place(
    id: 'arashiyama', name: 'Arashiyama District', city: 'Kyoto', country: 'Japan',
    cat: Cat.gem, img: 'Arashiyama', rating: 4.6, reviews: 6410,
    blurb: 'Bamboo groves, a quiet river and tiny tea houses on the western edge of Kyoto. Arrive before the tour buses.',
    tags: ['Nature', 'Walks', 'Tea'],
  ),
  Place(
    id: 'colosseum', name: 'Colosseum', city: 'Rome', country: 'Italy',
    cat: Cat.historical, img: 'Colosseum', rating: 4.7, reviews: 21500,
    blurb: 'Two thousand years old and still the loudest statement in Rome. Book the underground tour to see where the action happened.',
    tags: ['History', 'Ancient Rome', 'Book ahead'],
  ),
  Place(
    id: 'trevi', name: 'Trevi Fountain', city: 'Rome', country: 'Italy',
    cat: Cat.attraction, img: 'Trevi_Fountain', rating: 4.6, reviews: 17800,
    blurb: 'Baroque drama in a tiny square. Come late at night when the crowds thin out and the lights do the rest.',
    tags: ['Baroque', 'Night walk', 'Free'],
  ),
  Place(
    id: 'hagia', name: 'Hagia Sophia', city: 'Istanbul', country: 'Turkey',
    cat: Cat.historical, img: 'Hagia_Sophia', rating: 4.9, reviews: 25600,
    blurb: 'A 1,500-year-old dome that has been a cathedral, a mosque and a museum. Step inside and look straight up.',
    tags: ['Architecture', 'History', 'Must see'],
  ),
  Place(
    id: 'jemaa', name: 'Jemaa el-Fnaa', city: 'Marrakech', country: 'Morocco',
    cat: Cat.attraction, img: 'Jemaa_el-Fnaa', rating: 4.5, reviews: 11200,
    blurb: 'Marrakech\'s beating heart. Storytellers by day, smoke and food stalls by night, and the best people-watching anywhere.',
    tags: ['Market', 'Street food', 'Evening'],
  ),
  Place(
    id: 'cinque', name: 'Cinque Terre', city: 'Cinque Terre', country: 'Italy',
    cat: Cat.gem, img: 'Cinque_Terre', rating: 4.8, reviews: 8900,
    blurb: 'Five pastel villages stacked on the Ligurian cliffs, linked by coastal trails and a tiny train.',
    tags: ['Coast', 'Hiking', 'Seafood'],
  ),
  Place(
    id: 'chefchaouen', name: 'Chefchaouen', city: 'Chefchaouen', country: 'Morocco',
    cat: Cat.gem, img: 'Chefchaouen', rating: 4.8, reviews: 5300,
    blurb: 'The blue city in the Rif mountains. Wake up early and the lanes are completely yours.',
    tags: ['Photography', 'Mountains', 'Quiet'],
  ),
  Place(
    id: 'cappadocia', name: 'Cappadocia', city: 'Göreme', country: 'Turkey',
    cat: Cat.gem, img: 'Cappadocia', rating: 4.9, reviews: 9700,
    blurb: 'Fairy chimneys, cave hotels and hundreds of balloons rising at sunrise. Worth the early alarm.',
    tags: ['Balloons', 'Sunrise', 'Cave hotels'],
  ),

  // ── More historical places (incl. Saudi Arabia)
  Place(
    id: 'madain', name: 'Hegra (Madain Salih)', city: 'AlUla', country: 'Saudi Arabia',
    cat: Cat.historical, img: 'AlUla', rating: 4.8, reviews: 6900,
    blurb: 'Saudi Arabia\'s first UNESCO World Heritage Site: more than 100 rock-cut Nabataean tombs standing alone in the desert. Go at sunset.',
    tags: ['UNESCO', 'Nabataean', 'Desert'],
  ),
  Place(
    id: 'diriyah', name: 'At-Turaif, Diriyah', city: 'Riyadh', country: 'Saudi Arabia',
    cat: Cat.historical, img: 'Diriyah', rating: 4.7, reviews: 5400,
    blurb: 'The mud-brick birthplace of the first Saudi state, beautifully restored and lit up at night.',
    tags: ['UNESCO', 'Najdi architecture', 'Evening'],
  ),
  Place(
    id: 'albalad', name: 'Al-Balad (Historic Jeddah)', city: 'Jeddah', country: 'Saudi Arabia',
    cat: Cat.historical, img: 'Historic_Jeddah', rating: 4.6, reviews: 4800,
    blurb: 'Coral-stone houses with carved wooden balconies in the old heart of Jeddah. Wander the souqs after Asr.',
    tags: ['UNESCO', 'Souq', 'Walking'],
  ),
  Place(
    id: 'petra', name: 'Petra', city: 'Petra', country: 'Jordan',
    cat: Cat.historical, img: 'Petra', rating: 4.9, reviews: 14200,
    blurb: 'The rose-red city carved into canyon walls. Walk the Siq at dawn and watch the Treasury appear.',
    tags: ['UNESCO', 'Hiking', 'Nabataean'],
  ),
  Place(
    id: 'giza', name: 'Pyramids of Giza', city: 'Cairo', country: 'Egypt',
    cat: Cat.historical, img: 'Giza_pyramid_complex', rating: 4.8, reviews: 23100,
    blurb: 'The last surviving wonder of the ancient world. Arrive at opening and go inside if you can.',
    tags: ['Ancient Egypt', 'UNESCO', 'Must see'],
  ),
  Place(
    id: 'acropolis', name: 'Acropolis of Athens', city: 'Athens', country: 'Greece',
    cat: Cat.historical, img: 'Acropolis_of_Athens', rating: 4.8, reviews: 18900,
    blurb: 'The Parthenon above the city. Late afternoon light turns the marble gold.',
    tags: ['Ancient Greece', 'UNESCO', 'Views'],
  ),
  Place(
    id: 'alhambra', name: 'Alhambra', city: 'Granada', country: 'Spain',
    cat: Cat.historical, img: 'Alhambra', rating: 4.8, reviews: 15300,
    blurb: 'A palace-fortress of carved plaster, tiled courtyards and water. Book tickets weeks ahead.',
    tags: ['Moorish', 'Gardens', 'Book ahead'],
  ),
  Place(
    id: 'machu', name: 'Machu Picchu', city: 'Machu Picchu', country: 'Peru',
    cat: Cat.historical, img: 'Machu_Picchu', rating: 4.9, reviews: 16700,
    blurb: 'An Inca citadel in the clouds. Take the early train and the first entry slot.',
    tags: ['Inca', 'UNESCO', 'Hiking'],
  ),
  Place(
    id: 'angkor', name: 'Angkor Wat', city: 'Siem Reap', country: 'Cambodia',
    cat: Cat.historical, img: 'Angkor_Wat', rating: 4.9, reviews: 13400,
    blurb: 'The largest religious monument on Earth. Sunrise over the lotus pond is the classic shot.',
    tags: ['Temple', 'Sunrise', 'UNESCO'],
  ),
  Place(
    id: 'eiffel', name: 'Eiffel Tower', city: 'Paris', country: 'France',
    cat: Cat.attraction, img: 'Eiffel_Tower', rating: 4.7, reviews: 31000,
    blurb: 'Iron lace over the Seine. Climb at dusk and watch the city lights come on.',
    tags: ['Views', 'Iconic', 'Night'],
  ),
  Place(
    id: 'louvre', name: 'Louvre Museum', city: 'Paris', country: 'France',
    cat: Cat.attraction, img: 'Louvre', rating: 4.7, reviews: 27800,
    blurb: 'The world\'s biggest art museum. Pick three wings and skip the rest.',
    tags: ['Art', 'Museum', 'Book ahead'],
  ),
  Place(
    id: 'shibuya', name: 'Shibuya Crossing', city: 'Tokyo', country: 'Japan',
    cat: Cat.attraction, img: 'Shibuya_Crossing', rating: 4.5, reviews: 12100,
    blurb: 'Organised chaos at its finest. Watch from the Starbucks window or the Sky deck.',
    tags: ['City life', 'Neon', 'Free'],
  ),

  // ── More landmarks around the world
  Place(
    id: 'kingdom', name: 'Kingdom Centre', city: 'Riyadh', country: 'Saudi Arabia',
    cat: Cat.attraction, img: 'Kingdom_Centre', rating: 4.5, reviews: 8200,
    blurb: 'The skybridge tower that defines the Riyadh skyline. Ride up for sunset over the city.',
    tags: ['Skyline', 'Views', 'Evening'],
  ),
  Place(
    id: 'masmak', name: 'Masmak Fortress', city: 'Riyadh', country: 'Saudi Arabia',
    cat: Cat.historical, img: 'Masmak_Fortress', rating: 4.6, reviews: 3900,
    blurb: 'A mud-brick fort where the story of modern Saudi Arabia began in 1902. Small, fascinating and free to explore.',
    tags: ['History', 'Museum', 'Old Riyadh'],
  ),
  Place(
    id: 'karnak', name: 'Karnak Temple', city: 'Luxor', country: 'Egypt',
    cat: Cat.historical, img: 'Karnak', rating: 4.8, reviews: 9100,
    blurb: 'The largest ancient religious complex ever built, with a forest of giant columns. Visit early, and again for the night show.',
    tags: ['Ancient Egypt', 'Columns', 'UNESCO'],
  ),
  Place(
    id: 'santorini', name: 'Santorini', city: 'Santorini', country: 'Greece',
    cat: Cat.gem, img: 'Santorini', rating: 4.8, reviews: 21400,
    blurb: 'Whitewashed villages on a volcanic caldera. Oia is crowded at sunset, so try Imerovigli instead.',
    tags: ['Sunset', 'Island', 'Views'],
  ),
  Place(
    id: 'sagrada', name: 'Sagrada Família', city: 'Barcelona', country: 'Spain',
    cat: Cat.attraction, img: 'Sagrada_Família', rating: 4.8, reviews: 29800,
    blurb: 'Gaudí\'s unfinished masterpiece. Morning light through the stained glass is the whole point.',
    tags: ['Architecture', 'Book ahead', 'Gaudí'],
  ),
  Place(
    id: 'burjkhalifa', name: 'Burj Khalifa', city: 'Dubai', country: 'United Arab Emirates',
    cat: Cat.attraction, img: 'Burj_Khalifa', rating: 4.7, reviews: 26400,
    blurb: 'The tallest building on Earth. Book the sunset slot and watch the city light up.',
    tags: ['Skyline', 'Views', 'Sunset'],
  ),
  Place(
    id: 'zayed', name: 'Sheikh Zayed Grand Mosque', city: 'Abu Dhabi', country: 'United Arab Emirates',
    cat: Cat.attraction, img: 'Sheikh_Zayed_Grand_Mosque', rating: 4.9, reviews: 22900,
    blurb: 'Eighty-two white marble domes and the world\'s largest hand-knotted carpet. Spectacular at dusk.',
    tags: ['Architecture', 'Free entry', 'Dress modestly'],
  ),
  Place(
    id: 'tajmahal', name: 'Taj Mahal', city: 'Agra', country: 'India',
    cat: Cat.historical, img: 'Taj_Mahal', rating: 4.9, reviews: 35100,
    blurb: 'A monument to love in white marble. Go at sunrise when the stone turns pink.',
    tags: ['Mughal', 'UNESCO', 'Sunrise'],
  ),
  Place(
    id: 'greatwall', name: 'Great Wall of China', city: 'Beijing', country: 'China',
    cat: Cat.historical, img: 'Great_Wall_of_China', rating: 4.8, reviews: 28700,
    blurb: 'Skip the busiest section and walk Mutianyu or Jinshanling for open views and fewer crowds.',
    tags: ['Hiking', 'UNESCO', 'Ancient'],
  ),

  // ── Restaurants
  Place(
    id: 'michele', name: 'L\'Antica Pizzeria da Michele', city: 'Naples', country: 'Italy',
    cat: Cat.restaurant, img: 'Neapolitan_pizza', rating: 4.6, reviews: 14200, price: '\$',
    blurb: 'Two pizzas on the menu, margherita and marinara, and neither has changed since 1870. Expect a queue and a perfect crust.',
    tags: ['Pizza', 'Since 1870', 'Local'],
  ),
  Place(
    id: 'magots', name: 'Les Deux Magots', city: 'Paris', country: 'France',
    cat: Cat.restaurant, img: 'Les_Deux_Magots', rating: 4.3, reviews: 8700, price: '\$\$\$',
    blurb: 'The Saint-Germain café of writers and philosophers. Order a hot chocolate and take the terrace seat.',
    tags: ['Café', 'Historic', 'Terrace'],
  ),
  Place(
    id: 'katz', name: 'Katz\'s Delicatessen', city: 'New York', country: 'United States',
    cat: Cat.restaurant, img: 'Katz\'s_Delicatessen', rating: 4.5, reviews: 19800, price: '\$\$',
    blurb: 'Hand-carved pastrami on rye since 1888. Keep your ticket safe and bring an appetite.',
    tags: ['Deli', 'Since 1888', 'Iconic'],
  ),
  Place(
    id: 'tortoni', name: 'Café Tortoni', city: 'Buenos Aires', country: 'Argentina',
    cat: Cat.restaurant, img: 'Café_Tortoni', rating: 4.4, reviews: 7600, price: '\$\$',
    blurb: 'Buenos Aires\' oldest café, with marble tables, stained glass and live tango downstairs.',
    tags: ['Café', 'Tango', 'Since 1858'],
  ),
  Place(
    id: 'jiro', name: 'Sukiyabashi Jiro', city: 'Tokyo', country: 'Japan',
    cat: Cat.restaurant, img: 'Sukiyabashi_Jiro', rating: 4.9, reviews: 2100, price: '\$\$\$\$',
    blurb: 'Ten seats and a sushi counter that became a legend. A short, silent, unforgettable meal. Book months ahead.',
    tags: ['Sushi', 'Omakase', 'Reservation'],
  ),

  // ── Places to stay
  Place(
    id: 'mamounia', name: 'La Mamounia', city: 'Marrakech', country: 'Morocco',
    cat: Cat.stay, img: 'La_Mamounia', rating: 4.8, reviews: 4300, price: '\$\$\$\$',
    blurb: 'A palace hotel with gardens older than most cities. Afternoon tea here is a Marrakech ritual.',
    tags: ['Palace', 'Gardens', 'Spa'],
  ),
  Place(
    id: 'raffles', name: 'Raffles Hotel', city: 'Singapore', country: 'Singapore',
    cat: Cat.stay, img: 'Raffles_Hotel', rating: 4.8, reviews: 6100, price: '\$\$\$\$',
    blurb: 'Colonial grandeur since 1887, with palm-shaded courtyards and verandas.',
    tags: ['Historic', 'Suites', 'Courtyards'],
  ),
  Place(
    id: 'mbs', name: 'Marina Bay Sands', city: 'Singapore', country: 'Singapore',
    cat: Cat.stay, img: 'Marina_Bay_Sands', rating: 4.7, reviews: 15400, price: '\$\$\$\$',
    blurb: 'Three towers, a ship on top and the most famous rooftop pool in the world.',
    tags: ['Infinity pool', 'Skyline', 'Modern'],
  ),
  Place(
    id: 'burj', name: 'Burj Al Arab', city: 'Dubai', country: 'United Arab Emirates',
    cat: Cat.stay, img: 'Burj_Al_Arab', rating: 4.9, reviews: 9800, price: '\$\$\$\$',
    blurb: 'The sail-shaped icon of Dubai. Every suite is a duplex and the lobby alone is worth a visit.',
    tags: ['Luxury', 'Beachfront', 'Iconic'],
  ),
  Place(
    id: 'taj', name: 'Taj Mahal Palace', city: 'Mumbai', country: 'India',
    cat: Cat.stay, img: 'Taj_Mahal_Palace_Hotel', rating: 4.8, reviews: 7400, price: '\$\$\$\$',
    blurb: 'A 1903 landmark facing the Gateway of India. Old-world service and sea views.',
    tags: ['Heritage', 'Sea view', 'Afternoon tea'],
  ),
  Place(
    id: 'pera', name: 'Pera Palace Hotel', city: 'Istanbul', country: 'Turkey',
    cat: Cat.stay, img: 'Pera_Palace_Hotel', rating: 4.6, reviews: 5200, price: '\$\$\$',
    blurb: 'Built in 1892 for Orient Express passengers. Ask about the Agatha Christie room.',
    tags: ['Historic', 'Orient Express', 'Central'],
  ),
  Place(
    id: 'coronado', name: 'Hotel del Coronado', city: 'San Diego', country: 'United States',
    cat: Cat.stay, img: 'Hotel_del_Coronado', rating: 4.6, reviews: 11200, price: '\$\$\$',
    blurb: 'A red-roofed Victorian beach resort that has hosted presidents and movie stars since 1888.',
    tags: ['Beach', 'Victorian', 'Family'],
  ),
];

/// Instant lookups (the lists never change at runtime)
final Map<String, Place> _placeIndex = {for (final p in places) p.id: p};
final Map<String, int> _cityPlaceCounts = () {
  final m = <String, int>{};
  for (final p in places) {
    m[p.city] = (m[p.city] ?? 0) + 1;
  }
  return m;
}();
final Map<String, String> _searchKeys = {};

Place placeById(String id) => _placeIndex[id] ?? (throw StateError('Unknown place $id'));

/// Accent-free text of a place's name, city, country and tags, computed once
String searchKey(Place p) =>
    _searchKeys.putIfAbsent(p.id, () => fold('${p.name} ${p.city} ${p.country} ${p.tags.join(' ')}'));

const _baseCities = <City>[
  City('Kyoto', 'Japan', 'Kinkaku-ji',
      'Japan\'s old capital: temples, tea houses and quiet lanes tucked between modern streets.'),
  City('Rome', 'Italy', 'Colosseum',
      'Layers of empires, cafés and sunsets over terracotta rooftops.'),
  City('Istanbul', 'Turkey', 'Hagia_Sophia',
      'Two continents, one skyline of domes and minarets. Eat well and walk everywhere.'),
  City('Marrakech', 'Morocco', 'Koutoubia_Mosque',
      'Red walls, spice markets and riads hiding behind plain doors.'),
  City('Paris', 'France', 'Eiffel_Tower',
      'Cafés, museums and long walks along the river. Slow down and look up.'),
  City('Tokyo', 'Japan', 'Shibuya_Crossing',
      'Neon, tradition and the best food per square metre on the planet.'),
  City('Riyadh', 'Saudi Arabia', 'Kingdom_Centre',
      'A fast-growing capital where the old Najdi heritage meets bold new skylines.'),
  City('AlUla', 'Saudi Arabia', 'AlUla',
      'Sandstone canyons, ancient tombs and starry desert nights in north-west Arabia.'),
];

/// Merges the data sets, keeping the first entry when a place (same name + city)
/// or a city appears more than once, so ids used in AppState stay valid.
List<T> _unique<T>(Iterable<T> items, String Function(T) key) {
  final seen = <String>{};
  return [for (final i in items) if (seen.add(key(i).toLowerCase())) i];
}

final List<Place> places =
    _unique([..._basePlaces, ...morePlaces, ...worldPlaces], (p) => '${p.name}|${p.city}');
final List<City> cities =
    _unique([..._baseCities, ...moreCities, ...worldCities], (c) => c.name);
/// The first eight cities, used for featured grids
const featuredCityCount = 8;

final Map<String, City> _cityIndex = {for (final c in cities) c.name: c};

City cityByName(String n) => _cityIndex[n] ?? (throw StateError('Unknown city $n'));

const worldCountries = <Country>[
  Country('Afghanistan', 'AF', 'Asia'),
  Country('Albania', 'AL', 'Europe'),
  Country('Algeria', 'DZ', 'Africa'),
  Country('Andorra', 'AD', 'Europe'),
  Country('Angola', 'AO', 'Africa'),
  Country('Antigua and Barbuda', 'AG', 'North America'),
  Country('Argentina', 'AR', 'South America'),
  Country('Armenia', 'AM', 'Asia'),
  Country('Australia', 'AU', 'Oceania'),
  Country('Austria', 'AT', 'Europe'),
  Country('Azerbaijan', 'AZ', 'Asia'),
  Country('Bahamas', 'BS', 'North America'),
  Country('Bahrain', 'BH', 'Asia'),
  Country('Bangladesh', 'BD', 'Asia'),
  Country('Barbados', 'BB', 'North America'),
  Country('Belarus', 'BY', 'Europe'),
  Country('Belgium', 'BE', 'Europe'),
  Country('Belize', 'BZ', 'North America'),
  Country('Benin', 'BJ', 'Africa'),
  Country('Bhutan', 'BT', 'Asia'),
  Country('Bolivia', 'BO', 'South America'),
  Country('Bosnia and Herzegovina', 'BA', 'Europe'),
  Country('Botswana', 'BW', 'Africa'),
  Country('Brazil', 'BR', 'South America'),
  Country('Brunei', 'BN', 'Asia'),
  Country('Bulgaria', 'BG', 'Europe'),
  Country('Burkina Faso', 'BF', 'Africa'),
  Country('Burundi', 'BI', 'Africa'),
  Country('Cambodia', 'KH', 'Asia'),
  Country('Cameroon', 'CM', 'Africa'),
  Country('Canada', 'CA', 'North America'),
  Country('Cape Verde', 'CV', 'Africa'),
  Country('Central African Republic', 'CF', 'Africa'),
  Country('Chad', 'TD', 'Africa'),
  Country('Chile', 'CL', 'South America'),
  Country('China', 'CN', 'Asia'),
  Country('Colombia', 'CO', 'South America'),
  Country('Comoros', 'KM', 'Africa'),
  Country('Costa Rica', 'CR', 'North America'),
  Country('Croatia', 'HR', 'Europe'),
  Country('Cuba', 'CU', 'North America'),
  Country('Cyprus', 'CY', 'Europe'),
  Country('Czechia', 'CZ', 'Europe'),
  Country('DR Congo', 'CD', 'Africa'),
  Country('Denmark', 'DK', 'Europe'),
  Country('Djibouti', 'DJ', 'Africa'),
  Country('Dominica', 'DM', 'North America'),
  Country('Dominican Republic', 'DO', 'North America'),
  Country('East Timor', 'TL', 'Asia'),
  Country('Ecuador', 'EC', 'South America'),
  Country('Egypt', 'EG', 'Africa'),
  Country('El Salvador', 'SV', 'North America'),
  Country('Equatorial Guinea', 'GQ', 'Africa'),
  Country('Eritrea', 'ER', 'Africa'),
  Country('Estonia', 'EE', 'Europe'),
  Country('Eswatini', 'SZ', 'Africa'),
  Country('Ethiopia', 'ET', 'Africa'),
  Country('Fiji', 'FJ', 'Oceania'),
  Country('Finland', 'FI', 'Europe'),
  Country('France', 'FR', 'Europe'),
  Country('Gabon', 'GA', 'Africa'),
  Country('Gambia', 'GM', 'Africa'),
  Country('Georgia', 'GE', 'Asia'),
  Country('Germany', 'DE', 'Europe'),
  Country('Ghana', 'GH', 'Africa'),
  Country('Greece', 'GR', 'Europe'),
  Country('Grenada', 'GD', 'North America'),
  Country('Guatemala', 'GT', 'North America'),
  Country('Guinea', 'GN', 'Africa'),
  Country('Guinea-Bissau', 'GW', 'Africa'),
  Country('Guyana', 'GY', 'South America'),
  Country('Haiti', 'HT', 'North America'),
  Country('Honduras', 'HN', 'North America'),
  Country('Hungary', 'HU', 'Europe'),
  Country('Iceland', 'IS', 'Europe'),
  Country('India', 'IN', 'Asia'),
  Country('Indonesia', 'ID', 'Asia'),
  Country('Iran', 'IR', 'Asia'),
  Country('Iraq', 'IQ', 'Asia'),
  Country('Ireland', 'IE', 'Europe'),
  Country('Italy', 'IT', 'Europe'),
  Country('Ivory Coast', 'CI', 'Africa'),
  Country('Jamaica', 'JM', 'North America'),
  Country('Japan', 'JP', 'Asia'),
  Country('Jordan', 'JO', 'Asia'),
  Country('Kazakhstan', 'KZ', 'Asia'),
  Country('Kenya', 'KE', 'Africa'),
  Country('Kiribati', 'KI', 'Oceania'),
  Country('Kuwait', 'KW', 'Asia'),
  Country('Kyrgyzstan', 'KG', 'Asia'),
  Country('Laos', 'LA', 'Asia'),
  Country('Latvia', 'LV', 'Europe'),
  Country('Lebanon', 'LB', 'Asia'),
  Country('Lesotho', 'LS', 'Africa'),
  Country('Liberia', 'LR', 'Africa'),
  Country('Libya', 'LY', 'Africa'),
  Country('Liechtenstein', 'LI', 'Europe'),
  Country('Lithuania', 'LT', 'Europe'),
  Country('Luxembourg', 'LU', 'Europe'),
  Country('Madagascar', 'MG', 'Africa'),
  Country('Malawi', 'MW', 'Africa'),
  Country('Malaysia', 'MY', 'Asia'),
  Country('Maldives', 'MV', 'Asia'),
  Country('Mali', 'ML', 'Africa'),
  Country('Malta', 'MT', 'Europe'),
  Country('Marshall Islands', 'MH', 'Oceania'),
  Country('Mauritania', 'MR', 'Africa'),
  Country('Mauritius', 'MU', 'Africa'),
  Country('Mexico', 'MX', 'North America'),
  Country('Micronesia', 'FM', 'Oceania'),
  Country('Moldova', 'MD', 'Europe'),
  Country('Monaco', 'MC', 'Europe'),
  Country('Mongolia', 'MN', 'Asia'),
  Country('Montenegro', 'ME', 'Europe'),
  Country('Morocco', 'MA', 'Africa'),
  Country('Mozambique', 'MZ', 'Africa'),
  Country('Myanmar', 'MM', 'Asia'),
  Country('Namibia', 'NA', 'Africa'),
  Country('Nauru', 'NR', 'Oceania'),
  Country('Nepal', 'NP', 'Asia'),
  Country('Netherlands', 'NL', 'Europe'),
  Country('New Zealand', 'NZ', 'Oceania'),
  Country('Nicaragua', 'NI', 'North America'),
  Country('Niger', 'NE', 'Africa'),
  Country('Nigeria', 'NG', 'Africa'),
  Country('North Korea', 'KP', 'Asia'),
  Country('North Macedonia', 'MK', 'Europe'),
  Country('Norway', 'NO', 'Europe'),
  Country('Oman', 'OM', 'Asia'),
  Country('Pakistan', 'PK', 'Asia'),
  Country('Palau', 'PW', 'Oceania'),
  Country('Palestine', 'PS', 'Asia'),
  Country('Panama', 'PA', 'North America'),
  Country('Papua New Guinea', 'PG', 'Oceania'),
  Country('Paraguay', 'PY', 'South America'),
  Country('Peru', 'PE', 'South America'),
  Country('Philippines', 'PH', 'Asia'),
  Country('Poland', 'PL', 'Europe'),
  Country('Portugal', 'PT', 'Europe'),
  Country('Qatar', 'QA', 'Asia'),
  Country('Republic of the Congo', 'CG', 'Africa'),
  Country('Romania', 'RO', 'Europe'),
  Country('Russia', 'RU', 'Europe'),
  Country('Rwanda', 'RW', 'Africa'),
  Country('Saint Kitts and Nevis', 'KN', 'North America'),
  Country('Saint Lucia', 'LC', 'North America'),
  Country('Saint Vincent and the Grenadines', 'VC', 'North America'),
  Country('Samoa', 'WS', 'Oceania'),
  Country('San Marino', 'SM', 'Europe'),
  Country('Saudi Arabia', 'SA', 'Asia'),
  Country('Senegal', 'SN', 'Africa'),
  Country('Serbia', 'RS', 'Europe'),
  Country('Seychelles', 'SC', 'Africa'),
  Country('Sierra Leone', 'SL', 'Africa'),
  Country('Singapore', 'SG', 'Asia'),
  Country('Slovakia', 'SK', 'Europe'),
  Country('Slovenia', 'SI', 'Europe'),
  Country('Solomon Islands', 'SB', 'Oceania'),
  Country('Somalia', 'SO', 'Africa'),
  Country('South Africa', 'ZA', 'Africa'),
  Country('South Korea', 'KR', 'Asia'),
  Country('South Sudan', 'SS', 'Africa'),
  Country('Spain', 'ES', 'Europe'),
  Country('Sri Lanka', 'LK', 'Asia'),
  Country('Sudan', 'SD', 'Africa'),
  Country('Suriname', 'SR', 'South America'),
  Country('Sweden', 'SE', 'Europe'),
  Country('Switzerland', 'CH', 'Europe'),
  Country('Syria', 'SY', 'Asia'),
  Country('São Tomé and Príncipe', 'ST', 'Africa'),
  Country('Taiwan', 'TW', 'Asia'),
  Country('Tajikistan', 'TJ', 'Asia'),
  Country('Tanzania', 'TZ', 'Africa'),
  Country('Thailand', 'TH', 'Asia'),
  Country('Togo', 'TG', 'Africa'),
  Country('Tonga', 'TO', 'Oceania'),
  Country('Trinidad and Tobago', 'TT', 'North America'),
  Country('Tunisia', 'TN', 'Africa'),
  Country('Turkey', 'TR', 'Asia'),
  Country('Turkmenistan', 'TM', 'Asia'),
  Country('Tuvalu', 'TV', 'Oceania'),
  Country('Uganda', 'UG', 'Africa'),
  Country('Ukraine', 'UA', 'Europe'),
  Country('United Arab Emirates', 'AE', 'Asia'),
  Country('United Kingdom', 'GB', 'Europe'),
  Country('United States', 'US', 'North America'),
  Country('Uruguay', 'UY', 'South America'),
  Country('Uzbekistan', 'UZ', 'Asia'),
  Country('Vanuatu', 'VU', 'Oceania'),
  Country('Vatican City', 'VA', 'Europe'),
  Country('Venezuela', 'VE', 'South America'),
  Country('Vietnam', 'VN', 'Asia'),
  Country('Yemen', 'YE', 'Asia'),
  Country('Zambia', 'ZM', 'Africa'),
  Country('Zimbabwe', 'ZW', 'Africa'),
];

const continents = ['Africa', 'Asia', 'Europe', 'North America', 'South America', 'Oceania'];

Country? countryByName(String n) {
  for (final c in worldCountries) {
    if (c.name == n) return c;
  }
  return null;
}

String? countryPhoto(String name) {
  for (final c in countries) {
    if (c[0] == name) return c[1];
  }
  for (final p in places) {
    if (p.country == name && (p.cat == Cat.attraction || p.cat == Cat.historical)) return p.img;
  }
  for (final ct in cities) {
    if (ct.country == name) return ct.img;
  }
  return null;
}

final Map<String, int> _placeCounts = () {
  final m = <String, int>{};
  for (final p in places) {
    m[p.country] = (m[p.country] ?? 0) + 1;
  }
  return m;
}();

int placeCountIn(String country) => _placeCounts[country] ?? 0;

String compact(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}

const users = <TravelerUser>[
  TravelerUser('Lina', 'Marrakech', 'Markets, riads and mint tea.', 312,
      ['Marrakech', 'Kyoto', 'Paris', 'Rome']),
  TravelerUser('Omar', 'Cairo', 'Trail lover. Coastlines over cities.', 198,
      ['Rome', 'Kyoto', 'Istanbul', 'Paris']),
  TravelerUser('Sara', 'Riyadh', 'Hotels, gardens and slow mornings.', 454,
      ['Marrakech', 'Istanbul', 'Paris', 'Tokyo']),
  TravelerUser('Faisal', 'Jeddah', 'Chasing the world\'s best tables.', 267,
      ['Tokyo', 'Paris', 'Rome', 'Istanbul']),
  TravelerUser('Noor', 'Dubai', 'Blue streets and mountain villages.', 143,
      ['Marrakech', 'Istanbul', 'Kyoto', 'AlUla']),
  TravelerUser('Yusuf', 'Istanbul', 'History first, always.', 389,
      ['Istanbul', 'Rome', 'AlUla', 'Riyadh']),
  TravelerUser('Reem', 'Jeddah', 'Red Sea weekends and family trips.', 521,
      ['Jeddah', 'Dubai', 'Istanbul', 'Kuala Lumpur']),
  TravelerUser('Khalid', 'Riyadh', 'Desert drives and mountain hikes.', 288,
      ['AlUla', 'Abha', 'Tabuk', 'Muscat']),
  TravelerUser('Huda', 'Kuwait City', 'Halal food hunter in every city.', 734,
      ['Tokyo', 'London', 'Istanbul', 'Bangkok']),
  TravelerUser('Abdullah', 'Doha', 'Museums, football and long walks.', 176,
      ['Doha', 'Madrid', 'London', 'Paris']),
  TravelerUser('Maryam', 'Abu Dhabi', 'Quiet beaches and slow mornings.', 412,
      ['Malé', 'Bali', 'Phuket', 'Zanzibar']),
  TravelerUser('Hamad', 'Manama', 'Road trips with the whole family.', 233,
      ['Baku', 'Tbilisi', 'Trabzon', 'Sarajevo']),
  TravelerUser('Aisha', 'Kuala Lumpur', 'Mosques, markets and street food.', 389,
      ['Kuala Lumpur', 'Istanbul', 'Fes', 'Samarkand']),
  TravelerUser('Tariq', 'Amman', 'History first. Ruins over resorts.', 267,
      ['Petra', 'Rome', 'Athens', 'Cairo']),
];

TravelerUser? userByName(String n) {
  for (final u in users) {
    if (u.name == n) return u;
  }
  return null;
}

// [name, wikipedia image title]
const countries = [
  ['Japan', 'Mount_Fuji'],
  ['France', 'Mont-Saint-Michel'],
  ['Italy', 'Amalfi_Coast'],
  ['Turkey', 'Cappadocia'],
  ['Spain', 'Alhambra'],
  ['Saudi Arabia', 'AlUla'],
  ['United Arab Emirates', 'Sheikh_Zayed_Grand_Mosque'],
  ['United Kingdom', 'Tower_Bridge'],
  ['United States', 'Grand_Canyon'],
  ['Thailand', 'Wat_Arun'],
  ['Greece', 'Oia,_Greece'],
  ['Egypt', 'Giza_pyramid_complex'],
  ['Morocco', 'Chefchaouen'],
  ['Maldives', 'Maldives'],
  ['Malaysia', 'Petronas_Towers'],
  ['Indonesia', 'Prambanan'],
  ['Switzerland', 'Lauterbrunnen'],
  ['Jordan', 'Wadi_Rum'],
];

const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/* ───────────────────────── APP STATE (in-memory) ───────────────────────── */

class AppState extends ChangeNotifier {
  final Set<String> saved = {'hagia', 'cappadocia', 'mamounia', 'chefchaouen'};
  final Set<String> visited = {
    'kinkaku', 'colosseum', 'trevi', 'jemaa', 'michele', 'fushimi', 'hagia', 'madain',
    'diriyah', 'petra', 'giza', 'eiffel', 'louvre', 'shibuya', 'jiro', 'mamounia',
  };

  /// Month each visited place was visited (a review's visit date takes priority)
  final Map<String, DateTime> visitDates = {
    'kinkaku': DateTime(2024, 4), 'fushimi': DateTime(2024, 4), 'shibuya': DateTime(2024, 4),
    'jiro': DateTime(2024, 4), 'colosseum': DateTime(2023, 9), 'trevi': DateTime(2023, 9),
    'michele': DateTime(2023, 9), 'jemaa': DateTime(2022, 12), 'mamounia': DateTime(2022, 12),
    'hagia': DateTime(2024, 10), 'madain': DateTime(2025, 1), 'diriyah': DateTime(2025, 2),
    'petra': DateTime(2023, 3), 'giza': DateTime(2022, 11), 'eiffel': DateTime(2023, 6),
    'louvre': DateTime(2023, 6),
  };

  DateTime? visitDateOf(String placeId) {
    for (final r in reviews) {
      if (r.user == 'Mohammed' && r.placeId == placeId && r.visited != null) return r.visited;
    }
    return visitDates[placeId];
  }

  // Founder profile
  String displayName = 'Mohammed Al Ahmari';
  String handle = 'mohammed';
  String bio = 'Traveler. Always planning the next trip ✈️';
  static const int followers = 48200;
  static const int followingBase = 209;
  final Set<String> favorites = {'kinkaku', 'hagia', 'jiro'};
  final Set<Post> likedPosts = {};
  final Set<String> following = {'Lina', 'Omar', 'Sara', 'Reem', 'Huda', 'Khalid'};

  /// The user's favourite countries (max 4, order = ranking)
  List<String> favCountries = ['Saudi Arabia', 'Japan', 'Turkey', 'Italy'];

  final List<Post> posts = [
    const Post('Mohammed', 'diriyah', 5, "I built DHA'N so every traveler could find places like this. Go after sunset, when the lights come on.", '1d', 1240),
    const Post('Mohammed', 'madain', 5, 'Hegra at golden hour. Nothing prepares you for the silence.', '6d', 2310),
    const Post('Lina', 'fushimi', 5, 'Quiet gates before 8am. A completely different place than at noon.', '2h', 214),
    const Post('Omar', 'cinque', 5, 'Five villages, one coastal trail, zero regrets. Start early and bring water.', '5h', 187),
    const Post('Sara', 'mamounia', 5, 'Worth every minute. The gardens alone feel like a different century.', '1d', 342),
    const Post('Noor', 'madain', 5, 'Silent, enormous and completely worth the drive from AlUla town. Go at sunset.', '2d', 276),
    const Post('Faisal', 'jiro', 5, 'Twenty minutes, ten pieces, zero talking. Book months ahead.', '2d', 96),
    const Post('Yusuf', 'hagia', 5, 'Stand in the centre and look up. Photos do not prepare you.', '4d', 408),
    const Post('Lina', 'chefchaouen', 4, 'Wake up early and you will have the blue streets all to yourself.', '5d', 151),
    const Post('Mohammed', 'jabal_al_nour_makkah', 5, 'Climbed to the Cave of Hira before Fajr. One of the most moving mornings of my life.', '20h', 3120),
    const Post('Reem', 'al_rahma_mosque_jeddah', 5, 'Maghrib at the floating mosque, then a walk on the Corniche. Jeddah evenings are unbeatable.', '3h', 512),
    const Post('Huda', 'gyumon_tokyo', 5, 'Halal wagyu in Tokyo! Book ahead, it fills up every night.', '6h', 734),
    const Post('Khalid', 'al_soudah_abha', 5, 'Clouds below us in August while Riyadh hit 47°C. Abha in summer is a gift.', '8h', 388),
    const Post('Aisha', 'tokyo_camii_tokyo', 5, 'The most beautiful mosque I have seen in East Asia. There is a halal market downstairs too.', '12h', 465),
    const Post('Maryam', 'anse_source_d_argent_la_digue', 5, 'Rent a bike on La Digue and come at low tide. Paradise.', '1d', 621),
    const Post('Tariq', 'jerash_jerash', 5, 'Better preserved than many sites in Italy, with no crowds. Go early.', '1d', 203),
    const Post('Hamad', 'uzungol_trabzon', 4, 'Three generations on one trip and everyone loved it. Cool, green and very family-friendly.', '2d', 298),
    const Post('Abdullah', 'national_museum_of_qatar_doha', 5, 'The building alone is worth the visit. Give it at least three hours.', '2d', 187),
    const Post('Huda', 'hameediyah_penang', 5, 'Nasi kandar since 1907 and still the best plate of my trip.', '3d', 402),
    const Post('Reem', 'dubai_aquarium_underwater_zoo_dubai', 4, 'The kids would not leave the tunnel. Go on a weekday morning.', '3d', 276),
    const Post('Khalid', 'wadi_disah_tabuk', 5, 'Wadi Disah feels like another planet. Take a 4x4 and a local guide.', '4d', 344),
    const Post('Aisha', 'crystal_mosque_kuala_terengganu', 5, 'Go for Maghrib when the lights come on over the river.', '4d', 219),
    const Post('Lina', 'le_jardin_secret_marrakech', 5, 'A quiet hour in the middle of the medina. Order mint tea at the café.', '5d', 188),
    const Post('Omar', 'lycian_way_fethiye', 5, 'Walked three days of the Lycian Way. Every bay was better than the last.', '6d', 241),
    const Post('Sara', 'emirates_palace_abu_dhabi', 5, 'An afternoon at Emirates Palace. The service is something else.', '6d', 356),
    const Post('Maryam', 'miyako_island_okinawa', 5, 'Japan has beaches like this?! The whitest sand I have ever seen.', '1w', 304),
    const Post('Tariq', 'mosque_of_ibn_tulun_cairo', 5, 'Climb the spiral minaret for the best view of Islamic Cairo.', '1w', 176),
    const Post('Hamad', 'baku_boulevard_baku', 4, 'Evening walks along the Caspian with the Flame Towers lit up.', '1w', 158),
    const Post('Abdullah', 'arabian_tea_house_dubai', 4, 'Emirati breakfast in Al Fahidi. Try the balaleet.', '1w', 143),
    const Post('Noor', 'mount_uhud_madinah', 5, 'Standing at Uhud and reading the history there. A very moving visit.', '2w', 588),
  ];

  final List<Review> reviews = [
    const Review('Mohammed', 'petra', 5, 'Walk the Siq early and take the long trail up to the Monastery.', '1mo'),
    const Review('Mohammed', 'hagia', 5, 'Go inside at opening time and look straight up.', '2mo'),
    const Review('Mohammed', 'jemaa', 3, 'Great energy at night, but agree on prices first.', '3mo', recommended: false),
    const Review('Mohammed', 'kinkaku', 5, 'Go at opening time and walk the whole garden loop.', '2w'),
    const Review('Mohammed', 'colosseum', 4, 'Book the underground tour. Worth it.', '1mo'),
    const Review('Lina', 'fushimi', 5, 'The upper trail is empty if you start before sunrise.', '3d'),
    const Review('Omar', 'fushimi', 4, 'Bring water, the hike is longer than it looks.', '1w'),
    const Review('Sara', 'mamounia', 5, 'Tea in the garden was the highlight of the whole trip.', '5d'),
    const Review('Faisal', 'jiro', 5, 'Precision, patience, perfection.', '2d'),
    const Review('Noor', 'hagia', 5, 'Go in the morning and take your time.', '1w'),
    const Review('Yusuf', 'jemaa', 3, 'Best at sunset. Agree on prices before you eat.', '2w', recommended: false),
    const Review('Noor', 'madain', 5, 'Bring a hat and water. The silence is unforgettable.', '2d'),
    const Review('Yusuf', 'petra', 5, 'Two days is better than one. Walk to the Monastery.', '3w'),
    const Review('Huda', 'gyumon_tokyo', 5, 'Halal certificate on the wall and the best wagyu I have had.', '1w'),
    const Review('Reem', 'al_rahma_mosque_jeddah', 5, 'Go at sunset. The reflections on the water are beautiful.', '2d'),
    const Review('Khalid', 'al_soudah_abha', 5, 'Take a jacket even in summer.', '5d'),
    const Review('Aisha', 'tokyo_camii_tokyo', 5, 'Welcoming staff and a lovely Turkish market downstairs.', '1w'),
    const Review('Tariq', 'jerash_jerash', 5, 'Do not miss the chariot show at the hippodrome.', '2w'),
    const Review('Maryam', 'anse_source_d_argent_la_digue', 5, 'Come at low tide for the best pools.', '1w'),
    const Review('Hamad', 'uzungol_trabzon', 4, 'Busy in August, but beautiful early in the morning.', '3w'),
    const Review('Lina', 'grand_mosque_of_paris_paris', 5, 'The tea room in the garden is a little piece of Andalusia.', '1w'),
    const Review('Omar', 'path_of_the_gods_amalfi_coast', 5, 'Start in Bomerano and finish in Positano.', '3w'),
    const Review('Sara', 'le_sirenuse_amalfi_coast', 5, 'The view from the terrace is unforgettable.', '1mo'),
    const Review('Huda', 'maroush_london', 4, 'Great shawarma late at night on Edgware Road.', '2w'),
    const Review('Faisal', 'nusr_et_steakhouse_istanbul', 3, 'Very expensive. Fun to see the show once.', '3w', recommended: false),
    const Review('Yusuf', 'selimiye_mosque_edirne', 5, 'Even more beautiful than the Istanbul mosques. Worth the trip.', '1mo'),
    const Review('Abdullah', 'national_museum_of_qatar_doha', 5, 'World-class storytelling about Qatar\'s history.', '2w'),
    const Review('Reem', 'dubai_aquarium_underwater_zoo_dubai', 4, 'Great for kids. Buy tickets online for less queueing.', '3d'),
  ];

  final List<Trip> trips = [
    Trip(
      name: 'Kyoto in Spring',
      city: 'Kyoto, Japan',
      dates: 'Apr 3 – Apr 10',
      places: [placeById('fushimi'), placeById('kinkaku'), placeById('arashiyama')],
    ),
    Trip(
      name: 'AlUla Weekend',
      city: 'AlUla, Saudi Arabia',
      dates: 'Dec 11 – Dec 14',
      places: [placeById('madain')],
    ),
  ];

  /// The user's own travel lists
  final List<TravelList> lists = [
    TravelList('Hidden corners of the world', [
      placeById('chefchaouen'),
      placeById('cappadocia'),
      placeById('cinque'),
      placeById('arashiyama'),
    ]),
    TravelList('Where I would stay again', [
      placeById('mamounia'),
      placeById('raffles'),
      placeById('pera'),
    ]),
  ];

  /// Lists shared by other travelers
  final List<TravelList> community = [
    TravelList('Quiet corners of Kyoto',
        [placeById('fushimi'), placeById('arashiyama'), placeById('kinkaku')],
        author: 'Lina', likes: 421),
    TravelList('Ancient wonders to see once',
        [placeById('petra'), placeById('machu'), placeById('giza'), placeById('madain'), placeById('acropolis')],
        author: 'Yusuf', likes: 806),
    TravelList('Palaces worth a night',
        [placeById('mamounia'), placeById('raffles'), placeById('taj'), placeById('pera')],
        author: 'Sara', likes: 530),
    TravelList('Tables I would fly for',
        [placeById('jiro'), placeById('michele'), placeById('katz'), placeById('tortoni')],
        author: 'Faisal', likes: 312),
    TravelList('Halal food trail around the world',
        [placeById('gyumon_tokyo'), placeById('hameediyah_penang'), placeById('maroush_london'), placeById('al_mallah_dubai'), placeById('kebapc_iskender_bursa'), placeById('tunday_kababi_lucknow')],
        author: 'Huda', likes: 912),
    TravelList('Mosques you must see once',
        [placeById('tokyo_camii_tokyo'), placeById('crystal_mosque_kuala_terengganu'), placeById('selimiye_mosque_edirne'), placeById('mosque_of_ibn_tulun_cairo'), placeById('al_rahma_mosque_jeddah')],
        author: 'Aisha', likes: 1204),
    TravelList('Summer escapes from the Gulf heat',
        [placeById('al_soudah_abha'), placeById('uzungol_trabzon'), placeById('jebel_akhdar_nizwa'), placeById('cameron_highlands_cameron_highlands'), placeById('wadi_darbat_salalah')],
        author: 'Khalid', likes: 688),
    TravelList('Beaches worth the flight',
        [placeById('obhur_jeddah'), placeById('anse_source_d_argent_la_digue'), placeById('giftun_island_hurghada'), placeById('rasdhoo_alif_alif_atoll'), placeById('nusa_dua_beach_bali')],
        author: 'Maryam', likes: 540),
    TravelList('Family trips the kids will love',
        [placeById('dubai_aquarium_underwater_zoo_dubai'), placeById('tokyo_disneyland_urayasu'), placeById('ferrari_world_abu_dhabi'), placeById('global_village_dubai'), placeById('warner_bros_studio_tour_watford')],
        author: 'Reem', likes: 731),
  ];

  // ── Recommendations ─────────────────────────────────────────
  /// DHA'N's own picks: the best-rated places on the platform
  List<Place> get dhanPicks {
    final l = places.where((p) => p.rating >= 4.8).toList();
    l.sort((a, b) => b.rating.compareTo(a.rating));
    return l;
  }

  /// Places other travelers suggested (via posts or shared lists) -> who suggested
  Map<String, String> get suggestedBy {
    final m = <String, String>{};
    for (final p in posts) {
      if (p.user != 'Mohammed') m.putIfAbsent(p.placeId, () => p.user);
    }
    for (final l in community) {
      for (final pl in l.places) {
        m.putIfAbsent(pl.id, () => l.author);
      }
    }
    return m;
  }

  List<Place> get travelerPicks => suggestedBy.keys.map(placeById).toList();

  // ── Actions ─────────────────────────────────────────────────
  void toggleSaved(String id) {
    if (!saved.remove(id)) saved.add(id);
    notifyListeners();
  }

  void toggleVisited(String id) {
    if (visited.remove(id)) {
      visitDates.remove(id);
    } else {
      visited.add(id);
      final now = DateTime.now();
      visitDates.putIfAbsent(id, () => DateTime(now.year, now.month));
    }
    notifyListeners();
  }

  void toggleFavorite(String id) {
    if (!favorites.remove(id)) favorites.add(id);
    notifyListeners();
  }

  void toggleLike(Post p) {
    if (!likedPosts.remove(p)) likedPosts.add(p);
    notifyListeners();
  }

  void toggleFollow(String name) {
    if (!following.remove(name)) following.add(name);
    notifyListeners();
  }

  void setFavCountries(List<String> l) {
    favCountries = List.of(l.take(4));
    notifyListeners();
  }

  void updateProfile(String n, String b) {
    if (n.trim().isNotEmpty) displayName = n.trim();
    bio = b.trim();
    auth.saveProfile(displayName, bio);
    notifyListeners();
  }

  void addPost(Post p, {bool? recommended, DateTime? visitedOn}) {
    posts.insert(0, p);
    visited.add(p.placeId);
    // a rated experience is also the traveler's review of that place
    // (it replaces an older review of theirs, so there is one per place)
    if (p.stars > 0) {
      reviews.removeWhere((r) => r.user == p.user && r.placeId == p.placeId);
      reviews.insert(
          0,
          Review(p.user, p.placeId, p.stars, p.text, p.when,
              recommended: recommended ?? p.stars >= 3, photo: p.photo, visited: visitedOn));
    }
    notifyListeners();
  }

  /// Replaces a review; the matching feed post (same traveler and place) follows the edit
  void updateReview(Review old, Review r) {
    final i = reviews.indexOf(old);
    if (i < 0) return;
    reviews[i] = r;
    final pi = posts.indexWhere((x) => x.user == old.user && x.placeId == old.placeId);
    if (pi >= 0) {
      final x = posts[pi];
      posts[pi] = Post(x.user, x.placeId, r.stars, r.text, x.when, x.likes, photo: r.photo);
    }
    notifyListeners();
  }

  /// Deletes a review and the feed post that shared it
  void deleteReview(Review r) {
    reviews.remove(r);
    posts.removeWhere((x) => x.user == r.user && x.placeId == r.placeId);
    notifyListeners();
  }

  void addReview(Review r) {
    reviews.removeWhere((x) => x.user == r.user && x.placeId == r.placeId);
    reviews.insert(0, r);
    visited.add(r.placeId);
    notifyListeners();
  }

  void addTrip(Trip t) {
    trips.insert(0, t);
    notifyListeners();
  }

  bool addPlaceToTrip(Trip t, Place p) {
    if (t.places.any((x) => x.id == p.id)) return false;
    t.places.add(p);
    notifyListeners();
    return true;
  }

  void updateTrip(Trip t, {required String name, required String city, required String dates}) {
    t
      ..name = name
      ..city = city
      ..dates = dates;
    notifyListeners();
  }

  void deleteTrip(Trip t) {
    trips.remove(t);
    notifyListeners();
  }

  void removePlaceFromTrip(Trip t, Place p) {
    t.places.removeWhere((x) => x.id == p.id);
    notifyListeners();
  }

  void reorderTrip(Trip t, int oldIndex, int newIndex) {
    final p = t.places.removeAt(oldIndex);
    t.places.insert(newIndex, p);
    notifyListeners();
  }

  void addList(TravelList l) {
    lists.insert(0, l);
    notifyListeners();
  }

  bool addPlaceToList(TravelList l, Place p) {
    if (l.places.any((x) => x.id == p.id)) return false;
    l.places.add(p);
    notifyListeners();
    return true;
  }

  void setListPublic(TravelList l, bool v) {
    l.isPublic = v;
    notifyListeners();
  }

  void copyList(TravelList l) {
    lists.insert(0, TravelList('${l.title} (from ${l.author})', List.of(l.places)));
    notifyListeners();
  }

  int reviewCount(Place p) => p.reviews + reviews.where((r) => r.placeId == p.id).length;
}

final app = AppState();

/* ───────────────────────── PHOTOS (Wikipedia lead images) ───────────────────────── */

class WikiUrls {
  final String big, small;
  const WikiUrls(this.big, this.small);
}

final Map<String, Future<WikiUrls?>> _wikiCache = {};
const _ua = 'DhanApp/1.0 (university project)';
const _imgHeaders = {'User-Agent': _ua};

Future<WikiUrls?> wikiUrls(String title) =>
    _wikiCache.putIfAbsent(title, () async {
      try {
        final client = HttpClient()..userAgent = _ua;
        final req = await client.getUrl(Uri.parse(
            'https://en.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(title)}'));
        req.headers.set(tr('Accept'), 'application/json');
        final res = await req.close().timeout(const Duration(seconds: 15));
        if (res.statusCode != 200) {
          client.close();
          return null;
        }
        final body = await res.transform(utf8.decoder).join();
        client.close();
        final json = jsonDecode(body) as Map<String, dynamic>;
        final thumb = (json['thumbnail'] as Map?)?['source'] as String?;
        if (thumb == null) return null;
        final big = thumb.replaceFirstMapped(RegExp(r'/\d+px-'), (m) => '/960px-');
        return WikiUrls(big, thumb);
      } catch (_) {
        return null;
      }
    });

class WikiImage extends StatelessWidget {
  final String title;
  final IconData fallbackIcon;
  const WikiImage(this.title, {super.key, this.fallbackIcon = Icons.landscape_rounded});

  Widget _fallback(BuildContext context) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [context.c.surface2, context.c.surface],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(child: Icon(fallbackIcon, color: context.c.muted)),
      );

  Widget _img(BuildContext context, String url, Widget Function() onError) {
    return Image.network(
      url,
      headers: _imgHeaders,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      frameBuilder: (ctx, child, frame, sync) => sync
          ? child
          : AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 450),
              child: child,
            ),
      errorBuilder: (ctx, e, s) => onError(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: context.c.surface2),
        FutureBuilder<WikiUrls?>(
          future: wikiUrls(title),
          builder: (ctx, snap) {
            if (snap.connectionState != ConnectionState.done) return const SizedBox.shrink();
            final u = snap.data;
            if (u == null) return _fallback(ctx);
            return _img(ctx, u.big, () => _img(ctx, u.small, () => _fallback(ctx)));
          },
        ),
      ],
    );
  }
}

/* ───────────────────────── SHARED WIDGETS ───────────────────────── */

class Shade extends StatelessWidget {
  final bool strong;
  const Shade({super.key, this.strong = false});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0x00000000),
              const Color(0x00000000),
              Color(strong ? 0xE6000000 : 0xCC000000),
            ],
            stops: const [0, 0.4, 1],
          ),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.h(22)),
          ),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Text(action!,
                  style: TextStyle(color: context.c.accent, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

class Stars extends StatelessWidget {
  final int n;
  final double size;
  const Stars(this.n, {super.key, this.size = 16});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          5,
          (i) => Icon(Icons.star_rounded,
              size: size, color: i < n ? context.c.star : const Color(0x44999999)),
        ),
      );
}

class Avatar extends StatelessWidget {
  final String name;
  final double size;
  const Avatar(this.name, {super.key, this.size = 36});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [context.c.accent, context.c.accent2],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Text(name[0],
            style: TextStyle(
                fontWeight: FontWeight.w800, fontSize: size * 0.42, color: kWhite)),
      );
}

class Chip2 extends StatelessWidget {
  final String label;
  final bool selected;
  final IconData? icon;
  final VoidCallback? onTap;
  const Chip2(this.label, {super.key, this.selected = false, this.icon, this.onTap});
  @override
  Widget build(BuildContext context) {
    final fg = selected ? context.c.onAccent : context.c.text;
    final text = Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13));
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsetsDirectional.only(end: 8),
        padding: EdgeInsets.symmetric(horizontal: icon == null ? 16 : 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? context.c.accent : context.c.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: selected ? context.c.accent : context.c.line),
        ),
        child: icon == null
            ? text
            : Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 16, color: selected ? fg : context.c.accent),
                const SizedBox(width: 6),
                text,
              ]),
      ),
    );
  }
}

class RoundIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;
  const RoundIcon(this.icon, {super.key, this.onTap, this.color});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: context.c.surface,
            shape: BoxShape.circle,
            border: Border.all(color: context.c.line),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
      );
}

class ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool filled;
  final VoidCallback onTap;
  const ActionButton(this.icon, this.label, {super.key, this.filled = false, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final fg = filled ? context.c.onAccent : context.c.text;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: filled ? context.c.accent : context.c.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: filled ? context.c.accent : context.c.line),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: fg),
            const SizedBox(width: 8),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: fg, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}

class RatingPill extends StatelessWidget {
  final double rating;
  const RatingPill(this.rating, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0x99000000),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.star_rounded, size: 14, color: context.c.star),
          const SizedBox(width: 3),
          Text(rating.toStringAsFixed(1),
              style: const TextStyle(color: kWhite, fontWeight: FontWeight.w800, fontSize: 12)),
        ]),
      );
}

const kHalalGreen = Color(0xFF1FA971);

/// Quality mark shown on restaurants that serve halal food
class HalalBadge extends StatelessWidget {
  final bool compact;
  final bool onPhoto;
  const HalalBadge({super.key, this.compact = false, this.onPhoto = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 10, vertical: compact ? 3 : 5),
        decoration: BoxDecoration(
          color: onPhoto ? kHalalGreen : kHalalGreen.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kHalalGreen, width: 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.verified_rounded, size: compact ? 12 : 15, color: onPhoto ? kWhite : kHalalGreen),
          const SizedBox(width: 4),
          Text(tr('HALAL'),
              style: TextStyle(
                  color: onPhoto ? kWhite : kHalalGreen,
                  fontWeight: FontWeight.w900,
                  fontSize: compact ? 10 : 11.5,
                  letterSpacing: 0.8)),
        ]),
      );
}

void openPlace(BuildContext ctx, Place p) =>
    Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => PlacePage(p)));

/// Opens the place in Google Maps (the app if installed, otherwise the browser)
Future<void> openInMaps(BuildContext ctx, Place p) async {
  final uri = Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': '${p.name}, ${p.city}, ${p.country}',
  });
  final m = ScaffoldMessenger.of(ctx);
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    snack(m, tr('Could not open Google Maps'));
  }
}

void openCity(BuildContext ctx, City city) =>
    Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => CityPage(city)));

void snack(ScaffoldMessengerState m, String msg) {
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(msg),
    behavior: SnackBarBehavior.floating,
    duration: const Duration(seconds: 2),
  ));
}

/// Wide landscape card used in horizontal carousels (restaurants, stays…)
class PlaceCard extends StatelessWidget {
  final Place place;
  final double width, height;
  final String? tag;
  const PlaceCard(this.place, {super.key, this.width = 260, this.height = 200, this.tag});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => openPlace(context, place),
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(fit: StackFit.expand, children: [
            WikiImage(place.img, fallbackIcon: catIcon[place.cat]!),
            const Shade(strong: true),
            PositionedDirectional(top: 12, end: 12, child: RatingPill(place.rating)),
            if (place.halal)
              const PositionedDirectional(top: 46, end: 12, child: HalalBadge(compact: true, onPhoto: true)),
            if (tag != null || place.price.isNotEmpty)
              PositionedDirectional(
                top: 12,
                start: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0x99000000),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(tag ?? place.price,
                      style: const TextStyle(
                          color: kWhite, fontWeight: FontWeight.w800, fontSize: 12)),
                ),
              ),
            PositionedDirectional(
              start: 14,
              end: 14,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(place.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.h(18, color: kWhite)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Icon(Icons.location_on_outlined, size: 14, color: context.c.accent),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(loc(place),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: kWhite80, fontSize: 12.5)),
                    ),
                  ]),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Horizontal list row (Letterboxd-style): poster, title, meta, rating
class PlaceRow extends StatelessWidget {
  final Place place;
  final VoidCallback? onTap;
  final Widget? trailing;
  final String? caption;
  const PlaceRow(this.place, {super.key, this.onTap, this.trailing, this.caption});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap ?? () => openPlace(context, place),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          SizedBox(
            width: 62,
            height: 93,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: WikiImage(place.img, fallbackIcon: catIcon[place.cat]!),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(place.name,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: context.h(17)),
                const SizedBox(height: 3),
                Text(loc(place),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.c.muted, fontSize: 13)),
                const SizedBox(height: 7),
                Row(children: [
                  Icon(catIcon[place.cat], size: 14, color: context.c.accent),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(catSingular[place.cat]!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.c.accent, fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 12),
                  Icon(Icons.star_rounded, size: 15, color: context.c.star),
                  const SizedBox(width: 2),
                  Text(place.rating.toStringAsFixed(1),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                  if (place.halal) ...[
                    const SizedBox(width: 10),
                    const HalalBadge(compact: true),
                  ],
                ]),
                if (caption != null) ...[
                  const SizedBox(height: 5),
                  Text(caption!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: context.c.muted, fontSize: 12, fontStyle: FontStyle.italic)),
                ],
              ],
            ),
          ),
          trailing ?? Icon(Icons.chevron_right_rounded, color: context.c.muted),
        ]),
      ),
    );
  }
}

/// Portrait poster tile (2:3) – used for favourites and grids
class PosterTile extends StatelessWidget {
  final String img, title;
  final String? subtitle;
  /// Small extra line with a calendar icon, e.g. when the place was visited
  final String? note;
  final VoidCallback? onTap;
  final double titleSize;
  const PosterTile({
    super.key,
    required this.img,
    required this.title,
    this.subtitle,
    this.note,
    this.onTap,
    this.titleSize = 13.5,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 2 / 3,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: context.c.line, width: 1),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: Stack(fit: StackFit.expand, children: [
              WikiImage(img),
              const Shade(strong: true),
              PositionedDirectional(
                start: 7,
                end: 7,
                bottom: 8,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.h(titleSize, color: kWhite)),
                    if (subtitle != null)
                      Text(subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: kWhite80, fontSize: 9.5)),
                    if (note != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(children: [
                          Icon(Icons.event_available_rounded, size: 10, color: context.c.star),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(note!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: kWhite, fontSize: 9.5, fontWeight: FontWeight.w700)),
                          ),
                        ]),
                      ),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  const EmptyState(this.icon, this.title, this.subtitle, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(32, 36, 32, 36),
        child: Column(children: [
          Icon(icon, size: 42, color: context.c.muted),
          const SizedBox(height: 12),
          Text(title, style: context.h(18)),
          const SizedBox(height: 6),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.c.muted, height: 1.4)),
        ]),
      );
}

class SectionLabel extends StatelessWidget {
  final String text;
  final String? trailing;
  final VoidCallback? onTrailing;
  const SectionLabel(this.text, {super.key, this.trailing, this.onTrailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(text,
                    style: TextStyle(
                        color: context.c.muted,
                        fontSize: 12,
                        letterSpacing: 1.6,
                        fontWeight: FontWeight.w800)),
                if (trailing != null)
                  GestureDetector(
                    onTap: onTrailing,
                    child: Text(trailing!,
                        style: TextStyle(
                            color: onTrailing != null ? context.c.accent : context.c.muted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Divider(height: 1, color: context.c.line, thickness: 1),
          ],
        ),
      );
}

/// A travel list row with overlapped posters (Letterboxd-style)
class ListRow extends StatelessWidget {
  final TravelList list;
  const ListRow(this.list, {super.key});

  @override
  Widget build(BuildContext context) {
    final n = list.places.length < 4 ? list.places.length : 4;
    final mine = list.author == 'Mohammed';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ListPage(list))),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(children: [
          SizedBox(
            width: 150,
            height: 90,
            child: Stack(children: [
              for (var i = n - 1; i >= 0; i--)
                PositionedDirectional(
                  start: i * 30.0,
                  child: Container(
                    width: 60,
                    height: 90,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: context.c.bg, width: 2),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: WikiImage(list.places[i].img),
                    ),
                  ),
                ),
              if (list.places.isEmpty)
                Container(
                  width: 60,
                  height: 90,
                  decoration: BoxDecoration(
                    color: context.c.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: context.c.line),
                  ),
                  child: Icon(Icons.list_alt_rounded, color: context.c.muted),
                ),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(list.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.h(17)),
                const SizedBox(height: 4),
                Text(
                    '${nPlaces(list.places.length)} · ${mine ? (list.isPublic ? tr('shared') : tr('private')) : '${tr('by')} ${list.author}'}',
                    style: TextStyle(color: context.c.muted, fontSize: 13)),
                if (list.likes > 0) ...[
                  const SizedBox(height: 4),
                  Row(children: [
                    Icon(Icons.favorite_rounded, size: 13, color: context.c.accent),
                    const SizedBox(width: 4),
                    Text('${list.likes}', style: TextStyle(color: context.c.muted, fontSize: 12.5)),
                  ]),
                ],
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class TravelerCard extends StatelessWidget {
  final TravelerUser user;
  const TravelerCard(this.user, {super.key});

  @override
  Widget build(BuildContext context) {
    final following = app.following.contains(user.name);
    return GestureDetector(
      onTap: () => openUser(context, user.name),
      child: Container(
        width: 150,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.c.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: context.c.line),
        ),
        child: Column(
          children: [
            Avatar(user.name, size: 60),
            const SizedBox(height: 10),
            Text(user.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.h(17)),
            const SizedBox(height: 2),
            Text(user.home,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.c.muted, fontSize: 12.5)),
            const Spacer(),
            GestureDetector(
              onTap: () => app.toggleFollow(user.name),
              child: Container(
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: following ? Colors.transparent : context.c.accent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: following ? context.c.line : context.c.accent),
                ),
                child: Text(following ? (isAr ? 'تتابعه' : 'Following') : tr('Follow'),
                    style: TextStyle(
                        color: following ? context.c.text : context.c.onAccent,
                        fontWeight: FontWeight.w800,
                        fontSize: 13)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void openUser(BuildContext ctx, String name) {
  final u = userByName(name);
  if (u == null) return;
  Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => UserPage(u)));
}

InputDecoration fieldDecoration(BuildContext context, String hint) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: context.c.muted),
      filled: true,
      fillColor: context.c.surface2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );

/* ───────────────────────── BOTTOM SHEETS ───────────────────────── */

Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.c.surface,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: SafeArea(child: builder(ctx)),
    ),
  );
}

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.only(top: 10, bottom: 6),
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: context.c.line,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );
}

void showThemePicker(BuildContext context) {
  showSheet<void>(
    context,
    (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 8),
          Text(tr('Appearance'), style: ctx.h(22)),
          const SizedBox(height: 4),
          Text(tr('Choose how DHA\'N looks. You can change it any time.'),
              style: TextStyle(color: ctx.c.muted)),
          const SizedBox(height: 18),
          _ThemeOption(
            kind: ThemeKind.festive,
            title: tr('Festive'),
            subtitle: tr('Light, sunny and playful'),
            swatches: const [Color(0xFFFFECD1), Color(0xFF15616D), Color(0xFFFF7D00)],
          ),
          const SizedBox(height: 12),
          _ThemeOption(
            kind: ThemeKind.midnight,
            title: tr('Midnight'),
            subtitle: tr('Dark, cinematic and refined'),
            swatches: const [Color(0xFF001524), Color(0xFFFF7D00), Color(0xFF15616D)],
          ),
        ],
      ),
    ),
  );
}

class _ThemeOption extends StatelessWidget {
  final ThemeKind kind;
  final String title, subtitle;
  final List<Color> swatches;
  const _ThemeOption({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.swatches,
  });

  @override
  Widget build(BuildContext context) {
    final selected = themeKind.value == kind;
    return GestureDetector(
      onTap: () {
        themeKind.value = kind;
        Navigator.pop(context);
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.c.surface2,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? context.c.accent : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 72,
              height: 34,
              child: Stack(
                children: [
                  for (var i = 0; i < swatches.length; i++)
                    PositionedDirectional(
                      start: i * 20.0,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: swatches[i],
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0x33888888)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(subtitle, style: TextStyle(color: context.c.muted, fontSize: 13)),
                ],
              ),
            ),
            if (selected) Icon(Icons.check_circle_rounded, color: context.c.accent),
          ],
        ),
      ),
    );
  }
}

/// Lets the user choose any place; returns it.
Future<Place?> pickPlace(BuildContext context, {String title = 'Choose a place'}) {
  return showSheet<Place>(context, (ctx) => _PlacePicker(title));
}

class _PlacePicker extends StatefulWidget {
  final String title;
  const _PlacePicker(this.title);
  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  int tab = 0;
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final who = app.suggestedBy;
    final searching = search.text.trim().isNotEmpty;
    final List<Place> list = searching
        ? searchPlaces(search.text)
        : tab == 0
            ? app.dhanPicks
            : tab == 1
                ? app.travelerPicks
                : places;
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.78,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            child: Text(widget.title, style: context.h(22)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              cursorColor: context.c.accent,
              decoration: fieldDecoration(context, tr('Search a place, city or country')).copyWith(
                prefixIcon: Icon(Icons.search_rounded, color: context.c.muted),
              ),
            ),
          ),
          if (!searching)
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                Chip2(tr("DHA'N picks"), selected: tab == 0, onTap: () => setState(() => tab = 0)),
                Chip2(tr('Suggested by travelers'),
                    selected: tab == 1, onTap: () => setState(() => tab = 1)),
                Chip2(tr('All places'), selected: tab == 2, onTap: () => setState(() => tab = 2)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                for (final p in list)
                  PlaceRow(
                    p,
                    caption: searching
                        ? null
                        : tab == 0
                        ? tr("Recommended by DHA'N")
                        : tab == 1
                            ? '${tr('Suggested by')} ${who[p.id]}'
                            : null,
                    onTap: () => Navigator.pop(context, p),
                    trailing: Icon(Icons.add_circle_outline_rounded, color: context.c.accent),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/* ───────────────────────── WRITE A REVIEW ───────────────────────── */

/// Places matching a search (name, city, country — English or Arabic), popular first
List<Place> searchPlaces(String query, {int limit = 40}) {
  final raw = query.trim();
  final q = fold(_arSearch[raw] ?? raw);
  final hits = places.where((p) =>
      q.isEmpty ||
      searchKey(p).contains(q) ||
      cn(p.country).contains(raw));
  int match(Place p) {
    final n = fold(p.name);
    return n.startsWith(q) ? 0 : (n.contains(q) ? 1 : 2);
  }

  final by = placeComparator(PlaceSort.popular);
  return (hits.toList()
        ..sort((a, b) {
          final d = match(a) - match(b);
          return d != 0 ? d : by(a, b);
        }))
      .take(limit)
      .toList();
}

/// Opens the review page; with [place] it starts on that place, otherwise with a search
void showReviewSheet(BuildContext context, [Place? place]) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => WriteReviewPage(initialPlace: place)));
}

const _ratingWords = ['', 'Terrible', 'Poor', 'Okay', 'Good', 'Excellent'];

/// Write a review: find the place, add your photo, rate it, and optionally share it to the feed
class WriteReviewPage extends StatefulWidget {
  final Place? initialPlace;
  /// When set, the page edits this review instead of writing a new one
  final Review? editing;
  const WriteReviewPage({super.key, this.initialPlace, this.editing});
  @override
  State<WriteReviewPage> createState() => _WriteReviewPageState();
}

class _WriteReviewPageState extends State<WriteReviewPage> {
  late final Review? old = widget.editing;
  late Place? place = old != null ? placeById(old!.placeId) : widget.initialPlace;
  late String? photo = old?.photo; // path of the traveler's own photo
  late int stars = old?.stars ?? 0;
  late bool recommend = old?.recommended ?? true;
  late DateTime? visited =
      old != null ? old!.visited : DateTime(DateTime.now().year, DateTime.now().month);
  bool toFeed = true;
  final search = TextEditingController();
  late final text = TextEditingController(text: old?.text ?? '');

  bool get editing => old != null;

  Future<void> pickVisitDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: visited ?? now,
      firstDate: DateTime(1990),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
      helpText: tr('WHEN DID YOU VISIT?'),
    );
    if (d != null) setState(() => visited = DateTime(d.year, d.month));
  }

  @override
  void dispose() {
    search.dispose();
    text.dispose();
    super.dispose();
  }

  bool get ready => place != null && stars > 0;

  Future<void> addPhoto() async {
    final source = await showSheet<ImageSource>(
      context,
      (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SheetHandle(),
          _SheetTile(Icons.photo_library_outlined, tr('Choose from gallery'), tr('Pick a photo you took'),
              () => Navigator.pop(ctx, ImageSource.gallery)),
          _SheetTile(Icons.photo_camera_outlined, tr('Take a photo'), tr('Use your camera'),
              () => Navigator.pop(ctx, ImageSource.camera)),
        ]),
      ),
    );
    if (source == null) return;
    try {
      final f = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 85);
      if (f != null && mounted) setState(() => photo = f.path);
    } catch (_) {
      if (mounted) snack(ScaffoldMessenger.of(context), tr('Could not open your photos'));
    }
  }

  void submit() {
    final m = ScaffoldMessenger.of(context);
    if (place == null) return snack(m, tr('Choose a place first'));
    if (stars == 0) return snack(m, tr('Tap the stars to rate this place first'));
    final body = text.text.trim().isEmpty ? 'Great place.' : text.text.trim();
    if (editing) {
      app.updateReview(
          old!,
          Review(old!.user, old!.placeId, stars, body, old!.when,
              recommended: recommend, photo: photo, visited: visited));
      Navigator.pop(context);
      snack(m, tr('Review updated'));
      return;
    }
    if (toFeed) {
      // a feed post also records the review (see AppState.addPost)
      app.addPost(Post('Mohammed', place!.id, stars, body, 'now', 0, photo: photo),
          recommended: recommend, visitedOn: visited);
    } else {
      app.addReview(Review('Mohammed', place!.id, stars, body, 'now',
          recommended: recommend, photo: photo, visited: visited));
    }
    Navigator.pop(context);
    snack(m, toFeed ? tr('Review posted and shared') : tr('Review posted'));
  }

  Widget label(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
        child: Text(t,
            style: TextStyle(
                color: context.c.muted, fontSize: 12, letterSpacing: 1.4, fontWeight: FontWeight.w800)),
      );

  Widget photoBox({required Widget child, String? caption, Widget? corner}) => Expanded(
        child: AspectRatio(
          aspectRatio: 3 / 4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(fit: StackFit.expand, children: [
              child,
              if (caption != null) ...[
                const IgnorePointer(child: Shade()),
                PositionedDirectional(
                  start: 10,
                  bottom: 10,
                  end: 10,
                  child: Text(caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kWhite, fontWeight: FontWeight.w800, fontSize: 12.5)),
                ),
              ],
              if (corner != null) PositionedDirectional(top: 8, end: 8, child: corner),
            ]),
          ),
        ),
      );

  Widget toggle(IconData icon, String title, String sub, bool value, ValueChanged<bool> onChanged) =>
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(
          color: context.c.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.c.line),
        ),
        child: Row(children: [
          Icon(icon, color: context.c.accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(sub, style: TextStyle(color: context.c.muted, fontSize: 12)),
            ]),
          ),
          Switch(value: value, activeTrackColor: context.c.accent, onChanged: onChanged),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final results = place == null ? searchPlaces(search.text) : const <Place>[];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.c.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(editing ? tr('Edit review') : tr('Write a review'), style: context.h(22)),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          label(tr('WHICH PLACE?')),
          if (place == null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: search,
                autofocus: widget.initialPlace == null,
                onChanged: (_) => setState(() {}),
                cursorColor: context.c.accent,
                decoration: fieldDecoration(context, tr('Search a place, city or country')).copyWith(
                  prefixIcon: Icon(Icons.search_rounded, color: context.c.muted),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Text(search.text.trim().isEmpty ? tr('POPULAR PLACES') : nPlaces(results.length, caps: true),
                  style: TextStyle(
                      color: context.c.muted, fontSize: 11.5, letterSpacing: 1.3, fontWeight: FontWeight.w800)),
            ),
            if (results.isEmpty)
              EmptyState(Icons.search_off_rounded, tr('No places found'), tr('Try another name, city or category.')),
            for (final p in results.take(25))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: PlaceRow(p,
                    onTap: () => setState(() => place = p),
                    trailing: Icon(Icons.add_circle_outline_rounded, color: context.c.accent)),
              ),
          ] else ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: context.c.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.c.accent),
                ),
                child: PlaceRow(place!,
                    onTap: () {},
                    trailing: editing
                        ? null
                        : TextButton(
                            onPressed: () => setState(() => place = null),
                            child: Text(tr('Change'),
                                style: TextStyle(color: context.c.accent, fontWeight: FontWeight.w800)),
                          )),
              ),
            ),
            label(tr('YOUR RATING')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                for (var i = 1; i <= 5; i++)
                  GestureDetector(
                    onTap: () => setState(() {
                      stars = i;
                      recommend = i >= 3;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: AnimatedScale(
                        scale: i <= stars ? 1.08 : 1,
                        duration: const Duration(milliseconds: 150),
                        child: Icon(Icons.star_rounded,
                            size: 44, color: i <= stars ? context.c.star : const Color(0x44999999)),
                      ),
                    ),
                  ),
                const SizedBox(width: 10),
                Text(stars == 0 ? tr('Tap to rate') : tr(_ratingWords[stars]),
                    style: TextStyle(
                        color: stars == 0 ? context.c.muted : context.c.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 15)),
              ]),
            ),
            label(tr('WHEN DID YOU VISIT?')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GestureDetector(
                onTap: pickVisitDate,
                child: Container(
                  height: 54,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: context.c.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.c.line),
                  ),
                  child: Row(children: [
                    Icon(Icons.event_rounded, color: context.c.accent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(visited == null ? tr('Add the month you visited') : monthYear(visited!),
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: visited == null ? context.c.muted : context.c.text)),
                    ),
                    if (visited != null)
                      GestureDetector(
                        onTap: () => setState(() => visited = null),
                        child: Icon(Icons.close_rounded, size: 20, color: context.c.muted),
                      )
                    else
                      Icon(Icons.unfold_more_rounded, color: context.c.muted),
                  ]),
                ),
              ),
            ),
            label(tr('YOUR REVIEW')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: text,
                minLines: 4,
                maxLines: 8,
                maxLength: 500,
                cursorColor: context.c.accent,
                decoration: fieldDecoration(context, tr('What did you love? Any tips for other travelers?')),
              ),
            ),
            label(tr('PHOTOS')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(children: [
                if (photo == null)
                  Expanded(
                    child: GestureDetector(
                      onTap: addPhoto,
                      child: AspectRatio(
                        aspectRatio: 3 / 4,
                        child: Container(
                          decoration: BoxDecoration(
                            color: context.c.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: context.c.accent, width: 1.5),
                          ),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.add_a_photo_outlined, color: context.c.accent, size: 34),
                            const SizedBox(height: 8),
                            Text(tr('Add your photo'),
                                style: TextStyle(color: context.c.accent, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(tr('Optional'), style: TextStyle(color: context.c.muted, fontSize: 12)),
                          ]),
                        ),
                      ),
                    ),
                  )
                else
                  photoBox(
                    child: Image.file(File(photo!), fit: BoxFit.cover),
                    caption: tr('Your photo'),
                    corner: RoundIcon(Icons.close_rounded, onTap: () => setState(() => photo = null)),
                  ),
                const SizedBox(width: 12),
                photoBox(
                  child: WikiImage(place!.img, fallbackIcon: catIcon[place!.cat]!),
                  caption: tr('Place photo'),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(tr('Your photo shows first; the place photo stays in the post too.'),
                  style: TextStyle(color: context.c.muted, fontSize: 12)),
            ),
            const SizedBox(height: 22),
            toggle(Icons.thumb_up_alt_outlined, tr('I recommend this place'),
                tr('Shown with your review'), recommend, (v) => setState(() => recommend = v)),
            if (!editing) ...[
              const SizedBox(height: 10),
              toggle(Icons.public_rounded, tr('Share to the community feed'),
                  tr('Your followers will see it on Home'), toFeed, (v) => setState(() => toFeed = v)),
            ],
            if (editing)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Center(
                  child: TextButton.icon(
                    onPressed: () async {
                      if (await confirmDeleteReview(context, old!) && context.mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE5484D)),
                    label: Text(tr('Delete review'),
                        style: const TextStyle(color: Color(0xFFE5484D), fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
          ],
        ],
      ),
      bottomNavigationBar: place == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: AnimatedOpacity(
                  opacity: ready ? 1 : 0.45,
                  duration: const Duration(milliseconds: 150),
                  child: ActionButton(editing ? Icons.check_rounded : Icons.send_rounded,
                      editing ? tr('Save changes') : tr('Post review'),
                      filled: true, onTap: submit),
                ),
              ),
            ),
    );
  }
}

const _arMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];
const _enMonths = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "March 2025" / "مارس 2025"
String monthYear(DateTime d) => '${(isAr ? _arMonths : _enMonths)[d.month - 1]} ${d.year}';

/// "Mar 2025" / "مارس 2025"
String monthYearShort(DateTime d) => '${isAr ? _arMonths[d.month - 1] : months[d.month - 1]} ${d.year}';

/// "Visited · March 2025" shown on a review
class VisitedLine extends StatelessWidget {
  final DateTime date;
  const VisitedLine(this.date, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Icon(Icons.event_available_rounded, size: 14, color: context.c.accent),
          const SizedBox(width: 5),
          Text('${tr('Visited')} · ${monthYear(date)}',
              style: TextStyle(color: context.c.muted, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// ⋯ on your own review: edit or delete it
void showReviewOptions(BuildContext context, Review r) {
  showSheet<void>(
    context,
    (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SheetHandle(),
        _SheetTile(Icons.edit_outlined, tr('Edit review'), tr('Rating, text, photo and visit date'), () {
          Navigator.pop(ctx);
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => WriteReviewPage(editing: r)));
        }),
        ListTile(
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: const Color(0x22E5484D), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE5484D)),
          ),
          title: Text(tr('Delete review'),
              style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFE5484D))),
          subtitle: Text(tr('Also removes it from the community feed'), style: TextStyle(color: ctx.c.muted)),
          onTap: () {
            Navigator.pop(ctx);
            confirmDeleteReview(context, r);
          },
        ),
      ]),
    ),
  );
}

/// Asks before deleting; returns true when the review was deleted
Future<bool> confirmDeleteReview(BuildContext context, Review r) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: ctx.c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(tr('Delete review?'), style: ctx.h(21)),
      content: Text(
          isAr
              ? 'سيتم حذف تقييمك لـ "${placeById(r.placeId).name}" من حسابك ومن صفحة المجتمع.'
              : 'Your review of "${placeById(r.placeId).name}" will be removed from your profile and the feed.',
          style: TextStyle(color: ctx.c.muted, height: 1.4)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(tr('Cancel'), style: TextStyle(color: ctx.c.text, fontWeight: FontWeight.w700)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tr('Delete'),
              style: const TextStyle(color: Color(0xFFE5484D), fontWeight: FontWeight.w800)),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  app.deleteReview(r);
  snack(messenger, tr('Review deleted'));
  return true;
}

/// The traveler's photo under their review
class ReviewPhoto extends StatelessWidget {
  final String path;
  const ReviewPhoto(this.path, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(width: 140, height: 170, child: Image.file(File(path), fit: BoxFit.cover)),
        ),
      );
}

/// Swipeable photos for a post: the traveler's own photo first, then the place photo
class PostPhotos extends StatefulWidget {
  final Post post;
  final Place place;
  const PostPhotos(this.post, this.place, {super.key});
  @override
  State<PostPhotos> createState() => _PostPhotosState();
}

class _PostPhotosState extends State<PostPhotos> {
  int page = 0;

  @override
  Widget build(BuildContext context) {
    final official = WikiImage(widget.place.img, fallbackIcon: catIcon[widget.place.cat]!);
    if (widget.post.photo == null) return official;
    return Stack(fit: StackFit.expand, children: [
      PageView(
        onPageChanged: (i) => setState(() => page = i),
        children: [Image.file(File(widget.post.photo!), fit: BoxFit.cover), official],
      ),
      PositionedDirectional(
        top: 58,
        start: 0,
        end: 0,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < 2; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: page == i ? 18 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: page == i ? kWhite : kWhite80,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ]),
      ),
    ]);
  }
}


/// Opens the full trip planner (country + filters). Optionally starts with a place.
void showTripSheet(BuildContext context, {Place? thenAdd}) {
  Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => TripBuilderPage(initialPlace: thenAdd)));
}

/// Edit / add a place / delete, from a trip card or the trip page
void showTripOptions(BuildContext context, Trip t, {bool popAfterDelete = false}) {
  showSheet<void>(
    context,
    (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SheetHandle(),
        _SheetTile(Icons.edit_outlined, tr('Edit trip'), tr('Name, destination and dates'), () {
          Navigator.pop(ctx);
          showEditTripSheet(context, t);
        }),
        _SheetTile(Icons.add_location_alt_outlined, tr('Add a place'), tr('Grow your itinerary'), () async {
          Navigator.pop(ctx);
          final messenger = ScaffoldMessenger.of(context);
          final p = await pickPlace(context, title: '${tr('Add to')} ${t.name}');
          if (p != null) snack(messenger, app.addPlaceToTrip(t, p) ? '${tr('Added')} ${p.name}' : tr('Already in this trip'));
        }),
        ListTile(
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: const Color(0x22E5484D), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE5484D)),
          ),
          title: Text(tr('Delete trip'),
              style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFE5484D))),
          subtitle: Text(tr('Remove it and its itinerary'), style: TextStyle(color: ctx.c.muted)),
          onTap: () async {
            Navigator.pop(ctx);
            if (await confirmDeleteTrip(context, t) && popAfterDelete && context.mounted) {
              Navigator.pop(context);
            }
          },
        ),
      ]),
    ),
  );
}

/// Asks before deleting; returns true when the trip was deleted
Future<bool> confirmDeleteTrip(BuildContext context, Trip t) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: ctx.c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(tr('Delete trip?'), style: ctx.h(21)),
      content: Text(isAr
          ? 'سيتم حذف "${t.name}" مع ${nPlaces(t.places.length)} مخطط لها.'
          : '"${t.name}" and its ${t.places.length} planned places will be removed.',
          style: TextStyle(color: ctx.c.muted, height: 1.4)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(tr('Cancel'), style: TextStyle(color: ctx.c.text, fontWeight: FontWeight.w700)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tr('Delete'),
              style: TextStyle(color: Color(0xFFE5484D), fontWeight: FontWeight.w800)),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  app.deleteTrip(t);
  snack(messenger, tr('Trip deleted'));
  return true;
}

void showEditTripSheet(BuildContext context, Trip t) {
  showSheet<void>(context, (ctx) => _EditTripForm(t));
}

class _EditTripForm extends StatefulWidget {
  final Trip trip;
  const _EditTripForm(this.trip);
  @override
  State<_EditTripForm> createState() => _EditTripFormState();
}

class _EditTripFormState extends State<_EditTripForm> {
  late final name = TextEditingController(text: widget.trip.name);
  late String? country;
  late String? city;
  late String dates = widget.trip.dates;

  @override
  void initState() {
    super.initState();
    // trip.city is "City, Country" or just "Country"
    final parts = widget.trip.city.split(', ');
    country = parts.last;
    city = parts.length > 1 ? parts.first : null;
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> pickDates() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
        context: context, firstDate: now, lastDate: DateTime(now.year + 3));
    if (r != null) {
      setState(() => dates =
          '${months[r.start.month - 1]} ${r.start.day} – ${months[r.end.month - 1]} ${r.end.day}');
    }
  }

  Widget label(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(t,
            style: TextStyle(
                color: context.c.muted, fontSize: 12, letterSpacing: 1.5, fontWeight: FontWeight.w800)),
      );

  Widget field(String emoji, String text, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: context.c.surface2,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(children: [
            Text(emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
            Icon(Icons.unfold_more_rounded, color: context.c.muted),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cityOptions = country == null
        ? <String>[]
        : (places.where((p) => p.country == country).map((p) => p.city).toSet().toList()..sort());
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SheetHandle(),
        const SizedBox(height: 8),
        Text(tr('Edit trip'), style: context.h(22)),
        label(tr('NAME')),
        TextField(
          controller: name,
          cursorColor: context.c.accent,
          decoration: fieldDecoration(context, tr('Trip name')),
        ),
        label(tr('DESTINATION')),
        field(countryByName(country ?? '')?.flag ?? '🌍', country == null ? tr('Choose a country') : cn(country!), () async {
          final c = await pickCountry(context);
          if (c != null) {
            setState(() {
              country = c.name;
              city = null;
            });
          }
        }),
        if (cityOptions.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              Chip2(tr('Any city'), selected: city == null, onTap: () => setState(() => city = null)),
              for (final c in cityOptions)
                Chip2(c, selected: city == c, onTap: () => setState(() => city = c)),
            ]),
          ),
        ],
        label(tr('DATES')),
        field('📅', dates, pickDates),
        const SizedBox(height: 22),
        ActionButton(Icons.check_rounded, tr('Save changes'), filled: true, onTap: () {
          if (country == null) return;
          app.updateTrip(
            widget.trip,
            name: name.text.trim().isEmpty ? (isAr ? 'رحلة إلى ${cn(country!)}' : 'Trip to $country') : name.text.trim(),
            city: city != null ? '$city, $country' : country!,
            dates: dates,
          );
          Navigator.pop(context);
        }),
      ]),
    );
  }
}

void showAddToTripSheet(BuildContext context, Place place) {
  final messenger = ScaffoldMessenger.of(context);
  showSheet<void>(
    context,
    (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 8),
          Text(tr('Add to a trip'), style: ctx.h(22)),
          const SizedBox(height: 4),
          Text(place.name, style: TextStyle(color: ctx.c.muted)),
          const SizedBox(height: 10),
          for (final t in app.trips)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                    color: ctx.c.surface2, borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.luggage_rounded, color: ctx.c.accent),
              ),
              title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${t.city} · ${nPlaces(t.places.length)}',
                  style: TextStyle(color: ctx.c.muted)),
              onTap: () {
                final ok = app.addPlaceToTrip(t, place);
                Navigator.pop(ctx);
                snack(messenger, ok ? '${tr('Added to')} ${t.name}' : '${tr('Already in')} ${t.name}');
              },
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: ctx.c.accent, borderRadius: BorderRadius.circular(14)),
              child: Icon(Icons.add_rounded, color: ctx.c.onAccent),
            ),
            title: Text(tr('New trip'), style: TextStyle(fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(ctx);
              showTripSheet(context, thenAdd: place);
            },
          ),
        ],
      ),
    ),
  );
}

void showNewListSheet(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  showSheet<void>(context, (ctx) => _ListForm(messenger));
}

class _ListForm extends StatefulWidget {
  final ScaffoldMessengerState messenger;
  const _ListForm(this.messenger);
  @override
  State<_ListForm> createState() => _ListFormState();
}

class _ListFormState extends State<_ListForm> {
  final title = TextEditingController();

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 8),
          Text(tr('New travel list'), style: context.h(22)),
          const SizedBox(height: 4),
          Text(tr('A collection of places to share. Different from a trip plan.'),
              style: TextStyle(color: context.c.muted)),
          const SizedBox(height: 14),
          TextField(
            controller: title,
            cursorColor: context.c.accent,
            decoration: fieldDecoration(context, tr('List name (e.g. Best coffee in the world)')),
          ),
          const SizedBox(height: 16),
          ActionButton(Icons.check_rounded, tr('Create list'), filled: true, onTap: () {
            app.addList(TravelList(
                title.text.trim().isEmpty ? 'Untitled list' : title.text.trim(), []));
            Navigator.pop(context);
            snack(widget.messenger, tr('List created. Open it from your profile to add places.'));
          }),
        ],
      ),
    );
  }
}

void showAddToListSheet(BuildContext context, Place place) {
  final messenger = ScaffoldMessenger.of(context);
  showSheet<void>(
    context,
    (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 8),
          Text(tr('Add to a travel list'), style: ctx.h(22)),
          const SizedBox(height: 4),
          Text(place.name, style: TextStyle(color: ctx.c.muted)),
          const SizedBox(height: 10),
          for (final l in app.lists)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                    color: ctx.c.surface2, borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.list_alt_rounded, color: ctx.c.accent),
              ),
              title: Text(l.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(nPlaces(l.places.length), style: TextStyle(color: ctx.c.muted)),
              onTap: () {
                final ok = app.addPlaceToList(l, place);
                Navigator.pop(ctx);
                snack(messenger, ok ? '${tr('Added to')} ${l.title}' : '${tr('Already in')} ${l.title}');
              },
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: ctx.c.accent, borderRadius: BorderRadius.circular(14)),
              child: Icon(Icons.add_rounded, color: ctx.c.onAccent),
            ),
            title: Text(tr('New list'), style: TextStyle(fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(ctx);
              showNewListSheet(context);
            },
          ),
        ],
      ),
    ),
  );
}

/// Opens the full-screen picker for up to 4 favourite countries (order = ranking)
void showFavCountries(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FavCountriesPage()));
}

/// One traveler's reviews and posts about places in [country] (posts only where no review covers the place)
List<(Place, int, String, String, DateTime?, String?)> takesOn(String user, String country) {
  final out = <(Place, int, String, String, DateTime?, String?)>[];
  final seen = <String>{};
  for (final r in app.reviews) {
    final pl = placeById(r.placeId);
    if (r.user == user && pl.country == country && seen.add(pl.id)) {
      out.add((pl, r.stars, r.text, r.when, r.visited, r.photo));
    }
  }
  for (final x in app.posts) {
    final pl = placeById(x.placeId);
    if (x.user == user && pl.country == country && seen.add(pl.id)) {
      out.add((pl, x.stars, x.text, x.when, null, x.photo));
    }
  }
  return out;
}

double? avgStars(List<(Place, int, String, String, DateTime?, String?)> l) =>
    l.isEmpty ? null : l.map((e) => e.$2).reduce((a, b) => a + b) / l.length;

/// Your favourite country at a glance: your rating, your cities, and friends who've been
void showMyCountry(BuildContext context, String country) {
  final co = countryByName(country);
  final photo = countryPhoto(country);
  final mine = takesOn('Mohammed', country);
  final myAvg = avgStars(mine);
  final myCities = {
    for (final p in places.where((p) => p.country == country && app.visited.contains(p.id))) p.city
  }.toList()
    ..sort();
  final friends = [
    for (final u in users.where((u) => app.following.contains(u.name)))
      if (takesOn(u.name, country).isNotEmpty) (u, takesOn(u.name, country)),
  ]..sort((a, b) => b.$2.length.compareTo(a.$2.length));

  showSheet<void>(
    context,
    (ctx) => SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.82,
      child: ListView(padding: EdgeInsets.zero, children: [
        SizedBox(
          height: 170,
          child: Stack(fit: StackFit.expand, children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: photo != null ? WikiImage(photo) : ColoredBox(color: ctx.c.surface2),
            ),
            const IgnorePointer(child: Shade(strong: true)),
            const PositionedDirectional(top: 0, start: 0, end: 0, child: SheetHandle()),
            PositionedDirectional(
              start: 20,
              end: 20,
              bottom: 16,
              child: Text('${co?.flag ?? ''}  ${cn(country)}',
                  style: ctx.h(28, color: kWhite, w: FontWeight.w800)),
            ),
          ]),
        ),
        // your numbers
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Row(children: [
            _SheetStat(
              top: myAvg == null
                  ? Text('—', style: ctx.h(22, w: FontWeight.w800))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.star_rounded, color: ctx.c.star, size: 22),
                      const SizedBox(width: 2),
                      Text(myAvg.toStringAsFixed(1), style: ctx.h(22, w: FontWeight.w800)),
                    ]),
              label: myAvg == null ? tr('Not rated yet') : tr('Your rating'),
            ),
            _SheetStat(top: Text('${myCities.length}', style: ctx.h(22, w: FontWeight.w800)), label: tr('Cities visited')),
            _SheetStat(top: Text('${friends.length}', style: ctx.h(22, w: FontWeight.w800)), label: tr('Friends who\'ve been')),
          ]),
        ),
        if (myCities.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final c in myCities)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: ctx.c.surface2, borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.location_city_rounded, size: 13, color: ctx.c.accent),
                    const SizedBox(width: 4),
                    Text(c, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ]),
                ),
            ]),
          ),
        // friends
        SectionTitle(tr("Friends who've been")),
        if (friends.isEmpty)
          EmptyState(Icons.people_alt_outlined, tr('None of your friends yet'),
              tr('When people you follow review places here, they appear here.')),
        for (final (u, takes) in friends)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
            leading: Avatar(u.name, size: 44),
            title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Row(children: [
              Stars(avgStars(takes)!.round(), size: 15),
              const SizedBox(width: 6),
              Text(avgStars(takes)!.toStringAsFixed(1),
                  style: TextStyle(color: ctx.c.muted, fontWeight: FontWeight.w700, fontSize: 12.5)),
              const SizedBox(width: 8),
              Flexible(
                child: Text('· ${nPlaces(takes.length)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: ctx.c.muted, fontSize: 12.5)),
              ),
            ]),
            trailing: Icon(Icons.chevron_right_rounded, color: ctx.c.muted),
            onTap: () => showFriendTake(ctx, u, country, takes),
          ),
        if (co != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: ActionButton(Icons.public_rounded, '${tr('Open')} ${cn(country)}', onTap: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => CountryPage(co)));
            }),
          ),
      ]),
    ),
  );
}

class _SheetStat extends StatelessWidget {
  final Widget top;
  final String label;
  const _SheetStat({required this.top, required this.label});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          top,
          const SizedBox(height: 2),
          Text(label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(color: context.c.muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// Everything a friend said about places in [country]
void showFriendTake(BuildContext context, TravelerUser u, String country,
    List<(Place, int, String, String, DateTime?, String?)> takes) {
  final avg = avgStars(takes)!;
  showSheet<void>(
    context,
    (ctx) => SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.78,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SheetHandle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: Row(children: [
            Avatar(u.name, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(isAr ? '${u.name} في ${cn(country)}' : '${u.name} in ${cn(country)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: ctx.h(20)),
                Row(children: [
                  Stars(avg.round(), size: 15),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text('${avg.toStringAsFixed(1)} · ${nPlaces(takes.length)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: ctx.c.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ]),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                openUser(context, u.name);
              },
              child: Text(tr('Profile'), style: TextStyle(color: ctx.c.accent, fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
            for (final (pl, stars, text, ts, visited, photo) in takes)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ctx.c.surface2,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  PlaceRow(pl, onTap: () {
                    Navigator.pop(ctx);
                    openPlace(context, pl);
                  }),
                  Row(children: [
                    Stars(stars, size: 15),
                    const Spacer(),
                    Text(ago(ts), style: TextStyle(color: ctx.c.muted, fontSize: 12)),
                  ]),
                  if (visited != null) VisitedLine(visited),
                  const SizedBox(height: 6),
                  Text(text, style: const TextStyle(height: 1.45)),
                  if (photo != null) ReviewPhoto(photo),
                ]),
              ),
          ]),
        ),
      ]),
    ),
  );
}

/// Up to four favourite countries as tall photo cards in one row
class FavCountriesGrid extends StatelessWidget {
  final List<String> names;
  /// When set, empty slots show "+" and open the picker
  final VoidCallback? onAdd;
  /// What tapping a country does (defaults to opening its country page)
  final void Function(String country)? onTapCountry;
  const FavCountriesGrid(this.names, {super.key, this.onAdd, this.onTapCountry});

  @override
  Widget build(BuildContext context) {
    final slots = onAdd == null ? names.length : 4;
    if (slots == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        for (var i = 0; i < 4; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: AspectRatio(
              aspectRatio: 0.52,
              child: i < names.length
                  ? _card(context, names[i], i)
                  : (i < slots ? _empty(context) : const SizedBox.shrink()),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _card(BuildContext context, String name, int i) {
    final co = countryByName(name);
    final photo = countryPhoto(name);
    return GestureDetector(
      onTap: co == null
          ? null
          : () => onTapCountry != null
              ? onTapCountry!(name)
              : Navigator.of(context).push(MaterialPageRoute(builder: (_) => CountryPage(co))),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(fit: StackFit.expand, children: [
          if (photo != null) WikiImage(photo) else ColoredBox(color: context.c.surface2),
          const Shade(strong: true),
          PositionedDirectional(
            start: 8,
            end: 8,
            bottom: 9,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(co?.flag ?? '', style: const TextStyle(fontSize: 20)),
              const SizedBox(height: 1),
              Text(cn(name),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.h(14.5, color: kWhite)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _empty(BuildContext context) => GestureDetector(
        onTap: onAdd,
        child: Container(
          decoration: BoxDecoration(
            color: context.c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.c.line, width: 1.5),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.add_rounded, color: context.c.accent, size: 24),
            const SizedBox(height: 4),
            Text(tr('Add a country'),
                textAlign: TextAlign.center,
                style: TextStyle(color: context.c.muted, fontWeight: FontWeight.w700, fontSize: 10.5)),
          ]),
        ),
      );
}

class FavCountriesPage extends StatefulWidget {
  const FavCountriesPage({super.key});
  @override
  State<FavCountriesPage> createState() => _FavCountriesPageState();
}

class _FavCountriesPageState extends State<FavCountriesPage> {
  static const max = 4;
  late final List<String> picked = List.of(app.favCountries);
  final ctrl = TextEditingController();
  String? continent;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void toggle(String name) {
    setState(() {
      if (!picked.remove(name)) {
        if (picked.length >= max) {
          snack(ScaffoldMessenger.of(context), isAr ? 'يمكنك اختيار $max فقط. احذف واحدة أولًا.' : 'You can pick up to $max. Remove one first.');
          return;
        }
        picked.add(name);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = fold(ctrl.text.trim());
    final list = worldCountries
        .where((c) =>
            placeCountIn(c.name) > 0 &&
            (continent == null || c.continent == continent) &&
            (q.isEmpty || fold(c.name).contains(q) || cn(c.name).contains(q)))
        .toList()
      ..sort(byPopularity);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.c.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(tr('Favorite countries'), style: context.h(22)),
        actions: [
          if (picked.isNotEmpty)
            TextButton(
              onPressed: () => setState(picked.clear),
              child: Text(tr('Clear'), style: TextStyle(color: context.c.muted, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
      body: Column(children: [
        // the four ranked slots
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Row(children: [
            for (var i = 0; i < max; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: i < picked.length ? () => toggle(picked[i]) : null,
                  child: Container(
                    height: 64,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: i < picked.length ? context.c.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: i < picked.length ? context.c.accent : context.c.line, width: 1.5),
                    ),
                    child: i < picked.length
                        ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text(countryByName(picked[i])?.flag ?? '', style: const TextStyle(fontSize: 20)),
                            Text(cn(picked[i]),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                          ])
                        : Center(
                            child: Text('${i + 1}',
                                style: TextStyle(
                                    color: context.c.muted, fontWeight: FontWeight.w800, fontSize: 16)),
                          ),
                  ),
                ),
              ),
            ],
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: TextField(
            controller: ctrl,
            onChanged: (_) => setState(() {}),
            cursorColor: context.c.accent,
            decoration: fieldDecoration(context, tr('Search countries')).copyWith(
              prefixIcon: Icon(Icons.search_rounded, color: context.c.muted),
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              Chip2(tr('All'), selected: continent == null, onTap: () => setState(() => continent = null)),
              for (final k in continents)
                Chip2(tr(k), selected: continent == k, onTap: () => setState(() => continent = k)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: list.isEmpty
              ? EmptyState(Icons.search_off_rounded, tr('No country found'), tr('Check the spelling.'))
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.85,
                  ),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final co = list[i];
                    final rank = picked.indexOf(co.name);
                    final photo = countryPhoto(co.name);
                    return GestureDetector(
                      onTap: () => toggle(co.name),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                              color: rank >= 0 ? context.c.accent : Colors.transparent, width: 3),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(19),
                          child: Stack(fit: StackFit.expand, children: [
                            if (photo != null) WikiImage(photo) else ColoredBox(color: context.c.surface2),
                            const Shade(),
                            PositionedDirectional(
                              top: 10,
                              end: 10,
                              child: Container(
                                width: 30,
                                height: 30,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: rank >= 0 ? context.c.accent : const Color(0x66000000),
                                  border: Border.all(color: kWhite, width: 2),
                                ),
                                child: rank >= 0
                                    ? Text('${rank + 1}',
                                        style: TextStyle(
                                            color: context.c.onAccent, fontWeight: FontWeight.w900))
                                    : null,
                              ),
                            ),
                            PositionedDirectional(
                              start: 12,
                              end: 12,
                              bottom: 12,
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(cn(co.name), maxLines: 2, style: context.h(18, color: kWhite)),
                                Text(co.flag,
                                    style: const TextStyle(fontSize: 20)),
                              ]),
                            ),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: ActionButton(Icons.check_rounded, '${tr('Save')}  ·  ${picked.length}/$max', filled: true,
              onTap: () {
            app.setFavCountries(picked);
            Navigator.pop(context);
          }),
        ),
      ),
    );
  }
}

void showCreateMenu(BuildContext context) {
  showSheet<void>(
    context,
    (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          _SheetTile(Icons.rate_review_outlined, tr('Write a review'),
              tr('Rate a place, add your photo and share it'), () {
            Navigator.pop(ctx);
            showReviewSheet(context);
          }),
          _SheetTile(Icons.list_alt_rounded, tr('New travel list'), tr('Curate places to share'), () {
            Navigator.pop(ctx);
            showNewListSheet(context);
          }),
          _SheetTile(Icons.flight_takeoff_rounded, tr('Plan a trip'), tr('Build an itinerary'), () {
            Navigator.pop(ctx);
            showTripSheet(context);
          }),
        ],
      ),
    ),
  );
}

class _SheetTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _SheetTile(this.icon, this.title, this.subtitle, this.onTap);
  @override
  Widget build(BuildContext context) => ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
              color: context.c.surface2, borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: context.c.accent),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, style: TextStyle(color: context.c.muted)),
        onTap: onTap,
      );
}

/* ───────────────────────── ACCOUNTS (sign up · log in) ─────────────────────────
   Until a backend is connected, accounts live on this device (shared_preferences).
   Passwords are never stored: only a salted SHA-256 hash of each one. */

class Account {
  final String email, username, salt, hash;
  String name, bio;
  Account({
    required this.email,
    required this.username,
    required this.salt,
    required this.hash,
    required this.name,
    this.bio = '',
  });

  Map<String, dynamic> toJson() =>
      {'email': email, 'username': username, 'salt': salt, 'hash': hash, 'name': name, 'bio': bio};

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        email: j['email'] as String,
        username: j['username'] as String,
        salt: j['salt'] as String,
        hash: j['hash'] as String,
        name: j['name'] as String,
        bio: (j['bio'] as String?) ?? '',
      );
}

class Auth extends ChangeNotifier {
  SharedPreferences? _prefs;
  final List<Account> _accounts = [];
  Account? current;

  bool get signedIn => current != null;

  /// Restores saved accounts and the last session
  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return; // no storage: start signed out and keep accounts in memory
    }
    final raw = _prefs!.getString('accounts');
    if (raw != null) {
      _accounts.addAll(
          (jsonDecode(raw) as List).map((e) => Account.fromJson(e as Map<String, dynamic>)));
    }
    final s = _prefs!.getString('session');
    final a = s == _demoEmail ? _demo() : _find(s);
    if (a != null) _enter(a);
  }

  static const _demoEmail = 'demo@dhan.app';

  /// The founder's profile, for looking around without creating an account
  static Account _demo() => Account(
        email: _demoEmail,
        username: 'mohammed',
        salt: '',
        hash: '',
        name: 'Mohammed Al Ahmari',
        bio: 'Traveler. Always planning the next trip ✈️',
      );

  bool get isDemo => current?.email == _demoEmail;

  void enterDemo() => _enter(_demo());

  /// Finds an account by email or username (with or without the @)
  Account? _find(String? id) {
    if (id == null) return null;
    final k = id.trim().toLowerCase().replaceFirst(RegExp(r'^@'), '');
    for (final a in _accounts) {
      if (a.email == k || a.username == k) return a;
    }
    return null;
  }

  static String _hash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  bool usernameTaken(String u) => _accounts.any((a) => a.username == u.trim().toLowerCase());
  bool emailTaken(String e) => _accounts.any((a) => a.email == e.trim().toLowerCase());

  void signUp({required String name, required String username, required String email, required String password}) {
    final rnd = math.Random.secure();
    final salt = base64Url.encode(List.generate(16, (_) => rnd.nextInt(256)));
    final a = Account(
      email: email.trim().toLowerCase(),
      username: username.trim().toLowerCase(),
      salt: salt,
      hash: _hash(salt, password),
      name: name.trim(),
    );
    _accounts.add(a);
    _enter(a);
  }

  /// False when the email/username and password don't match an account
  bool logIn(String id, String password) {
    final a = _find(id);
    if (a == null || _hash(a.salt, password) != a.hash) return false;
    _enter(a);
    return true;
  }

  void logOut() {
    current = null;
    shellIndex = 0;
    _save();
    notifyListeners();
  }

  void saveProfile(String name, String bio) {
    final a = current;
    if (a == null) return;
    a
      ..name = name
      ..bio = bio;
    _save();
  }

  void _enter(Account a) {
    current = a;
    app.displayName = a.name;
    app.handle = a.username;
    app.bio = a.bio;
    _save();
    notifyListeners();
  }

  void _save() {
    final p = _prefs;
    if (p == null) return;
    p.setString('accounts', jsonEncode([for (final a in _accounts) a.toJson()]));
    final c = current;
    c == null ? p.remove('session') : p.setString('session', c.email);
  }
}

final auth = Auth();

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
final _usernameRe = RegExp(r'^[a-z0-9._]{3,20}$');
const kDanger = Color(0xFFE5484D);

/// Signed in → the app; signed out → the welcome screen
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: auth,
        builder: (_, _) => auth.signedIn ? const Shell() : const WelcomePage(),
      );
}

/// The DHA'N mark: a map pin holding a desert sunset
class DhanLogo extends StatelessWidget {
  final double size;
  const DhanLogo({super.key, this.size = 72});
  @override
  Widget build(BuildContext context) => Image.asset('assets/branding/logo.png',
      width: size, height: size, filterQuality: FilterQuality.medium);
}

/* ───────────────────────── WELCOME ───────────────────────── */

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});
  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  // famous places that slowly cross-fade behind the welcome
  static const _scenes = [
    'madain', 'oia_sunset_santorini', 'hagia', 'kinkaku', 'blue_medina_chefchaouen',
    'hot_air_balloon_at_goreme_cappadocia', 'petra', 'tajmahal',
  ];
  int i = 0;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() => i = (i + 1) % _scenes.length);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void open(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final p = placeById(_scenes[i]);
    return Scaffold(
      backgroundColor: const Color(0xFF001524),
      body: Stack(fit: StackFit.expand, children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 1400),
          layoutBuilder: (cur, prev) =>
              Stack(fit: StackFit.expand, children: [...prev, ?cur]),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(i),
            tween: Tween(begin: 1.0, end: 1.12),
            duration: const Duration(seconds: 7),
            builder: (_, s, child) => Transform.scale(scale: s, child: child),
            child: WikiImage(p.img),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.3, 0.58, 1],
              colors: [Color(0x99001524), Color(0x00001524), Color(0xCC001524), Color(0xFF001524)],
            ),
          ),
        ),
        SafeArea(
          child: LayoutBuilder(
            // content sits at the bottom; it only scrolls on very short screens
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - 28)),
                child: IntrinsicHeight(
                  child: Column(children: [
              Row(children: [
                const DhanLogo(size: 34),
                const SizedBox(width: 8),
                const Text("DHA'N",
                    style: TextStyle(color: kWhite, fontWeight: FontWeight.w900, letterSpacing: 3)),
                const Spacer(),
                GestureDetector(
                  onTap: () => appLang.value = isAr ? 'en' : 'ar',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0x33FFFFFF),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0x55FFFFFF)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.language_rounded, color: kWhite, size: 16),
                      const SizedBox(width: 6),
                      Text(isAr ? 'English' : 'العربية',
                          style: const TextStyle(color: kWhite, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
              ]),
              const Spacer(),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 600),
                child: Row(
                  key: ValueKey(i),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.place_rounded, color: kWhite80, size: 15),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text('${p.name} · ${cn(p.country)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: kWhite80, fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const DhanLogo(size: 84),
              const SizedBox(height: 6),
              Text('ظَعَنَ',
                  style: GoogleFonts.amiri(
                      color: kWhite, fontSize: 56, fontWeight: FontWeight.w700, height: 1.25)),
              Text(tr('Every journey starts with a place'),
                  textAlign: TextAlign.center,
                  style: context.c.heading.copyWith(color: kWhite, fontSize: 22, height: 1.3)),
              const SizedBox(height: 10),
              Text(
                  tr('Discover places, rate them like a critic and plan trips with travelers you trust.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kWhite80, fontSize: 14.5, height: 1.5)),
              const SizedBox(height: 26),
              ActionButton(Icons.person_add_alt_1_rounded, tr('Create account'),
                  filled: true, onTap: () => open(const SignUpPage())),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () => open(const LoginPage()),
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0x26FFFFFF),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: const Color(0x66FFFFFF)),
                  ),
                  child: Text(tr('I already have an account'),
                      style: const TextStyle(color: kWhite, fontWeight: FontWeight.w800)),
                ),
              ),
              TextButton(
                onPressed: auth.enterDemo,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text(tr('Explore without an account'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: kWhite, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 4),
                  Icon(isAr ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                      color: kWhite, size: 17),
                ]),
              ),
              const SizedBox(height: 4),
              Text(tr('By continuing you agree to our Terms and Privacy Policy.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 11.5)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/* ───────────────────────── LOG IN · SIGN UP ───────────────────────── */

class _AuthScaffold extends StatelessWidget {
  final String title, subtitle;
  final List<Widget> children;
  const _AuthScaffold({required this.title, required this.subtitle, required this.children});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: BackButton(color: context.c.text),
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            children: [
              const Align(alignment: AlignmentDirectional.centerStart, child: DhanLogo(size: 58)),
              const SizedBox(height: 16),
              Text(title, style: context.h(30)),
              const SizedBox(height: 6),
              Text(subtitle, style: TextStyle(color: context.c.muted, fontSize: 15, height: 1.4)),
              const SizedBox(height: 26),
              ...children,
            ],
          ),
        ),
      );
}

class _AuthField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final String? error, prefixText;
  final bool obscure;
  final Widget? suffix;
  final TextInputType? keyboard;
  final Iterable<String>? autofill;
  final TextInputAction action;
  final List<TextInputFormatter>? formatters;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmit;
  const _AuthField(this.controller, this.hint, this.icon,
      {this.error,
      this.prefixText,
      this.obscure = false,
      this.suffix,
      this.keyboard,
      this.autofill,
      this.action = TextInputAction.next,
      this.formatters,
      this.onChanged,
      this.onSubmit});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboard,
          autofillHints: autofill,
          textInputAction: action,
          inputFormatters: formatters,
          onChanged: onChanged,
          onSubmitted: (_) => onSubmit?.call(),
          autocorrect: false,
          enableSuggestions: !obscure,
          cursorColor: context.c.accent,
          decoration: fieldDecoration(context, hint).copyWith(
            prefixIcon: Icon(icon, color: context.c.muted, size: 20),
            prefixText: prefixText,
            suffixIcon: suffix,
            errorText: error,
            errorMaxLines: 2,
          ),
        ),
      );
}

class _PasswordToggle extends StatelessWidget {
  final bool hidden;
  final VoidCallback onTap;
  const _PasswordToggle(this.hidden, this.onTap);
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: hidden ? tr('Show password') : tr('Hide password'),
        icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            color: context.c.muted, size: 20),
        onPressed: onTap,
      );
}

class _FormError extends StatelessWidget {
  final String text;
  const _FormError(this.text);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0x22E5484D), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded, color: kDanger, size: 20),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text, style: const TextStyle(color: kDanger, fontWeight: FontWeight.w700))),
        ]),
      );
}

class _SwitchLink extends StatelessWidget {
  final String question, action;
  final VoidCallback onTap;
  const _SwitchLink(this.question, this.action, this.onTap);
  @override
  Widget build(BuildContext context) => Center(
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('$question ', style: TextStyle(color: context.c.muted)),
          GestureDetector(
            onTap: onTap,
            child: Text(action, style: TextStyle(color: context.c.accent, fontWeight: FontWeight.w800)),
          ),
        ]),
      );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final idCtrl = TextEditingController(), pwCtrl = TextEditingController();
  bool hidden = true;
  String? idErr, pwErr, formErr;

  @override
  void dispose() {
    idCtrl.dispose();
    pwCtrl.dispose();
    super.dispose();
  }

  void submit() {
    setState(() {
      idErr = idCtrl.text.trim().isEmpty ? tr('Enter your email or username') : null;
      pwErr = pwCtrl.text.isEmpty ? tr('Enter your password') : null;
      formErr = null;
    });
    if (idErr != null || pwErr != null) return;
    if (!auth.logIn(idCtrl.text, pwCtrl.text)) {
      setState(() => formErr = tr('Wrong email, username or password'));
      return;
    }
    TextInput.finishAutofillContext();
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold(
        title: tr('Welcome back'),
        subtitle: tr('Log in to pick up your journeys where you left them.'),
        children: [
          AutofillGroup(
            child: Column(children: [
              _AuthField(idCtrl, tr('Email or username'), Icons.alternate_email_rounded,
                  error: idErr,
                  keyboard: TextInputType.emailAddress,
                  autofill: const [AutofillHints.email, AutofillHints.username]),
              _AuthField(pwCtrl, tr('Password'), Icons.lock_outline_rounded,
                  error: pwErr,
                  obscure: hidden,
                  suffix: _PasswordToggle(hidden, () => setState(() => hidden = !hidden)),
                  autofill: const [AutofillHints.password],
                  action: TextInputAction.done,
                  onSubmit: submit),
            ]),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () =>
                  snack(ScaffoldMessenger.of(context), tr('Password reset by email is coming soon')),
              child: Text(tr('Forgot password?'),
                  style: TextStyle(color: context.c.accent, fontWeight: FontWeight.w700)),
            ),
          ),
          if (formErr != null) _FormError(formErr!),
          const SizedBox(height: 6),
          ActionButton(Icons.login_rounded, tr('Log in'), filled: true, onTap: submit),
          const SizedBox(height: 20),
          _SwitchLink(tr("New to DHA'N?"), tr('Create account'),
              () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SignUpPage()))),
        ],
      );
}

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});
  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final nameCtrl = TextEditingController(),
      userCtrl = TextEditingController(),
      emailCtrl = TextEditingController(),
      pwCtrl = TextEditingController();
  bool hidden = true, agreed = false, termsErr = false;
  String? nameErr, userErr, emailErr, pwErr;

  @override
  void dispose() {
    nameCtrl.dispose();
    userCtrl.dispose();
    emailCtrl.dispose();
    pwCtrl.dispose();
    super.dispose();
  }

  /// 0 weak · 1 fair · 2 strong
  int get strength {
    final p = pwCtrl.text;
    final score = (p.length >= 8 ? 1 : 0) +
        (p.length >= 12 ? 1 : 0) +
        (RegExp(r'\d').hasMatch(p) ? 1 : 0) +
        (RegExp(r'[a-z]').hasMatch(p) && RegExp(r'[A-Z]').hasMatch(p) ? 1 : 0) +
        (RegExp(r'[^A-Za-z0-9]').hasMatch(p) ? 1 : 0);
    return score <= 2 ? 0 : score == 3 ? 1 : 2;
  }

  void submit() {
    final name = nameCtrl.text.trim(),
        user = userCtrl.text.trim().toLowerCase(),
        email = emailCtrl.text.trim().toLowerCase(),
        pw = pwCtrl.text;
    setState(() {
      nameErr = name.isEmpty ? tr('Enter your name') : null;
      userErr = !_usernameRe.hasMatch(user)
          ? tr('3–20 characters: letters, numbers, dot or underscore')
          : auth.usernameTaken(user)
              ? tr('This username is taken')
              : null;
      emailErr = !_emailRe.hasMatch(email)
          ? tr('Enter a valid email')
          : auth.emailTaken(email)
              ? tr('An account with this email already exists')
              : null;
      pwErr = pw.length < 8 ? tr('Use at least 8 characters') : null;
      termsErr = !agreed;
    });
    if ([nameErr, userErr, emailErr, pwErr].any((e) => e != null) || termsErr) return;
    final messenger = ScaffoldMessenger.of(context);
    auth.signUp(name: name, username: user, email: email, password: pw);
    TextInput.finishAutofillContext();
    Navigator.of(context).popUntil((r) => r.isFirst);
    snack(messenger, isAr ? 'أهلًا بك في ظَعَنَ، ${name.split(' ').first}' : "Welcome to DHA'N, ${name.split(' ').first}");
  }

  @override
  Widget build(BuildContext context) {
    final s = strength;
    final sColor = [kDanger, context.c.star, kHalalGreen][s];
    return _AuthScaffold(
      title: tr('Create your account'),
      subtitle: tr('Join travelers sharing the places worth the trip.'),
      children: [
        AutofillGroup(
          child: Column(children: [
            _AuthField(nameCtrl, tr('Full name'), Icons.person_outline_rounded,
                error: nameErr, keyboard: TextInputType.name, autofill: const [AutofillHints.name]),
            _AuthField(userCtrl, tr('Username'), Icons.alternate_email_rounded,
                error: userErr,
                prefixText: '@',
                autofill: const [AutofillHints.newUsername],
                formatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9._]')),
                  LengthLimitingTextInputFormatter(20),
                ]),
            _AuthField(emailCtrl, tr('Email'), Icons.mail_outline_rounded,
                error: emailErr, keyboard: TextInputType.emailAddress, autofill: const [AutofillHints.email]),
            _AuthField(pwCtrl, tr('Password'), Icons.lock_outline_rounded,
                error: pwErr,
                obscure: hidden,
                suffix: _PasswordToggle(hidden, () => setState(() => hidden = !hidden)),
                autofill: const [AutofillHints.newPassword],
                action: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onSubmit: submit),
          ]),
        ),
        if (pwCtrl.text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
            child: Row(children: [
              for (var b = 0; b < 3; b++)
                Expanded(
                  child: Container(
                    height: 5,
                    margin: const EdgeInsetsDirectional.only(end: 6),
                    decoration: BoxDecoration(
                      color: b <= s ? sColor : context.c.surface2,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              Text([tr('Weak'), tr('Fair'), tr('Strong')][s],
                  style: TextStyle(color: sColor, fontWeight: FontWeight.w800, fontSize: 12.5)),
            ]),
          ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() {
            agreed = !agreed;
            termsErr = false;
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Icon(agreed ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  color: termsErr ? kDanger : (agreed ? context.c.accent : context.c.muted)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(tr('I agree to the Terms of Service and Privacy Policy'),
                    style: TextStyle(color: termsErr ? kDanger : context.c.text, fontSize: 13.5)),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        ActionButton(Icons.arrow_forward_rounded, tr('Create account'), filled: true, onTap: submit),
        const SizedBox(height: 20),
        _SwitchLink(tr('Already have an account?'), tr('Log in'),
            () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()))),
      ],
    );
  }
}

Future<void> confirmLogOut(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: ctx.c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(tr('Log out?'), style: ctx.h(21)),
      content: Text(tr('You can log back in any time with your email or username.'),
          style: TextStyle(color: ctx.c.muted, height: 1.4)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(tr('Cancel'), style: TextStyle(color: ctx.c.text, fontWeight: FontWeight.w700)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tr('Log out'), style: const TextStyle(color: kDanger, fontWeight: FontWeight.w800)),
        ),
      ],
    ),
  );
  if (ok == true) auth.logOut();
}

/* ───────────────────────── SHELL ───────────────────────── */

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

/// The selected bottom tab, kept outside Shell so a language switch returns to it
int shellIndex = 0;

class _ShellState extends State<Shell> {
  int get index => shellIndex;
  set index(int i) => shellIndex = i;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: index,
        children: const [HomePage(), ExplorePage(), TripsPage(), ProfilePage()],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: context.c.surface,
          border: Border(top: BorderSide(color: context.c.line)),
        ),
        child: SafeArea(
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                _NavItem(Icons.home_rounded, tr('Home'), index == 0, () => setState(() => index = 0)),
                _NavItem(Icons.explore_rounded, tr('Explore'), index == 1, () => setState(() => index = 1)),
                Expanded(
                  child: Center(
                    child: GestureDetector(
                      onTap: () => showCreateMenu(context),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: context.c.accent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(Icons.add_rounded, color: context.c.onAccent, size: 28),
                      ),
                    ),
                  ),
                ),
                _NavItem(Icons.luggage_rounded, tr('Trips'), index == 2, () => setState(() => index = 2)),
                _NavItem(Icons.person_rounded, tr('Profile'), index == 3, () => setState(() => index = 3)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _NavItem(this.icon, this.label, this.active, this.onTap);

  @override
  Widget build(BuildContext context) {
    final color = active ? context.c.accent : context.c.muted;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

/* ───────────────────────── HOME ───────────────────────── */

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static List<(String, IconData)> get filters => [
    (tr('Following'), Icons.people_alt_rounded),
    (tr('For you'), Icons.auto_awesome_rounded),
    (tr('Hidden gems'), Icons.diamond_outlined),
    (tr('Top rated'), Icons.star_rounded),
  ];
  int filter = 0;

  /// "3h", "2d", "1w", "1mo" → minutes, so the feed can show newest first
  static int ageMinutes(String when) {
    final m = RegExp(r'^(\d+)\s*(mo|m|h|d|w)').firstMatch(when);
    if (m == null) return 0;
    final n = int.parse(m.group(1)!);
    return n * switch (m.group(2)) { 'm' => 1, 'h' => 60, 'd' => 1440, 'w' => 10080, _ => 43200 };
  }

  /// Posts for the discovery tabs (For you, Hidden gems, Top rated), newest first
  List<Post> discoverPosts() {
    final all = app.posts;
    final l = switch (filter) {
      2 => all.where((p) => placeById(p.placeId).cat == Cat.gem).toList(),
      3 => all.where((p) => p.stars == 5).toList(),
      _ => List.of(all),
    };
    return l..sort((a, b) => ageMinutes(a.when).compareTo(ageMinutes(b.when)));
  }

  /// What the people you follow did: their posts and the places they reviewed, newest first
  List<Widget> followingActivity() {
    final items = <(int, Widget)>[
      for (final p in app.posts)
        if (app.following.contains(p.user)) (ageMinutes(p.when), FeedCard(p)),
      for (final r in app.reviews)
        if (app.following.contains(r.user)) (ageMinutes(r.when), _ActivityCard(r)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final i in items) i.$2];
  }

  String greeting() {
    final h = DateTime.now().hour;
    final part = h < 12 ? tr('Good morning') : (h < 17 ? tr('Good afternoon') : tr('Good evening'));
    return '${tr(part)}${isAr ? '، ' : ', '}${app.displayName.split(' ').first}';
  }

  Widget shelf(String title, List<Place> list, {VoidCallback? onAll, String Function(int)? tag}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle(title, action: onAll == null ? null : tr('See all'), onAction: onAll),
          SizedBox(
            height: 200,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (_, i) => PlaceCard(list[i], tag: tag?.call(i)),
            ),
          ),
        ]),
      );

  Widget travelers(String title, List<TravelerUser> list) => Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle(title),
          SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => TravelerCard(list[i]),
            ),
          ),
        ]),
      );

  void push(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: app,
        builder: (ctx, _) {
          final followed = users.where((u) => app.following.contains(u.name)).toList();
          final toFollow = users.where((u) => !app.following.contains(u.name)).toList();

          final List<Widget> feed;
          if (filter == 0) {
            final activity = followingActivity();
            feed = [
              if (activity.isEmpty)
                EmptyState(Icons.people_alt_outlined, tr('Nothing here yet'),
                    tr('Follow travelers to see the places they visit and review.')),
              ...activity,
              if (followed.isNotEmpty) travelers(tr('People you follow'), followed),
              if (toFollow.isNotEmpty) travelers(tr('Travelers to follow'), toFollow),
            ];
          } else {
            final posts = discoverPosts();
            // shelves slotted between posts (any left over go after the feed)
            final shelves = <Widget>[
              shelf(tr('Trending now'), topPlaces(places, 10), tag: (i) => '${tr('Trending')} #${i + 1}'),
              if (toFollow.isNotEmpty) travelers(tr('Travelers to follow'), toFollow),
              shelf(tr('Best places to stay'), topPlaces(places.where((p) => p.cat == Cat.stay)),
                  onAll: () => push(const CategoryPage(Cat.stay))),
              shelf(tr('Historical places'), topPlaces(places.where((p) => p.cat == Cat.historical)),
                  onAll: () => push(const CategoryPage(Cat.historical))),
            ];
            feed = [
              for (var n = 0; n < posts.length; n++) ...[
                FeedCard(posts[n]),
                if (n.isEven && n ~/ 2 < shelves.length) shelves[n ~/ 2],
              ],
              for (var s = (posts.length + 1) ~/ 2; s < shelves.length; s++) shelves[s],
            ];
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(isAr ? 'ظَعَنَ' : "DHA'N", style: context.h(30, w: FontWeight.w800)),
                        Text(greeting(),
                            style: TextStyle(color: context.c.muted, fontSize: 13.5)),
                      ]),
                    ),
                    RoundIcon(Icons.palette_outlined, onTap: () => showThemePicker(context)),
                    const SizedBox(width: 10),
                    RoundIcon(Icons.notifications_none_rounded,
                        onTap: () => showNotificationsSheet(context)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    for (var i = 0; i < filters.length; i++)
                      Chip2(filters[i].$1,
                          icon: filters[i].$2,
                          selected: filter == i,
                          onTap: () => setState(() => filter = i)),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ...feed,
            ],
          );
        },
      ),
    );
  }
}

/// A followed traveler's review in the Following feed: who, where, stars, what they said
class _ActivityCard extends StatelessWidget {
  final Review r;
  const _ActivityCard(this.r);

  @override
  Widget build(BuildContext context) {
    final place = placeById(r.placeId);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
      child: GestureDetector(
        onTap: () => openPlace(context, place),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.c.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: context.c.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              GestureDetector(
                onTap: () => openUser(context, r.user),
                child: Avatar(r.user, size: 34),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(style: TextStyle(color: context.c.text, fontSize: 13.5), children: [
                    TextSpan(text: r.user, style: const TextStyle(fontWeight: FontWeight.w800)),
                    TextSpan(text: tr(' visited and reviewed')),
                  ]),
                ),
              ),
              Text(ago(r.when), style: TextStyle(color: context.c.muted, fontSize: 12)),
            ]),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 62,
                height: 78,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: WikiImage(place.img, fallbackIcon: catIcon[place.cat]!),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.h(17)),
                  Text(loc(place),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.c.muted, fontSize: 12.5)),
                  const SizedBox(height: 5),
                  Stars(r.stars, size: 14),
                  if (r.visited != null) VisitedLine(r.visited!),
                  const SizedBox(height: 5),
                  Text(r.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(height: 1.35, fontSize: 13.5)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              GestureDetector(
                onTap: () => openInMaps(context, place),
                child: Row(children: [
                  Icon(Icons.map_outlined, size: 18, color: context.c.accent),
                  const SizedBox(width: 5),
                  Text(tr('Google Maps'),
                      style: TextStyle(
                          color: context.c.accent, fontWeight: FontWeight.w700, fontSize: 12.5)),
                ]),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => app.toggleSaved(place.id),
                child: Icon(
                    app.saved.contains(place.id)
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    size: 22,
                    color: app.saved.contains(place.id) ? context.c.accent : context.c.text),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class FeedCard extends StatefulWidget {
  final Post p;
  const FeedCard(this.p, {super.key});
  @override
  State<FeedCard> createState() => _FeedCardState();
}

class _FeedCardState extends State<FeedCard> {
  bool burst = false; // big heart shown after a double tap

  void doubleTapLike() {
    if (!app.likedPosts.contains(widget.p)) app.toggleLike(widget.p);
    setState(() => burst = true);
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => burst = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final place = placeById(p.placeId);
    final liked = app.likedPosts.contains(p);
    final saved = app.saved.contains(place.id);
    final likes = p.likes + (liked ? 1 : 0);
    final likedBy = app.following.where((n) => n != p.user).firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => openPlace(context, place),
            onDoubleTap: doubleTapLike,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PostPhotos(p, place),
                    const IgnorePointer(child: Shade(strong: true)),
                    PositionedDirectional(
                      top: 14,
                      start: 14,
                      end: 14,
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => openUser(context, p.user),
                            child: Row(children: [
                              Avatar(p.user, size: 34),
                              const SizedBox(width: 10),
                              Text(p.user,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700, color: kWhite)),
                              if (p.user == 'Mohammed') ...[
                                const SizedBox(width: 4),
                                Icon(Icons.verified_rounded, size: 15, color: context.c.accent),
                              ],
                            ]),
                          ),
                          const SizedBox(width: 8),
                          Text(ago(p.when),
                              style: const TextStyle(color: kWhite80, fontSize: 12)),
                          const Spacer(),
                          if (place.halal) ...[
                            const HalalBadge(compact: true, onPhoto: true),
                            const SizedBox(width: 6),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0x66000000),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(catIcon[place.cat], size: 14, color: kWhite),
                              const SizedBox(width: 5),
                              Text(catSingular[place.cat]!,
                                  style: const TextStyle(
                                      color: kWhite, fontSize: 11.5, fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        ],
                      ),
                    ),
                    Center(
                      child: AnimatedScale(
                        scale: burst ? 1 : 0,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutBack,
                        child: const Icon(Icons.favorite_rounded, size: 110, color: kWhite),
                      ),
                    ),
                    PositionedDirectional(
                      start: 18,
                      end: 18,
                      bottom: 18,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stars(p.stars),
                          const SizedBox(height: 8),
                          Text(place.name, style: context.h(27, color: kWhite)),
                          const SizedBox(height: 2),
                          Row(children: [
                            Icon(Icons.location_on_outlined, size: 15, color: context.c.accent),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(loc(place),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: kWhite80)),
                            ),
                          ]),
                          const SizedBox(height: 10),
                          Text(p.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: kWhite80, height: 1.4)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              GestureDetector(
                onTap: () => app.toggleLike(p),
                child: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: liked ? const Color(0xFFE5484D) : context.c.text, size: 26),
              ),
              const SizedBox(width: 20),
              GestureDetector(
                onTap: () => openPlace(context, place),
                child: Icon(Icons.chat_bubble_outline_rounded, size: 24, color: context.c.text),
              ),
              const SizedBox(width: 20),
              GestureDetector(
                onTap: () => showAddToTripSheet(context, place),
                child: Icon(Icons.add_location_alt_outlined, size: 25, color: context.c.text),
              ),
              const SizedBox(width: 20),
              GestureDetector(
                onTap: () => openInMaps(context, place),
                child: Icon(Icons.map_outlined, size: 25, color: context.c.text),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => app.toggleSaved(place.id),
                child: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    size: 27, color: saved ? context.c.accent : context.c.text),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(style: TextStyle(color: context.c.text, fontSize: 13.5), children: [
              if (likedBy != null) ...[
                TextSpan(text: tr('Liked by ')),
                TextSpan(text: likedBy, style: const TextStyle(fontWeight: FontWeight.w800)),
                TextSpan(text: isAr ? ' و${compact(likes - 1)} آخرون' : ' and ${compact(likes - 1)} others'),
              ] else
                TextSpan(
                    text: isAr ? '${compact(likes)} إعجاب' : '${compact(likes)} likes',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
          ),
        ],
      ),
    );
  }
}

/* ───────────────────────── EXPLORE ───────────────────────── */

/// Common Arabic search words → the English used in place names and tags
const _arSearch = {
  'حلال': 'halal', 'مسجد': 'mosque', 'جامع': 'mosque', 'مساجد': 'mosque', 'شاطئ': 'beach',
  'شواطئ': 'beach', 'بحر': 'beach', 'متحف': 'museum', 'قلعة': 'castle', 'قصر': 'palace',
  'حديقة': 'park', 'جبل': 'mountain', 'جبال': 'mountain', 'صحراء': 'desert', 'يونسكو': 'unesco',
  'مجاني': 'free', 'عائلي': 'family', 'عائلة': 'family', 'هايكنج': 'hik', 'غروب': 'sunset',
  'شلال': 'waterfall', 'جزيرة': 'island', 'سوق': 'market', 'فندق': 'hotel', 'منتجع': 'resort',
};

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});
  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final ctrl = TextEditingController();
  Cat? cat;
  Collection? col;
  final PlaceFilter filter = PlaceFilter();
  int shownResults = 40;

  void openCollection(Collection c) => setState(() {
        col = c;
        cat = null;
        shownResults = 40;
        filter.city = null;
        filter.halal = false;
      });
  String? halalCountry;
  String region = 'Asia';

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void setQuery(String q) {
    ctrl.text = q;
    ctrl.selection = TextSelection.collapsed(offset: q.length);
    setState(() => shownResults = 40);
  }

  List<Place> byCat(Cat c) => topPlaces(places.where((p) => p.cat == c));

  Widget carousel(List<Place> list, {double h = 200, double w = 260}) => SizedBox(
        height: h,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(width: 14),
          itemBuilder: (_, i) => PlaceCard(list[i], width: w, height: h),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final raw = ctrl.text.trim();
    final q = fold(_arSearch[raw] ?? raw);
    final picked = cat != null || col != null;
    final searching = q.isNotEmpty || picked;
    final catPlaces = places
        .where((p) => (cat == null || p.cat == cat) && (col == null || col!.test(p)))
        .toList();
    final results = filter.apply(catPlaces.where((p) {
      return q.isEmpty || searchKey(p).contains(q);
    }));
    if (q.isNotEmpty) {
      // name matches first, then city/country, then tags; the chosen sort within each
      int match(Place p) {
        final n = fold(p.name);
        if (n.startsWith(q)) return 0;
        if (n.contains(q)) return 1;
        if (fold('${p.city} ${p.country}').contains(q)) return 2;
        return 3;
      }

      final by = placeComparator(filter.sort);
      results.sort((a, b) {
        final d = match(a) - match(b);
        return d != 0 ? d : by(a, b);
      });
    }

    final chips = <Widget>[
      Chip2(tr('All'), icon: Icons.apps_rounded, selected: !picked, onTap: () => setState(() {
            cat = null;
            col = null;
            filter.reset();
          })),
      for (final c in Cat.values)
        Chip2(catPlural[c]!, icon: catIcon[c], selected: cat == c, onTap: () => setState(() {
              cat = c;
              col = null;
              shownResults = 40;
              filter.city = null;
              if (c != Cat.restaurant) filter.halal = false;
            })),
      for (final c in collections)
        Chip2(tr(c.label), icon: c.icon, selected: col == c, onTap: () => openCollection(c)),
    ];

    final cityMatches = q.isEmpty || picked
        ? <City>[]
        : (cities.where((ct) => fold('${ct.name} ${ct.country}').contains(q)).toList()
          ..sort((a, b) {
            final f = byCityFame(a, b);
            if (cityRank(a.name) != cityRank(b.name)) return f;
            final d = (fold(a.name).startsWith(q) ? 0 : 1) - (fold(b.name).startsWith(q) ? 0 : 1);
            return d != 0 ? d : f;
          }));

    final countryMatches = q.isEmpty || picked
        ? <Country>[]
        : (worldCountries.where((co) => fold(co.name).contains(q) || cn(co.name).contains(q)).toList()
              ..sort(byPopularity))
            .take(6)
            .toList();

    // countries with the most halal restaurants, for the halal shelf filter
    final halalCount = <String, int>{};
    for (final p in places) {
      if (p.cat == Cat.restaurant && p.halal) {
        halalCount[p.country] = (halalCount[p.country] ?? 0) + 1;
      }
    }
    final halalCountries = (halalCount.keys.toList()
          ..sort((a, b) {
            final g = (arabCountries.contains(a) ? 1 : 0) - (arabCountries.contains(b) ? 1 : 0);
            return g != 0 ? g : halalCount[b]!.compareTo(halalCount[a]!);
          }))
        .take(14)
        .toList();

    final regionCountries = worldCountries
        .where((co) => co.continent == region && placeCountIn(co.name) > 0)
        .toList()
      ..sort(byPopularity);

    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: app,
        builder: (ctx, _) => ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            child: Text(tr('Explore'), style: context.h(34, w: FontWeight.w800)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: ctrl,
              onChanged: (_) => setState(() => shownResults = 40),
              cursorColor: context.c.accent,
              decoration: InputDecoration(
                hintText: tr('Search places, cities or ideas like "halal"'),
                hintStyle: TextStyle(color: context.c.muted),
                prefixIcon: Icon(Icons.search_rounded, color: context.c.muted),
                suffixIcon: ctrl.text.isEmpty
                    ? null
                    : GestureDetector(
                        onTap: () => setQuery(''),
                        child: Icon(Icons.close_rounded, color: context.c.muted)),
                filled: true,
                fillColor: context.c.surface,
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: context.c.line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: context.c.line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: context.c.accent),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: chips,
            ),
          ),
          if (picked) ...[
            const SizedBox(height: 4),
            PlaceFilterBar(
              filter: filter,
              source: catPlaces,
              showHalal: cat == Cat.restaurant,
              onChanged: () => setState(() {}),
            ),
          ],
          if (searching && countryMatches.isNotEmpty) ...[
            SectionLabel(tr('COUNTRIES')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(children: [for (final co in countryMatches) CountryRow(co)]),
            ),
          ],
          if (searching && cityMatches.isNotEmpty) ...[
            SectionLabel(tr('CITIES')),
            SizedBox(
              height: 150,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: cityMatches.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => openCity(context, cityMatches[i]),
                  child: SizedBox(
                    width: 120,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(fit: StackFit.expand, children: [
                        WikiImage(cityMatches[i].img),
                        const Shade(),
                        PositionedDirectional(
                          start: 10,
                          bottom: 10,
                          child: Text(cityMatches[i].name,
                              style: context.h(16, color: kWhite)),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (searching) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
              child: Text(nPlaces(results.length),
                  style: TextStyle(
                      color: context.c.muted,
                      fontSize: 12,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w800)),
            ),
            if (results.isEmpty)
              EmptyState(Icons.search_off_rounded, tr('No places found'),
                  tr('Try another name, city or category.')),
            // direct ListView children so rows (and their photos) build lazily
            for (final p in results.take(shownResults))
              Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: PlaceRow(p)),
            if (results.length > shownResults)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: ActionButton(Icons.expand_more_rounded,
                    isAr ? 'عرض المزيد (${results.length - shownResults} متبقٍ)' : 'Show more (${results.length - shownResults} left)',
                    onTap: () => setState(() => shownResults += 40)),
              ),
          ] else ...[
            SectionTitle(tr('Top Countries'), action: tr('All countries'), onAction: () {
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const AllCountriesPage()));
            }),
            SizedBox(
              height: 220,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: countries.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (ctx, i) => GestureDetector(
                  onTap: () {
                    final co = countryByName(countries[i][0]);
                    if (co != null) {
                      Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => CountryPage(co)));
                    }
                  },
                  child: SizedBox(
                    width: 158,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Stack(fit: StackFit.expand, children: [
                        WikiImage(countries[i][1]),
                        const Shade(),
                        PositionedDirectional(
                          start: 14,
                          end: 14,
                          bottom: 14,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(cn(countries[i][0]),
                                  maxLines: 2, style: ctx.h(21, color: kWhite)),
                              Text(
                                  '${countryByName(countries[i][0])?.flag ?? ''}  '
                                  '${nPlaces(placeCountIn(countries[i][0]))}',
                                  style: const TextStyle(color: kWhite80, fontSize: 12.5)),
                            ],
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            SectionTitle(tr('Halal restaurants'), action: tr('See all'), onAction: () {
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const CategoryPage(Cat.restaurant, halalOnly: true)));
            }),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  Chip2(tr('Everywhere'), selected: halalCountry == null,
                      onTap: () => setState(() => halalCountry = null)),
                  for (final co in halalCountries)
                    Chip2('${countryByName(co)?.flag ?? ''} ${cn(co)}',
                        selected: halalCountry == co,
                        onTap: () => setState(() => halalCountry = co)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            carousel(halalCountry != null
                ? topPlaces(places.where(
                    (p) => p.cat == Cat.restaurant && p.halal && p.country == halalCountry))
                : [
                    ...topPlaces(places.where((p) =>
                        p.cat == Cat.restaurant && p.halal && !arabCountries.contains(p.country))),
                    ...topPlaces(places.where((p) =>
                        p.cat == Cat.restaurant && p.halal && arabCountries.contains(p.country)), 4),
                  ]),
            SectionTitle(tr('Mosques & Islamic heritage'),
                action: tr('See all'), onAction: () => setQuery('Mosque')),
            carousel(topPlaces(places.where(isIslamicHeritage), 16)),
            SectionTitle(tr('Explore by region')),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final k in continents)
                    Chip2(tr(k), selected: region == k, onTap: () => setState(() => region = k)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 124,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: regionCountries.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _CountryCard(regionCountries[i]),
              ),
            ),
            SectionTitle(tr('Top Cities')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 0.82,
                children: [
                  for (final ct in (List.of(cities)..sort(byCityFame)).take(featuredCityCount))
                    GestureDetector(
                      onTap: () => openCity(context, ct),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(fit: StackFit.expand, children: [
                          WikiImage(ct.img),
                          const Shade(),
                          PositionedDirectional(
                            start: 14,
                            bottom: 14,
                            end: 14,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(ct.name, style: context.h(21, color: kWhite)),
                                Text(cn(ct.country),
                                    style: const TextStyle(color: kWhite80, fontSize: 13)),
                              ],
                            ),
                          ),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
            SectionTitle(tr('Historical places'),
                action: tr('See all'), onAction: () => setState(() => cat = Cat.historical)),
            carousel(byCat(Cat.historical)),
            SectionTitle(tr("DHA'N picks")),
            SizedBox(
              height: 200,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: app.dhanPicks.length < 8 ? app.dhanPicks.length : 8,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (_, i) =>
                    PlaceCard(app.dhanPicks[i], tag: tr("Recommended by DHA'N")),
              ),
            ),
            SectionTitle(tr('Suggested by travelers')),
            SizedBox(
              height: 200,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: app.travelerPicks.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (_, i) => PlaceCard(app.travelerPicks[i],
                    tag: '${tr('Suggested by')} ${app.suggestedBy[app.travelerPicks[i].id]}'),
              ),
            ),
            SectionTitle(tr('Where to eat'),
                action: tr('See all'), onAction: () => setState(() => cat = Cat.restaurant)),
            carousel(byCat(Cat.restaurant)),
            SectionTitle(tr('Best places to stay'),
                action: tr('See all'), onAction: () => setState(() => cat = Cat.stay)),
            carousel(byCat(Cat.stay)),
            SectionTitle(tr('Hidden gems'),
                action: tr('See all'), onAction: () => setState(() => cat = Cat.gem)),
            carousel(byCat(Cat.gem)),
            for (final c in collections) ...[
              SectionTitle(tr(c.title), action: tr('See all'), onAction: () => openCollection(c)),
              carousel(topPlaces(places.where(c.test))),
            ],
            SectionTitle(tr('Popular travel lists')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(children: [for (final l in app.community) ListRow(l)]),
            ),
            SectionTitle(tr('Travelers to follow')),
            SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: users.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => TravelerCard(users[i]),
              ),
            ),
          ],
        ],
      ),
      ),
    );
  }
}

/// Full-screen list of one category (opened from "See all")
class CategoryPage extends StatefulWidget {
  final Cat cat;
  final bool halalOnly;
  const CategoryPage(this.cat, {super.key, this.halalOnly = false});
  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  late final PlaceFilter filter = PlaceFilter()..halal = widget.halalOnly;

  @override
  Widget build(BuildContext context) {
    final base = places.where((p) => p.cat == widget.cat).toList();
    final list = filter.apply(base);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.c.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(catPlural[widget.cat]!, style: context.h(22)),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          PlaceFilterBar(
            filter: filter,
            source: base,
            showHalal: widget.cat == Cat.restaurant,
            onChanged: () => setState(() {}),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(nPlaces(list.length, caps: true),
                style: TextStyle(
                    color: context.c.muted,
                    fontSize: 12,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w800)),
          ),
          if (list.isEmpty)
            EmptyState(Icons.search_off_rounded, tr('Nothing matches'),
                tr('Try another country or remove a filter.')),
          for (final p in list)
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: PlaceRow(p)),
        ],
      ),
    );
  }
}

/// Best-known travel destinations, in the order they should surface first
const popularCountries = [
  'France', 'Spain', 'Italy', 'Turkey', 'Japan', 'United Arab Emirates', 'Saudi Arabia',
  'United Kingdom', 'United States', 'Thailand', 'Greece', 'Egypt', 'Morocco', 'Malaysia',
  'Indonesia', 'Maldives', 'Switzerland', 'Portugal', 'Qatar', 'Jordan', 'Singapore', 'Germany',
  'Austria', 'Netherlands', 'South Korea', 'Georgia', 'Azerbaijan', 'Bosnia and Herzegovina',
  'Oman', 'Bahrain', 'Kuwait', 'Uzbekistan', 'India', 'China', 'Australia', 'Canada', 'Mexico',
  'Brazil', 'Peru',
];

/// Best-known tourist cities, in the order they should surface first
const popularCities = [
  'Dubai', 'Paris', 'London', 'Istanbul', 'Makkah', 'Madinah', 'Rome', 'Tokyo', 'Riyadh', 'Jeddah',
  'AlUla', 'Barcelona', 'New York City', 'Bangkok', 'Singapore', 'Kuala Lumpur', 'Cairo', 'Marrakech',
  'Kyoto', 'Bali', 'Abu Dhabi', 'Doha', 'Antalya', 'Seoul', 'Venice', 'Florence', 'Madrid', 'Amsterdam',
  'Prague', 'Vienna', 'Athens', 'Santorini', 'Lisbon', 'Los Angeles', 'Hong Kong', 'Malé', 'Phuket',
  'Cappadocia', 'Petra', 'Luxor', 'Osaka', 'Milan', 'Munich', 'Berlin', 'Budapest', 'Edinburgh',
  'Seville', 'Granada', 'Nice', 'Muscat', 'Amman', 'Baku', 'Tbilisi', 'Sarajevo', 'Samarkand',
  'Cancún', 'Rio de Janeiro', 'Sydney', 'Cape Town', 'Hurghada', 'Sharm El Sheikh', 'Langkawi',
  'Penang', 'Taif', 'Abha', 'Trabzon', 'Alexandria', 'Fes', 'Chefchaouen', 'Zanzibar',
];

int cityRank(String city) {
  final i = popularCities.indexOf(city);
  return i < 0 ? popularCities.length : i;
}

/// Orders cities best-known first, then by how many places they have, then A–Z
int byCityFame(City a, City b) {
  final r = cityRank(a.name).compareTo(cityRank(b.name));
  if (r != 0) return r;
  final n = (_cityPlaceCounts[b.name] ?? 0).compareTo(_cityPlaceCounts[a.name] ?? 0);
  return n != 0 ? n : a.name.compareTo(b.name);
}

/// Arab countries, where halal food is the norm; halal lists show restaurants abroad first
const arabCountries = {
  'Saudi Arabia', 'United Arab Emirates', 'Qatar', 'Kuwait', 'Bahrain', 'Oman', 'Yemen', 'Jordan',
  'Lebanon', 'Syria', 'Iraq', 'Palestine', 'Egypt', 'Libya', 'Tunisia', 'Algeria', 'Morocco',
  'Mauritania', 'Sudan', 'Somalia', 'Djibouti', 'Comoros',
};

/// Halal restaurants outside the Arab world first, keeping the given order within each group
List<Place> abroadFirst(List<Place> l) => [
      ...l.where((p) => !arabCountries.contains(p.country)),
      ...l.where((p) => arabCountries.contains(p.country)),
    ];

int countryRank(String country) {
  final i = popularCountries.indexOf(country);
  return i < 0 ? popularCountries.length : i;
}

/// Orders countries best-known first, then by how many places they have, then A–Z
int byPopularity(Country a, Country b) {
  final r = countryRank(a.name).compareTo(countryRank(b.name));
  if (r != 0) return r;
  final n = placeCountIn(b.name).compareTo(placeCountIn(a.name));
  return n != 0 ? n : a.name.compareTo(b.name);
}

/// Popularity: reviews (dampened so huge counts don't swamp everything),
/// a high rating, and a well-known tourist country
double popularity(Place p) {
  final boost = 1 + (popularCountries.length - countryRank(p.country)) / popularCountries.length;
  final r = p.rating * p.rating;
  return math.sqrt(p.reviews) * r * r * boost;
}

enum PlaceSort { popular, topRated, mostReviewed, az }

Map<PlaceSort, String> get placeSortLabel =>
    {for (final e in _placeSortEn.entries) e.key: tr(e.value)};
const _placeSortEn = {
  PlaceSort.popular: 'Popular',
  PlaceSort.topRated: 'Top rated',
  PlaceSort.mostReviewed: 'Most reviewed',
  PlaceSort.az: 'A–Z',
};

const priceLevels = ['\$', '\$\$', '\$\$\$', '\$\$\$\$'];

/// Shared filter state for browsing places by country, city, rating, price and halal
class PlaceFilter {
  String? country;
  String? city;
  bool halal = false;
  double minRating = 0;
  String? price;
  PlaceSort sort = PlaceSort.popular;

  /// True when anything beyond the default sort narrows the list
  bool get active =>
      country != null || city != null || halal || minRating > 0 || price != null;

  void reset() {
    country = null;
    city = null;
    halal = false;
    minRating = 0;
    price = null;
  }

  List<Place> apply(Iterable<Place> src) {
    final l = src.where((p) {
      if (country != null && p.country != country) return false;
      if (city != null && p.city != city) return false;
      if (halal && !(p.cat == Cat.restaurant && p.halal)) return false;
      if (p.rating < minRating) return false;
      if (price != null && p.price != price) return false;
      return true;
    }).toList();
    l.sort(placeComparator(sort));
    return halal ? abroadFirst(l) : l;
  }
}

int Function(Place, Place) placeComparator(PlaceSort s) => switch (s) {
      PlaceSort.popular => (a, b) => popularity(b).compareTo(popularity(a)),
      PlaceSort.topRated => (a, b) {
          final r = b.rating.compareTo(a.rating);
          return r != 0 ? r : b.reviews.compareTo(a.reviews);
        },
      PlaceSort.mostReviewed => (a, b) => b.reviews.compareTo(a.reviews),
      PlaceSort.az => (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    };

/// The most popular places from a list (famous, well-reviewed, well-known countries first).
/// When the list spans several countries it takes one per country first, then a second
/// round, so shelves mix destinations instead of stacking one country.
List<Place> topPlaces(Iterable<Place> src, [int n = 12]) {
  final sorted = src.toList()..sort(placeComparator(PlaceSort.popular));
  if (sorted.map((p) => p.country).toSet().length <= 1) return sorted.take(n).toList();
  final out = <Place>[];
  for (var round = 1; round <= 2 && out.length < n; round++) {
    final perCountry = <String, int>{};
    for (final p in out) {
      perCountry[p.country] = (perCountry[p.country] ?? 0) + 1;
    }
    for (final p in sorted) {
      if (out.length == n) break;
      if (out.contains(p) || (perCountry[p.country] ?? 0) >= round) continue;
      perCountry[p.country] = (perCountry[p.country] ?? 0) + 1;
      out.add(p);
    }
  }
  return out;
}

const _accents = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', 'ç': 'c', 'č': 'c', 'ć': 'c',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'ğ': 'g', 'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ı': 'i', 'ñ': 'n', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ø': 'o', 'ō': 'o',
  'ş': 's', 'š': 's', 'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ý': 'y', 'ž': 'z',
  'ə': 'a', 'ð': 'd', 'þ': 'th', 'æ': 'ae', 'ạ': 'a', 'ả': 'a', 'ế': 'e', 'ộ': 'o', 'ợ': 'o',
};

/// Lower-cases and strips common accents so "cordoba" matches "Córdoba"
String fold(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    b.write(_accents[ch] ?? ch);
  }
  return b.toString();
}

const _islamicKeys = [
  'mosque', 'masjid', 'madrasa', 'medersa', 'camii', 'islamic', 'mughal', 'al-andalus',
  'umayyad', 'timurid', 'mamluk', 'fatimid', 'sufi', 'rumi', 'prophet', 'kaaba', 'qibla',
];

bool _tagHas(Place p, List<String> keys) => p.tags.any((t) {
      final f = fold(t);
      return keys.any(f.contains);
    });

/// A themed list of places across categories (UNESCO, beaches, hiking…)
class Collection {
  final String label, title;
  final IconData icon;
  final bool Function(Place) test;
  const Collection(this.label, this.title, this.icon, this.test);
}

final collections = <Collection>[
  Collection('UNESCO', 'UNESCO World Heritage', Icons.workspace_premium_rounded,
      (p) => _tagHas(p, ['unesco']) || p.blurb.contains('UNESCO')),
  Collection('Beaches', 'Best beaches', Icons.beach_access_rounded,
      (p) => _tagHas(p, ['beach']) || fold(p.name).contains('beach')),
  Collection('Hiking', 'Hiking & trails', Icons.hiking_rounded,
      (p) => _tagHas(p, ['hike', 'hiking', 'trek', 'trail'])),
  Collection('Family', 'Family days out', Icons.family_restroom_rounded,
      (p) => _tagHas(p, [
            'family', 'theme park', 'aquarium', 'amusement', 'penguin', 'giraffe', 'monkeys',
            'deer', 'dragons', 'wildlife', 'safari', 'dinosaur',
          ])),
  Collection('Free', 'Free to visit', Icons.money_off_rounded,
      (p) => p.tags.any((t) => fold(t).startsWith('free'))),
];

/// Mosques and sites of Islamic heritage, for the Muslim-traveller shelf
bool isIslamicHeritage(Place p) =>
    p.cat == Cat.historical &&
    _islamicKeys.any(fold('${p.name} ${p.tags.join(' ')}').contains);

/// Compact country card (flag, name, count) used in "Explore by region"
class _CountryCard extends StatelessWidget {
  final Country country;
  const _CountryCard(this.country);

  @override
  Widget build(BuildContext context) {
    final n = placeCountIn(country.name);
    return GestureDetector(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => CountryPage(country))),
      child: Container(
        width: 128,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.c.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(country.flag, style: const TextStyle(fontSize: 26)),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cn(country.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
              Text(nPlaces(n),
                  style: TextStyle(
                      color: context.c.accent, fontSize: 11.5, fontWeight: FontWeight.w700)),
            ]),
          ],
        ),
      ),
    );
  }
}

/// One tidy row of filter buttons: Country ▾ · City ▾ · Sort ▾ · Filters ▾.
/// Each opens a bottom sheet, so the screen never fills up with chips.
class PlaceFilterBar extends StatelessWidget {
  final PlaceFilter filter;
  final List<Place> source; // the places being browsed, used to build the choices
  final bool showHalal;
  final VoidCallback onChanged;
  const PlaceFilterBar({
    super.key,
    required this.filter,
    required this.source,
    required this.showHalal,
    required this.onChanged,
  });

  int get _extraFilters =>
      (filter.halal ? 1 : 0) + (filter.minRating > 0 ? 1 : 0) + (filter.price != null ? 1 : 0);

  Future<void> _pickCountry(BuildContext context) async {
    final count = <String, int>{};
    for (final p in source) {
      count[p.country] = (count[p.country] ?? 0) + 1;
    }
    final picked = await showSheet<String>(
        context, (ctx) => _OptionSheet(tr('Country'), count, selected: filter.country, allLabel: tr('All countries'), flags: true));
    if (picked == null) return;
    filter.country = picked.isEmpty ? null : picked;
    filter.city = null;
    onChanged();
  }

  Future<void> _pickCity(BuildContext context) async {
    final count = <String, int>{};
    for (final p in source.where((p) => p.country == filter.country)) {
      count[p.city] = (count[p.city] ?? 0) + 1;
    }
    final picked = await showSheet<String>(
        context, (ctx) => _OptionSheet(tr('City'), count, selected: filter.city, allLabel: tr('All cities')));
    if (picked == null) return;
    filter.city = picked.isEmpty ? null : picked;
    onChanged();
  }

  Future<void> _pickSort(BuildContext context) async {
    final picked = await showSheet<PlaceSort>(
      context,
      (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        const SheetHandle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr('Sort by'), style: ctx.h(22))),
        ),
        for (final s in PlaceSort.values)
          ListTile(
            title: Text(placeSortLabel[s]!, style: const TextStyle(fontWeight: FontWeight.w700)),
            trailing: filter.sort == s ? Icon(Icons.check_rounded, color: ctx.c.accent) : null,
            onTap: () => Navigator.pop(ctx, s),
          ),
        const SizedBox(height: 12),
      ]),
    );
    if (picked == null) return;
    filter.sort = picked;
    onChanged();
  }

  Future<void> _pickFilters(BuildContext context) async {
    final prices = priceLevels.where((l) => source.any((p) => p.price == l)).toList();
    await showSheet<void>(
      context,
      (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        void update(VoidCallback f) {
          f();
          setSheet(() {});
          onChanged();
        }

        Widget label(String t) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Text(t,
                  style: TextStyle(
                      color: ctx.c.muted, fontSize: 12, letterSpacing: 1.4, fontWeight: FontWeight.w800)),
            );

        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Text(tr('Filters'), style: ctx.h(22)),
          ),
          if (showHalal)
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              activeTrackColor: kHalalGreen,
              title: Text(tr('Halal only'), style: TextStyle(fontWeight: FontWeight.w700)),
              value: filter.halal,
              onChanged: (v) => update(() => filter.halal = v),
            ),
          label(tr('RATING')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(runSpacing: 8, children: [
              for (final r in const [0.0, 4.5, 4.8])
                Chip2(r == 0 ? tr('Any') : '★ ${r.toStringAsFixed(1)}+',
                    selected: filter.minRating == r, onTap: () => update(() => filter.minRating = r)),
            ]),
          ),
          if (prices.isNotEmpty) ...[
            label(tr('PRICE')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(runSpacing: 8, children: [
                Chip2(tr('Any'), selected: filter.price == null, onTap: () => update(() => filter.price = null)),
                for (final pr in prices)
                  Chip2(pr, selected: filter.price == pr, onTap: () => update(() => filter.price = pr)),
              ]),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: ActionButton(Icons.check_rounded, tr('Show results'), filled: true, onTap: () => Navigator.pop(ctx)),
          ),
        ]);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cityCount = filter.country == null
        ? 0
        : source.where((p) => p.country == filter.country).map((p) => p.city).toSet().length;
    final n = _extraFilters;
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          _DropChip(
            filter.country == null
                ? tr('Country')
                : '${countryByName(filter.country!)?.flag ?? ''} ${cn(filter.country!)}',
            icon: Icons.public_rounded,
            active: filter.country != null,
            onTap: () => _pickCountry(context),
          ),
          if (cityCount > 1)
            _DropChip(filter.city ?? tr('City'),
                icon: Icons.location_city_rounded,
                active: filter.city != null,
                onTap: () => _pickCity(context)),
          _DropChip(placeSortLabel[filter.sort]!,
              icon: Icons.swap_vert_rounded, onTap: () => _pickSort(context)),
          _DropChip(n == 0 ? tr('Filters') : '${tr('Filters')} · $n',
              icon: Icons.tune_rounded, active: n > 0, onTap: () => _pickFilters(context)),
          if (filter.active)
            Chip2(tr('Clear'), onTap: () {
              filter.reset();
              onChanged();
            }),
        ],
      ),
    );
  }
}

/// Chip with a leading icon and a ▾, used for the filter buttons
class _DropChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  const _DropChip(this.label, {required this.icon, required this.onTap, this.active = false});

  @override
  Widget build(BuildContext context) {
    final fg = active ? context.c.onAccent : context.c.text;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsetsDirectional.only(end: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: active ? context.c.accent : context.c.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: active ? context.c.accent : context.c.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(width: 2),
          Icon(Icons.expand_more_rounded, size: 18, color: fg),
        ]),
      ),
    );
  }
}

/// Searchable single-choice list (countries or cities) with place counts.
/// Pops the chosen value, or '' for "all".
class _OptionSheet extends StatefulWidget {
  final String title, allLabel;
  final Map<String, int> counts;
  final String? selected;
  final bool flags;
  const _OptionSheet(this.title, this.counts,
      {required this.allLabel, this.selected, this.flags = false});
  @override
  State<_OptionSheet> createState() => _OptionSheetState();
}

class _OptionSheetState extends State<_OptionSheet> {
  final ctrl = TextEditingController();

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = fold(ctrl.text.trim());
    // countries: best-known first; cities: the ones with the most places first
    final keys = widget.counts.keys.where((k) => fold(k).contains(q) || cn(k).contains(q)).toList()
      ..sort((a, b) {
        final byCount = widget.counts[b]!.compareTo(widget.counts[a]!);
        if (!widget.flags) return byCount;
        final r = countryRank(a).compareTo(countryRank(b));
        return r != 0 ? r : byCount;
      });
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.7,
      child: Column(children: [
        const SheetHandle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Align(alignment: AlignmentDirectional.centerStart, child: Text(widget.title, style: context.h(22))),
        ),
        if (widget.counts.length > 8)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: TextField(
              controller: ctrl,
              onChanged: (_) => setState(() {}),
              cursorColor: context.c.accent,
              decoration: fieldDecoration(context, tr('Search')).copyWith(
                prefixIcon: Icon(Icons.search_rounded, color: context.c.muted),
              ),
            ),
          ),
        Expanded(
          child: ListView(children: [
            if (q.isEmpty)
              ListTile(
                title: Text(widget.allLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: widget.selected == null ? Icon(Icons.check_rounded, color: context.c.accent) : null,
                onTap: () => Navigator.pop(context, ''),
              ),
            for (final k in keys)
              ListTile(
                leading: widget.flags
                    ? Text(countryByName(k)?.flag ?? '', style: const TextStyle(fontSize: 24))
                    : null,
                title: Text(widget.flags ? cn(k) : k, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(nPlaces(widget.counts[k]!),
                    style: TextStyle(color: context.c.muted)),
                trailing: widget.selected == k ? Icon(Icons.check_rounded, color: context.c.accent) : null,
                onTap: () => Navigator.pop(context, k),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// Summary numbers shown under a country or city hero
class StatStrip extends StatelessWidget {
  final List<Place> places;
  final int? cities;
  const StatStrip(this.places, {super.key, this.cities});

  @override
  Widget build(BuildContext context) {
    final halal = places.where((p) => p.halal).length;
    final avg = places.isEmpty
        ? '–'
        : (places.map((p) => p.rating).reduce((a, b) => a + b) / places.length)
            .toStringAsFixed(1);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: context.c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.c.line),
      ),
      child: Row(children: [
        _Stat('${places.length}', tr('Places')),
        if (cities != null) _Stat('$cities', cities == 1 ? tr('City') : tr('Cities')),
        _Stat('$halal', tr('Halal spots')),
        _Stat(avg, tr('Avg rating')),
      ]),
    );
  }
}

/// Category tabs with counts, sorting and filters over a fixed set of places.
/// "All" shows the best few of each category; a tab shows the full list.
class PlaceBrowser extends StatefulWidget {
  final List<Place> places;
  const PlaceBrowser(this.places, {super.key});
  @override
  State<PlaceBrowser> createState() => _PlaceBrowserState();
}

class _PlaceBrowserState extends State<PlaceBrowser> {
  static const _preview = 4;
  Cat? cat;
  final filter = PlaceFilter();

  Widget _chipRow(List<Widget> children) => SizedBox(
        height: 40,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: children,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final all = widget.places;
    final present = [for (final c in Cat.values) if (all.any((p) => p.cat == c)) c];
    final hasHalal = all.any((p) => p.halal);
    final shown = filter.apply(cat == null ? all : all.where((p) => p.cat == cat));

    final countLabel = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Text(nPlaces(shown.length, caps: true),
          style: TextStyle(
              color: context.c.muted,
              fontSize: 12,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w800)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(tr('Browse')),
        _chipRow([
          Chip2('${tr('All')} · ${all.length}', selected: cat == null, onTap: () => setState(() {
                cat = null;
                filter.halal = false;
              })),
          for (final c in present)
            Chip2('${catPlural[c]} · ${all.where((p) => p.cat == c).length}',
                selected: cat == c,
                onTap: () => setState(() {
                      cat = c;
                      if (c != Cat.restaurant) filter.halal = false;
                    })),
        ]),
        const SizedBox(height: 4),
        _chipRow([
          if (hasHalal && (cat == null || cat == Cat.restaurant))
            Chip2(tr('✓ Halal only'), selected: filter.halal, onTap: () => setState(() {
                  filter.halal = !filter.halal;
                  if (filter.halal) cat = Cat.restaurant;
                })),
          for (final s in PlaceSort.values)
            Chip2(placeSortLabel[s]!,
                selected: filter.sort == s, onTap: () => setState(() => filter.sort = s)),
          Chip2('★ 4.7+',
              selected: filter.minRating > 0,
              onTap: () => setState(() => filter.minRating = filter.minRating > 0 ? 0 : 4.7)),
        ]),
        if (shown.isEmpty)
          EmptyState(Icons.search_off_rounded, tr('Nothing matches'),
              tr('Try another category or remove a filter.'))
        else if (cat == null) ...[
          for (final c in present)
            if (shown.any((p) => p.cat == c)) ...[
              SectionTitle(catPlural[c]!,
                  action: shown.where((p) => p.cat == c).length > _preview
                      ? '${tr('See all')} ${shown.where((p) => p.cat == c).length}'
                      : null,
                  onAction: () => setState(() => cat = c)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(children: [
                  for (final p in shown.where((p) => p.cat == c).take(_preview)) PlaceRow(p)
                ]),
              ),
            ],
        ] else ...[
          countLabel,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(children: [for (final p in shown) PlaceRow(p)]),
          ),
        ],
      ],
    );
  }
}

/* ───────────────────────── CITY PAGE ───────────────────────── */

class CityPage extends StatelessWidget {
  final City city;
  const CityPage(this.city, {super.key});

  @override
  Widget build(BuildContext context) {
    final inCity = places.where((p) => p.city == city.name).toList();
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 340,
            child: Stack(fit: StackFit.expand, children: [
              WikiImage(city.img),
              const Shade(strong: true),
              PositionedDirectional(
                top: MediaQuery.of(context).padding.top + 8,
                start: 16,
                child: RoundIcon(Icons.arrow_back_rounded, onTap: () => Navigator.pop(context)),
              ),
              PositionedDirectional(
                start: 20,
                end: 20,
                bottom: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(city.name, style: context.h(38, color: kWhite, w: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Row(children: [
                      Icon(Icons.location_on_outlined, size: 16, color: context.c.accent),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(cn(city.country),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kWhite80, fontSize: 15))),
                    ]),
                  ],
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Text(city.blurb,
                style: TextStyle(color: context.c.text, fontSize: 15, height: 1.5)),
          ),
          if (inCity.isEmpty)
            EmptyState(Icons.explore_outlined, tr('Places coming soon'),
                tr('Travelers have not added places here yet.'))
          else ...[
            StatStrip(inCity),
            PlaceBrowser(inCity),
          ],
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

/* ───────────────────────── PLACE PAGE ───────────────────────── */

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoPill(this.icon, this.text);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: context.c.surface2,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: context.c.accent),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// "Location" row on a place page that opens Google Maps
class _MapsCard extends StatelessWidget {
  final Place place;
  const _MapsCard(this.place);

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => openInMaps(context, place),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.c.line),
          ),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: context.c.accent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.directions_rounded, color: context.c.onAccent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Open in Google Maps'),
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 2),
                Text(loc(place),
                    style: TextStyle(color: context.c.muted, fontSize: 12.5)),
              ]),
            ),
            Icon(Icons.open_in_new_rounded, size: 20, color: context.c.muted),
          ]),
        ),
      );
}

class PlacePage extends StatelessWidget {
  final Place place;
  const PlacePage(this.place, {super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: app,
        builder: (ctx, _) {
          final saved = app.saved.contains(place.id);
          final visited = app.visited.contains(place.id);
          final fav = app.favorites.contains(place.id);
          final who = app.suggestedBy[place.id];
          final revs = app.reviews.where((r) => r.placeId == place.id).toList();
          final top = MediaQuery.of(ctx).padding.top + 8;
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: 400,
                child: Stack(fit: StackFit.expand, children: [
                  WikiImage(place.img, fallbackIcon: catIcon[place.cat]!),
                  const Shade(strong: true),
                  PositionedDirectional(
                    top: top,
                    start: 16,
                    child: RoundIcon(Icons.arrow_back_rounded, onTap: () => Navigator.pop(ctx)),
                  ),
                  PositionedDirectional(
                    top: top,
                    end: 16,
                    child: Row(children: [
                      RoundIcon(Icons.map_outlined, onTap: () => openInMaps(ctx, place)),
                      const SizedBox(width: 10),
                      RoundIcon(
                        saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                        color: saved ? ctx.c.accent : null,
                        onTap: () => app.toggleSaved(place.id),
                      ),
                    ]),
                  ),
                  PositionedDirectional(
                    start: 20,
                    end: 20,
                    bottom: 22,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: ctx.c.accent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(catIcon[place.cat], size: 14, color: ctx.c.onAccent),
                            const SizedBox(width: 5),
                            Text(catSingular[place.cat]!.toUpperCase(),
                                style: TextStyle(
                                    color: ctx.c.onAccent,
                                    fontSize: 11,
                                    letterSpacing: 1,
                                    fontWeight: FontWeight.w800)),
                          ]),
                        ),
                        const SizedBox(height: 12),
                        Text(place.name, style: ctx.h(33, color: kWhite, w: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Row(children: [
                          Icon(Icons.location_on_outlined, size: 16, color: ctx.c.accent),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(loc(place),
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kWhite80, fontSize: 15))),
                        ]),
                      ],
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(place.rating.toStringAsFixed(1), style: ctx.h(28, w: FontWeight.w800)),
                      const SizedBox(width: 10),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Stars(place.rating.round(), size: 18),
                        const SizedBox(height: 2),
                        Text(nReviews(app.reviewCount(place)),
                            style: TextStyle(color: ctx.c.muted, fontSize: 12.5)),
                      ]),
                      const Spacer(),
                      if (place.price.isNotEmpty)
                        Text(place.price,
                            style: TextStyle(
                                color: ctx.c.accent,
                                fontWeight: FontWeight.w800,
                                fontSize: 18)),
                    ]),
                    if (place.halal) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: kHalalGreen.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: kHalalGreen.withValues(alpha: 0.5)),
                        ),
                        child: Row(children: [
                          const HalalBadge(),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                                tr('Reported as halal by the community. Please confirm with the restaurant on arrival.'),
                                style: TextStyle(color: ctx.c.text, fontSize: 12.5, height: 1.35)),
                          ),
                        ]),
                      ),
                    ],
                    if (who != null || place.rating >= 4.8) ...[
                      const SizedBox(height: 14),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        if (place.rating >= 4.8)
                          _InfoPill(Icons.verified_rounded, tr("Recommended by DHA'N")),
                        if (who != null)
                          _InfoPill(Icons.people_alt_rounded, '${tr('Suggested by')} $who'),
                      ]),
                    ],
                    const SizedBox(height: 18),
                    _MapsCard(place),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: ActionButton(Icons.add_location_alt_outlined, tr('Add to trip'),
                            filled: true, onTap: () => showAddToTripSheet(ctx, place)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ActionButton(Icons.list_alt_rounded, tr('Add to list'),
                            onTap: () => showAddToListSheet(ctx, place)),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: ActionButton(
                          visited ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
                          visited ? tr('Visited') : tr('Mark visited'),
                          onTap: () => app.toggleVisited(place.id),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ActionButton(
                          fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          fav ? tr('Favorite') : tr('Add favorite'),
                          onTap: () => app.toggleFavorite(place.id),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 22),
                    Text(place.blurb,
                        style: TextStyle(color: ctx.c.text, fontSize: 15.5, height: 1.55)),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final t in place.tags)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: ctx.c.surface,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: ctx.c.line),
                            ),
                            child: Text(t,
                                style: TextStyle(
                                    color: ctx.c.muted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (app.posts.any((x) => x.placeId == place.id && x.photo != null)) ...[
                SectionTitle(tr('Traveler photos')),
                SizedBox(
                  height: 130,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      for (final x in app.posts.where((x) => x.placeId == place.id && x.photo != null))
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 10),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox(
                              width: 100,
                              child: Image.file(File(x.photo!), fit: BoxFit.cover),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              SectionTitle(tr('Reviews'),
                  action: tr('Write a review'), onAction: () => showReviewSheet(ctx, place)),
              if (revs.isEmpty)
                EmptyState(Icons.rate_review_outlined, tr('No reviews yet'),
                    tr('Be the first to share your experience.')),
              for (final r in revs)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Avatar(r.user, size: 38),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Text(r.user, style: const TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(width: 8),
                              Stars(r.stars, size: 14),
                              const Spacer(),
                              Text(ago(r.when), style: TextStyle(color: ctx.c.muted, fontSize: 12)),
                              if (r.user == 'Mohammed') ...[
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => showReviewOptions(ctx, r),
                                  child: Icon(Icons.more_horiz_rounded, size: 20, color: ctx.c.muted),
                                ),
                              ],
                            ]),
                            if (r.visited != null) VisitedLine(r.visited!),
                            const SizedBox(height: 4),
                            Text(r.text, style: const TextStyle(height: 1.45)),
                            if (r.photo != null) ReviewPhoto(r.photo!),
                            const SizedBox(height: 6),
                            Row(children: [
                              Icon(
                                  r.recommended
                                      ? Icons.thumb_up_alt_rounded
                                      : Icons.thumb_down_alt_rounded,
                                  size: 13,
                                  color: r.recommended ? ctx.c.accent : ctx.c.muted),
                              const SizedBox(width: 5),
                              Text(r.recommended ? tr('Recommends') : tr('Does not recommend'),
                                  style: TextStyle(
                                      color: ctx.c.muted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ]),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}

/* ───────────────────────── TRIPS ───────────────────────── */

class TripsPage extends StatelessWidget {
  const TripsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: app,
        builder: (ctx, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text(tr('My Trips'), style: ctx.h(34, w: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(tr('Plans you are building. Travel lists live in your profile.'),
                style: TextStyle(color: ctx.c.muted)),
            const SizedBox(height: 20),
            if (app.trips.isEmpty)
              EmptyState(Icons.luggage_rounded, tr('No trips yet'),
                  tr('Plan your first trip and add places from Explore.')),
            for (final t in app.trips) _TripCard(t),
            GestureDetector(
              onTap: () => showTripSheet(ctx),
              child: Container(
                height: 64,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: ctx.c.accent, width: 1.5),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_rounded, color: ctx.c.accent),
                    const SizedBox(width: 8),
                    Text(tr('Plan a new trip'),
                        style: TextStyle(
                            color: ctx.c.accent, fontWeight: FontWeight.w800, fontSize: 16)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String tripImage(Trip t) {
  if (t.places.isNotEmpty) return t.places.first.img;
  final parts = t.city.split(', ');
  for (final c in cities) {
    if (c.name == parts.first) return c.img;
  }
  return countryPhoto(parts.last) ?? 'Earth';
}

class _TripCard extends StatelessWidget {
  final Trip t;
  const _TripCard(this.t);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () =>
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => TripPage(t))),
      child: Container(
        height: 180,
        margin: const EdgeInsets.only(bottom: 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(fit: StackFit.expand, children: [
            WikiImage(tripImage(t)),
            const Shade(strong: true),
            PositionedDirectional(
              start: 18,
              end: 18,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.name, style: context.h(25, color: kWhite)),
                  const SizedBox(height: 4),
                  Row(children: [
                    Icon(Icons.location_on_outlined, size: 15, color: context.c.accent),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(t.city,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kWhite80))),
                    const SizedBox(width: 14),
                    Icon(Icons.calendar_today_rounded, size: 13, color: context.c.accent),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(t.dates,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kWhite80))),
                  ]),
                ],
              ),
            ),
            PositionedDirectional(
              top: 14,
              start: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0x99000000),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(nPlaces(t.places.length),
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700, color: kWhite)),
              ),
            ),
            PositionedDirectional(
              top: 10,
              end: 10,
              child: RoundIcon(Icons.more_horiz_rounded, onTap: () => showTripOptions(context, t)),
            ),
          ]),
        ),
      ),
    );
  }
}

class TripPage extends StatelessWidget {
  final Trip trip;
  const TripPage(this.trip, {super.key});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + 8;
    return Scaffold(
      body: ListenableBuilder(
        listenable: app,
        builder: (ctx, _) => ReorderableListView.builder(
          padding: EdgeInsets.zero,
          itemCount: trip.places.length,
          // onReorderItem already gives the final index after removal
          onReorderItem: (o, n) => app.reorderTrip(trip, o, n),
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 280,
                child: Stack(fit: StackFit.expand, children: [
                  WikiImage(tripImage(trip)),
                  const Shade(strong: true),
                  PositionedDirectional(
                    top: top,
                    start: 16,
                    child: RoundIcon(Icons.arrow_back_rounded, onTap: () => Navigator.pop(ctx)),
                  ),
                  PositionedDirectional(
                    top: top,
                    end: 16,
                    child: Row(children: [
                      RoundIcon(Icons.edit_outlined, onTap: () => showEditTripSheet(ctx, trip)),
                      const SizedBox(width: 10),
                      RoundIcon(Icons.delete_outline_rounded,
                          color: const Color(0xFFE5484D),
                          onTap: () async {
                            if (await confirmDeleteTrip(ctx, trip) && ctx.mounted) Navigator.pop(ctx);
                          }),
                    ]),
                  ),
                  PositionedDirectional(
                    start: 20,
                    end: 20,
                    bottom: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(trip.name, style: ctx.h(32, color: kWhite, w: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Row(children: [
                          Icon(Icons.location_on_outlined, size: 15, color: ctx.c.accent),
                          const SizedBox(width: 4),
                          Flexible(
                      child: Text(trip.city,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kWhite80))),
                          const SizedBox(width: 14),
                          Icon(Icons.calendar_today_rounded, size: 13, color: ctx.c.accent),
                          const SizedBox(width: 4),
                          Flexible(
                      child: Text(trip.dates,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kWhite80))),
                        ]),
                      ],
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
                child: Text('${tr('ITINERARY')} · ${nPlaces(trip.places.length, caps: true)}',
                    style: TextStyle(
                        color: ctx.c.muted,
                        fontSize: 12,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w800)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(tr('Press and hold a place, then drag to reorder.'),
                    style: TextStyle(color: ctx.c.muted, fontSize: 12.5)),
              ),
              if (trip.places.isEmpty)
                EmptyState(Icons.add_location_alt_outlined, tr('Nothing planned yet'),
                    tr('Add places from Explore to build your itinerary.')),
            ],
          ),
          footer: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            child: ActionButton(Icons.add_rounded, tr('Add a place'), filled: true, onTap: () async {
              final messenger = ScaffoldMessenger.of(ctx);
              final p = await pickPlace(ctx, title: '${tr('Add to')} ${trip.name}');
              if (p != null) {
                final ok = app.addPlaceToTrip(trip, p);
                snack(messenger, ok ? '${tr('Added')} ${p.name}' : tr('Already in this trip'));
              }
            }),
          ),
          itemBuilder: (_, i) {
            final p = trip.places[i];
            return Container(
              key: ValueKey(p.id),
              color: ctx.c.bg,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: ctx.c.accent, shape: BoxShape.circle),
                  child: Text('${i + 1}',
                      style: TextStyle(
                          color: ctx.c.onAccent, fontWeight: FontWeight.w800, fontSize: 13)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PlaceRow(
                    p,
                    caption: app.suggestedBy[p.id] == null
                        ? null
                        : '${tr('Suggested by')} ${app.suggestedBy[p.id]}',
                    trailing: GestureDetector(
                      onTap: () => app.removePlaceFromTrip(trip, p),
                      child: Icon(Icons.close_rounded, color: ctx.c.muted),
                    ),
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

/* ───────────────────────── TRAVEL LIST PAGE ───────────────────────── */

class ListPage extends StatelessWidget {
  final TravelList list;
  const ListPage(this.list, {super.key});

  @override
  Widget build(BuildContext context) {
    final mine = list.author == 'Mohammed';
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.c.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(list.title, style: context.h(20)),
      ),
      body: ListenableBuilder(
        listenable: app,
        builder: (ctx, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Row(children: [
              if (!mine) ...[
                GestureDetector(
                  onTap: () => openUser(ctx, list.author),
                  child: Avatar(list.author, size: 28),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                    mine
                        ? nPlaces(list.places.length)
                        : '${nPlaces(list.places.length)} · ${tr('by')} ${list.author}',
                    style: TextStyle(color: ctx.c.muted)),
              ),
            ]),
            if (mine)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  Icon(Icons.public_rounded, size: 18, color: ctx.c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(tr('Share with the community'),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  Switch(
                    value: list.isPublic,
                    activeThumbColor: ctx.c.accent,
                    onChanged: (v) => app.setListPublic(list, v),
                  ),
                ]),
              ),
            const SizedBox(height: 8),
            if (list.places.isEmpty)
              EmptyState(Icons.list_alt_rounded, tr('This list is empty'),
                  'Add places you want to recommend.'),
            for (final p in list.places) PlaceRow(p),
            const SizedBox(height: 14),
            if (mine)
              ActionButton(Icons.add_rounded, tr('Add a place'), filled: true, onTap: () async {
                final messenger = ScaffoldMessenger.of(ctx);
                final p = await pickPlace(ctx, title: tr('Add to this list'));
                if (p != null) {
                  final ok = app.addPlaceToList(list, p);
                  snack(messenger, ok ? '${tr('Added')} ${p.name}' : tr('Already in this list'));
                }
              })
            else
              ActionButton(Icons.bookmark_add_outlined, tr('Save a copy to my lists'), filled: true,
                  onTap: () {
                final messenger = ScaffoldMessenger.of(ctx);
                app.copyList(list);
                snack(messenger, tr('Saved to your lists'));
              }),
          ],
        ),
      ),
    );
  }
}

/* ───────────────────────── TRAVELER PROFILE ───────────────────────── */

class UserPage extends StatelessWidget {
  final TravelerUser user;
  const UserPage(this.user, {super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: app,
          builder: (ctx, _) {
            final following = app.following.contains(user.name);
            final theirPosts = app.posts.where((p) => p.user == user.name).toList();
            return ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Row(children: [
                    RoundIcon(Icons.arrow_back_rounded, onTap: () => Navigator.pop(ctx)),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: Row(children: [
                    Avatar(user.name, size: 76),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.name, style: ctx.h(26, w: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Row(children: [
                            Icon(Icons.location_on_outlined, size: 14, color: ctx.c.muted),
                            const SizedBox(width: 3),
                            Text(user.home, style: TextStyle(color: ctx.c.muted)),
                          ]),
                          const SizedBox(height: 6),
                          Text(user.bio, style: const TextStyle(fontSize: 13, height: 1.3)),
                        ],
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 18),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: ctx.c.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: ctx.c.line),
                  ),
                  child: Row(children: [
                    _Stat('${user.followers + (following ? 1 : 0)}', tr('Followers')),
                    _Stat('${theirPosts.length}', tr('Experiences')),
                    _Stat('${user.favs.length}', tr('Favorites')),
                  ]),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: GestureDetector(
                    onTap: () => app.toggleFollow(user.name),
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: following ? Colors.transparent : ctx.c.accent,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: following ? ctx.c.line : ctx.c.accent),
                      ),
                      child: Text(following ? (isAr ? 'تتابعه' : 'Following') : tr('Follow'),
                          style: TextStyle(
                              color: following ? ctx.c.text : ctx.c.onAccent,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
                SectionLabel(tr('FAVORITE COUNTRIES')),
                FavCountriesGrid(user.favCountries),
                SectionLabel(tr('RECENT EXPERIENCES'), trailing: '${theirPosts.length}'),
                if (theirPosts.isEmpty)
                  EmptyState(Icons.photo_camera_outlined, tr('No experiences yet'),
                      tr('Nothing shared so far.')),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(children: [
                    for (final p in theirPosts)
                      PlaceRow(placeById(p.placeId), caption: '"${p.text}"'),
                  ]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String n, label;
  const _Stat(this.n, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(n, style: context.h(22, w: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label.toUpperCase(),
              style: TextStyle(
                  color: context.c.muted,
                  fontSize: 10.5,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700)),
        ]),
      );
}

/// Small number + label used in the profile header
class _MiniStat extends StatelessWidget {
  final String n, label;
  final VoidCallback? onTap;
  const _MiniStat(this.n, this.label, {this.onTap});
  @override
  Widget build(BuildContext context) => Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(children: [
            Text(n, style: context.h(17, w: FontWeight.w800)),
            const SizedBox(height: 1),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.c.muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, margin: const EdgeInsets.symmetric(vertical: 6), color: context.c.line);
}

/// "3 cities" / "3 مدن" (Arabic agreement: مدينة واحدة · مدينتان · 3–10 مدن · 11+ مدينة)
String nCities(int n) {
  if (!isAr) return '$n ${n == 1 ? 'city' : 'cities'}';
  return n == 1 ? 'مدينة واحدة' : n == 2 ? 'مدينتان' : (n <= 10 ? '$n مدن' : '$n مدينة');
}

/// Countries visited, each with the cities visited there
void showTravelBreakdown(BuildContext context) {
  final byCountry = <String, Set<String>>{};
  for (final p in places.where((p) => app.visited.contains(p.id))) {
    byCountry.putIfAbsent(p.country, () => {}).add(p.city);
  }
  final list = byCountry.keys.toList()
    ..sort((a, b) {
      final d = byCountry[b]!.length.compareTo(byCountry[a]!.length);
      return d != 0 ? d : cn(a).compareTo(cn(b));
    });
  showSheet<void>(
    context,
    (ctx) => SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.7,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SheetHandle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 2),
          child: Text(tr("Where you've been"), style: ctx.h(22)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Text(
              '${list.length} ${tr('Countries')} · '
              '${nCities(byCountry.values.fold(0, (n, c) => n + c.length))}',
              style: TextStyle(color: ctx.c.muted)),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.symmetric(horizontal: 8), children: [
            for (final c in list)
              ListTile(
                leading: Text(countryByName(c)?.flag ?? '', style: const TextStyle(fontSize: 28)),
                title: Text(cn(c), style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text((byCountry[c]!.toList()..sort()).join(' · '),
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: ctx.c.muted)),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: ctx.c.surface2,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(nCities(byCountry[c]!.length),
                      style: TextStyle(color: ctx.c.accent, fontWeight: FontWeight.w800, fontSize: 12)),
                ),
                onTap: () {
                  final co = countryByName(c);
                  if (co == null) return;
                  Navigator.pop(ctx);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => CountryPage(co)));
                },
              ),
          ]),
        ),
      ]),
    ),
  );
}

/* ───────────────────────── PROFILE (Letterboxd-style) ───────────────────────── */

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static List<String> get tabs => [tr('Visited'), tr('Saved'), tr('Favorites'), tr('Reviews'), tr('Lists')];
  int tab = 0;

  Widget placeGrid(BuildContext context, List<Place> list, IconData icon, String emptyTitle,
      String emptySub, {String? Function(Place)? note}) {
    if (list.isEmpty) {
      return EmptyState(icon, tr(emptyTitle), tr(emptySub));
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2 / 3,
        children: [
          for (final p in list)
            PosterTile(
              img: p.img,
              title: p.name,
              subtitle: p.city,
              note: note?.call(p),
              titleSize: 12,
              onTap: () => openPlace(context, p),
            ),
        ],
      ),
    );
  }

  Widget tabContent(BuildContext context) {
    switch (tab) {
      case 0:
        final been = places.where((p) => app.visited.contains(p.id)).toList()
          ..sort((a, b) => (app.visitDateOf(b.id) ?? DateTime(1900))
              .compareTo(app.visitDateOf(a.id) ?? DateTime(1900)));
        return placeGrid(context, been, Icons.check_circle_outline_rounded, 'No visited places yet',
            'Mark places you have been to.', note: (p) {
          final d = app.visitDateOf(p.id);
          return d == null ? null : monthYearShort(d);
        });
      case 1:
        return placeGrid(context, places.where((p) => app.saved.contains(p.id)).toList(),
            Icons.bookmark_border_rounded, 'Nothing saved yet', 'Tap the bookmark on any place.');
      case 2:
        return placeGrid(context, places.where((p) => app.favorites.contains(p.id)).toList(),
            Icons.favorite_border_rounded, 'No favorites yet',
            'Tap "Add favorite" on places you love.');
      case 3:
        final mine = app.reviews.where((r) => r.user == 'Mohammed').toList();
        if (mine.isEmpty) {
          return EmptyState(Icons.rate_review_outlined, tr('No reviews yet'),
              tr('Write your first review from the + button.'));
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            for (final r in mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  PlaceRow(placeById(r.placeId)),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 76, bottom: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Stars(r.stars, size: 15),
                        const SizedBox(width: 10),
                        Icon(r.recommended ? Icons.thumb_up_alt_rounded : Icons.thumb_down_alt_rounded,
                            size: 13, color: context.c.muted),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => showReviewOptions(context, r),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(Icons.more_horiz_rounded, color: context.c.muted),
                          ),
                        ),
                      ]),
                      if (r.visited != null) VisitedLine(r.visited!),
                      const SizedBox(height: 4),
                      Text(r.text, style: const TextStyle(height: 1.4)),
                      if (r.photo != null) ReviewPhoto(r.photo!),
                    ]),
                  ),
                ]),
              ),
          ]),
        );
      default:
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            for (final l in app.lists) ListRow(l),
            GestureDetector(
              onTap: () => showNewListSheet(context),
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.c.accent, width: 1.5),
                ),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.add_rounded, color: context.c.accent),
                  const SizedBox(width: 6),
                  Text(tr('New travel list'),
                      style: TextStyle(color: context.c.accent, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          ]),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: app,
        builder: (ctx, _) {
          final favs = app.favCountries;
          return ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    RoundIcon(Icons.palette_outlined, onTap: () => showThemePicker(ctx)),
                    const SizedBox(width: 10),
                    RoundIcon(Icons.settings_outlined, onTap: () => showSettingsSheet(ctx)),
                  ],
                ),
              ),
              // centered header: photo, name, handle, bio, then compact stats
              Center(child: Avatar(app.displayName, size: 90)),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(
                    child: Text(app.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ctx.h(21, w: FontWeight.w800)),
                  ),
                  const SizedBox(width: 5),
                  Icon(Icons.verified_rounded, size: 18, color: ctx.c.accent),
                ]),
              ),
              const SizedBox(height: 2),
              Center(child: Text('@${app.handle}', style: TextStyle(color: ctx.c.muted, fontSize: 13.5))),
              Padding(
                padding: const EdgeInsets.fromLTRB(36, 10, 36, 0),
                child: Text(app.bio,
                    textAlign: TextAlign.center,
                    style: TextStyle(height: 1.45, fontSize: 13.5, color: ctx.c.text)),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: IntrinsicHeight(
                  child: Row(children: [
                    _MiniStat(
                        '${places.where((p) => app.visited.contains(p.id)).map((p) => p.country).toSet().length}',
                        tr('Countries'),
                        onTap: () => showTravelBreakdown(ctx)),
                    const _StatDivider(),
                    _MiniStat(
                        '${places.where((p) => app.visited.contains(p.id)).map((p) => '${p.city}|${p.country}').toSet().length}',
                        tr('Cities'),
                        onTap: () => showTravelBreakdown(ctx)),
                    const _StatDivider(),
                    _MiniStat(compact(AppState.followers), tr('Followers')),
                    const _StatDivider(),
                    _MiniStat('${AppState.followingBase + app.following.length}', tr('Following')),
                  ]),
                ),
              ),

              // Favorite countries: four large cards, chosen in Settings → Edit profile
              SectionLabel(tr('FAVORITE COUNTRIES')),
              FavCountriesGrid(favs,
                  onAdd: () => showFavCountries(ctx), onTapCountry: (c) => showMyCountry(ctx, c)),

              // Tabs
              const SizedBox(height: 26),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    for (var i = 0; i < tabs.length; i++)
                      Chip2(tabs[i], selected: tab == i, onTap: () => setState(() => tab = i)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              tabContent(ctx),
            ],
          );
        },
      ),
    );
  }
}

/* ───────────────────────── COUNTRIES ───────────────────────── */

class CountryRow extends StatelessWidget {
  final Country country;
  final VoidCallback? onTap;
  const CountryRow(this.country, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final n = placeCountIn(country.name);
    final sub = n > 0
        ? '${tr(country.continent)} · ${nPlaces(n)}'
        : tr(country.continent);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap ??
          () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => CountryPage(country))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.c.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.c.line),
            ),
            child: Text(country.flag, style: const TextStyle(fontSize: 26)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cn(country.name), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 2),
                Text(sub,
                    style: TextStyle(
                        color: n > 0 ? context.c.accent : context.c.muted,
                        fontSize: 12.5,
                        fontWeight: n > 0 ? FontWeight.w700 : FontWeight.w500)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.c.muted),
        ]),
      ),
    );
  }
}

class AllCountriesPage extends StatefulWidget {
  const AllCountriesPage({super.key});
  @override
  State<AllCountriesPage> createState() => _AllCountriesPageState();
}

class _AllCountriesPageState extends State<AllCountriesPage> {
  final ctrl = TextEditingController();
  String? continent;
  bool withPlaces = false;
  int sortMode = 0; // 0 popular · 1 A–Z · 2 most places

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = ctrl.text.trim().toLowerCase();
    final list = worldCountries
        .where((co) =>
            (continent == null || co.continent == continent) &&
            (!withPlaces || placeCountIn(co.name) > 0) &&
            (q.isEmpty || (fold(co.name).contains(q) || cn(co.name).contains(q))))
        .toList();
    if (sortMode == 0) list.sort(byPopularity);
    if (sortMode == 2) list.sort((a, b) => placeCountIn(b.name).compareTo(placeCountIn(a.name)));
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.c.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(tr('Countries'), style: context.h(22)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: TextField(
              controller: ctrl,
              onChanged: (_) => setState(() {}),
              cursorColor: context.c.accent,
              decoration: fieldDecoration(context, tr('Search all countries')).copyWith(
                prefixIcon: Icon(Icons.search_rounded, color: context.c.muted),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                Chip2(tr('All'), selected: continent == null, onTap: () => setState(() => continent = null)),
                for (final k in continents)
                  Chip2(tr(k), selected: continent == k, onTap: () => setState(() => continent = k)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                Chip2(tr("On DHA'N"), selected: withPlaces,
                    onTap: () => setState(() => withPlaces = !withPlaces)),
                Chip2(tr('Popular'), selected: sortMode == 0, onTap: () => setState(() => sortMode = 0)),
                Chip2(tr('A–Z'), selected: sortMode == 1, onTap: () => setState(() => sortMode = 1)),
                Chip2(tr('Most places'), selected: sortMode == 2, onTap: () => setState(() => sortMode = 2)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text('${list.length} ${tr('COUNTRIES')}',
                  style: TextStyle(
                      color: context.c.muted,
                      fontSize: 12,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w800)),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? EmptyState(Icons.search_off_rounded, tr('No country found'),
                    tr('Check the spelling and try again.'))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: list.length,
                    itemBuilder: (_, i) => CountryRow(list[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

class CountryPage extends StatelessWidget {
  final Country country;
  const CountryPage(this.country, {super.key});

  @override
  Widget build(BuildContext context) {
    final ps = places.where((p) => p.country == country.name).toList();
    final cs = cities.where((ct) => ct.country == country.name).toList()..sort(byCityFame);
    final top = topPlaces(ps, 8);
    final photo = countryPhoto(country.name);
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 300,
            child: Stack(fit: StackFit.expand, children: [
              if (photo != null)
                WikiImage(photo)
              else
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [context.c.accent2, context.c.bg],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 40),
                    child: Text(country.flag, style: const TextStyle(fontSize: 110)),
                  ),
                ),
              const Shade(strong: true),
              PositionedDirectional(
                top: MediaQuery.of(context).padding.top + 8,
                start: 16,
                child: RoundIcon(Icons.arrow_back_rounded, onTap: () => Navigator.pop(context)),
              ),
              PositionedDirectional(
                start: 20,
                end: 20,
                bottom: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${country.flag}  ${cn(country.name)}',
                        style: context.h(32, color: kWhite, w: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text('${tr(country.continent)} · ${nPlaces(ps.length)} ${tr("on DHA'N")}',
                        style: const TextStyle(color: kWhite80, fontSize: 14)),
                  ],
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: ActionButton(Icons.flight_takeoff_rounded, '${tr('Plan a trip to')} ${cn(country.name)}',
                filled: true,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => TripBuilderPage(initialCountry: country.name)))),
          ),
          if (ps.isNotEmpty) StatStrip(ps, cities: ps.map((p) => p.city).toSet().length),
          if (cs.isNotEmpty) ...[
            SectionTitle(tr('Cities')),
            SizedBox(
              height: 170,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: cs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => openCity(context, cs[i]),
                  child: SizedBox(
                    width: 130,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Stack(fit: StackFit.expand, children: [
                        WikiImage(cs[i].img),
                        const Shade(),
                        PositionedDirectional(
                          start: 12,
                          bottom: 12,
                          child: Text(cs[i].name, style: context.h(18, color: kWhite)),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (ps.isEmpty)
            EmptyState(Icons.travel_explore_rounded, tr('No places added yet'),
                isAr
                    ? 'لم يشارك المسافرون أماكن في ${cn(country.name)} بعد. خطط لرحلة وكن الأول.'
                    : 'Travelers have not shared places in ${country.name} yet. Plan a trip and be the first.')
          else ...[
            if (ps.length >= 4) ...[
              SectionTitle(tr('Top picks')),
              SizedBox(
                height: 200,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: top.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (_, i) => PlaceCard(top[i]),
                ),
              ),
            ],
            PlaceBrowser(ps),
          ],
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

Future<Country?> pickCountry(BuildContext context) {
  return showSheet<Country>(context, (ctx) => const _CountryPicker());
}

class _CountryPicker extends StatefulWidget {
  const _CountryPicker();
  @override
  State<_CountryPicker> createState() => _CountryPickerState();
}

class _CountryPickerState extends State<_CountryPicker> {
  final ctrl = TextEditingController();

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = ctrl.text.trim().toLowerCase();
    final all = worldCountries.where((co) => q.isEmpty || (fold(co.name).contains(q) || cn(co.name).contains(q))).toList();
    // Countries that already have places on DHA'N come first.
    final withPlaces = all.where((co) => placeCountIn(co.name) > 0).toList()
      ..sort((a, b) => placeCountIn(b.name).compareTo(placeCountIn(a.name)));
    final others = all.where((co) => placeCountIn(co.name) == 0).toList();
    final list = [...withPlaces, ...others];
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            child: Text(tr('Choose a country'), style: context.h(22)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: TextField(
              controller: ctrl,
              onChanged: (_) => setState(() {}),
              cursorColor: context.c.accent,
              decoration: fieldDecoration(context, isAr ? 'ابحث في ${worldCountries.length} دولة' : 'Search ${worldCountries.length} countries').copyWith(
                prefixIcon: Icon(Icons.search_rounded, color: context.c.muted),
              ),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? EmptyState(Icons.search_off_rounded, tr('No country found'),
                    tr('Check the spelling and try again.'))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: list.length,
                    itemBuilder: (_, i) =>
                        CountryRow(list[i], onTap: () => Navigator.pop(context, list[i])),
                  ),
          ),
        ],
      ),
    );
  }
}

/* ───────────────────────── TRIP BUILDER (country + filters) ───────────────────────── */

class TripBuilderPage extends StatefulWidget {
  final Place? initialPlace;
  final String? initialCountry;
  const TripBuilderPage({super.key, this.initialPlace, this.initialCountry});
  @override
  State<TripBuilderPage> createState() => _TripBuilderPageState();
}

class _TripBuilderPageState extends State<TripBuilderPage> {
  String? country;
  String? city;
  final Set<Cat> cats = {};
  final Set<String> prices = {};
  bool halalOnly = false;
  double minRating = 0;
  int source = 0; // 0 everyone · 1 DHA'N picks · 2 travelers
  DateTimeRange? range;
  final name = TextEditingController();
  final Set<String> chosen = {};

  @override
  void initState() {
    super.initState();
    country = widget.initialPlace?.country ?? widget.initialCountry;
    if (widget.initialPlace != null) chosen.add(widget.initialPlace!.id);
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  List<String> get cityOptions {
    final l = places.where((p) => p.country == country).map((p) => p.city).toSet().toList();
    l.sort();
    return l;
  }

  List<Place> get matches {
    if (country == null) return [];
    final picks = app.dhanPicks.map((p) => p.id).toSet();
    final who = app.suggestedBy;
    return places.where((p) {
      if (p.country != country) return false;
      if (city != null && p.city != city) return false;
      if (cats.isNotEmpty && !cats.contains(p.cat)) return false;
      if (prices.isNotEmpty && p.price.isNotEmpty && !prices.contains(p.price)) return false;
      if (p.rating < minRating) return false;
      if (halalOnly && p.cat == Cat.restaurant && !p.halal) return false;
      if (source == 1 && !picks.contains(p.id)) return false;
      if (source == 2 && !who.containsKey(p.id)) return false;
      return true;
    }).toList();
  }

  String fmt(DateTimeRange r) =>
      '${months[r.start.month - 1]} ${r.start.day} – ${months[r.end.month - 1]} ${r.end.day}';

  Future<void> pickDates() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 3),
    );
    if (r != null) setState(() => range = r);
  }

  Widget label(String text, {String? hint}) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Row(children: [
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: context.c.muted,
                    fontSize: 12,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w800)),
          ),
          if (hint != null) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(hint,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.c.muted, fontSize: 11.5)),
            ),
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final m = matches;
    final selected = m.where((p) => chosen.contains(p.id)).toList();
    final co = country == null ? null : countryByName(country!);
    final cities2 = country == null ? <String>[] : cityOptions;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.c.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(tr('Plan a trip'), style: context.h(22)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
        children: [
          label(tr('WHERE TO?')),
          GestureDetector(
            onTap: () async {
              final c = await pickCountry(context);
              if (c != null) {
                setState(() {
                  country = c.name;
                  city = null;
                  chosen.clear();
                });
              }
            },
            child: Container(
              height: 60,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: context.c.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: country == null ? context.c.line : context.c.accent),
              ),
              child: Row(children: [
                Text(co == null ? '🌍' : co.flag, style: const TextStyle(fontSize: 28)),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(co == null ? tr('Choose a country') : cn(co.name),
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: co == null ? context.c.muted : context.c.text)),
                ),
                Icon(Icons.unfold_more_rounded, color: context.c.muted),
              ]),
            ),
          ),
          if (cities2.length > 1) ...[
            label(tr('CITY')),
            Wrap(
              runSpacing: 8,
              children: [
                Chip2(tr('Any city'), selected: city == null, onTap: () => setState(() => city = null)),
                for (final c in cities2)
                  Chip2(c, selected: city == c, onTap: () => setState(() => city = c)),
              ],
            ),
          ],
          label(tr('WHAT ARE YOU LOOKING FOR?'), hint: tr('pick one or more')),
          Wrap(
            runSpacing: 8,
            children: [
              for (final c in Cat.values)
                Chip2(catPlural[c]!,
                    selected: cats.contains(c),
                    onTap: () => setState(() {
                          if (!cats.remove(c)) cats.add(c);
                        })),
            ],
          ),
          label(tr('BUDGET'), hint: tr('restaurants and stays')),
          Wrap(
            runSpacing: 8,
            children: [
              for (final p in ['\$', '\$\$', '\$\$\$', '\$\$\$\$'])
                Chip2(p,
                    selected: prices.contains(p),
                    onTap: () => setState(() {
                          if (!prices.remove(p)) prices.add(p);
                        })),
            ],
          ),
          label(tr('FOOD'), hint: tr('for restaurants')),
          Wrap(
            runSpacing: 8,
            children: [
              Chip2(tr('Any'), selected: !halalOnly, onTap: () => setState(() => halalOnly = false)),
              Chip2(tr('Halal only'), selected: halalOnly, onTap: () => setState(() => halalOnly = true)),
            ],
          ),
          label(tr('MINIMUM RATING')),
          Wrap(
            runSpacing: 8,
            children: [
              for (final r in [0.0, 4.0, 4.5, 4.8])
                Chip2(r == 0 ? tr('Any') : '${r.toStringAsFixed(1)}+',
                    selected: minRating == r, onTap: () => setState(() => minRating = r)),
            ],
          ),
          label(tr('RECOMMENDED BY')),
          Wrap(
            runSpacing: 8,
            children: [
              Chip2(tr('Everyone'), selected: source == 0, onTap: () => setState(() => source = 0)),
              Chip2(tr("DHA'N picks"), selected: source == 1, onTap: () => setState(() => source = 1)),
              Chip2(tr('Travelers'), selected: source == 2, onTap: () => setState(() => source = 2)),
            ],
          ),
          label(tr('TRIP DETAILS')),
          TextField(
            controller: name,
            cursorColor: context.c.accent,
            decoration: fieldDecoration(context, tr('Trip name (optional)')),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: pickDates,
            child: Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: context.c.surface2,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(children: [
                Icon(Icons.calendar_today_rounded, size: 18, color: context.c.accent),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(range == null ? tr('Pick dates (optional)') : fmt(range!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: range == null ? context.c.muted : context.c.text)),
                ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 28, bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(country == null ? tr('MATCHING PLACES') : '${m.length} ${tr('MATCHING PLACES')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: context.c.muted,
                          fontSize: 12,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w800)),
                ),
                if (m.isNotEmpty)
                  GestureDetector(
                    onTap: () => setState(() {
                      if (selected.length == m.length) {
                        chosen.removeAll(m.map((p) => p.id));
                      } else {
                        chosen.addAll(m.map((p) => p.id));
                      }
                    }),
                    child: Text(selected.length == m.length ? tr('Clear all') : tr('Select all'),
                        style: TextStyle(
                            color: context.c.accent,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: context.c.line),
          if (country == null)
            EmptyState(Icons.public_rounded, tr('Pick a country first'),
                tr('Then fine-tune what you want and choose the places for your trip.')),
          if (country != null && m.isEmpty)
            EmptyState(Icons.search_off_rounded, tr('No places match yet'),
                'Try removing a filter. You can also create the trip and add places later.'),
          for (final p in m)
            PlaceRow(
              p,
              caption: app.suggestedBy[p.id] == null
                  ? (app.dhanPicks.any((x) => x.id == p.id) ? tr("Recommended by DHA'N") : null)
                  : '${tr('Suggested by')} ${app.suggestedBy[p.id]}',
              onTap: () => setState(() {
                if (!chosen.remove(p.id)) chosen.add(p.id);
              }),
              trailing: Icon(
                chosen.contains(p.id) ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: chosen.contains(p.id) ? context.c.accent : context.c.muted,
              ),
            ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: BoxDecoration(
          color: context.c.surface,
          border: Border(top: BorderSide(color: context.c.line)),
        ),
        child: SafeArea(
          child: ActionButton(
            Icons.flight_takeoff_rounded,
            '${tr('Create trip')} · ${nPlaces(selected.length)}',
            filled: true,
            onTap: () {
              final messenger = ScaffoldMessenger.of(context);
              if (country == null) {
                snack(messenger, tr('Choose a country first'));
                return;
              }
              final trip = Trip(
                name: name.text.trim().isEmpty ? (isAr ? 'رحلة إلى ${cn(country!)}' : 'Trip to $country') : name.text.trim(),
                city: city != null ? '$city, $country' : country!,
                dates: range == null ? tr('Dates not set') : fmt(range!),
                places: List.of(selected),
              );
              app.addTrip(trip);
              Navigator.pop(context);
              snack(messenger, tr('Trip created'));
            },
          ),
        ),
      ),
    );
  }
}

/* ───────────────────────── NOTIFICATIONS / SETTINGS / EDIT PROFILE ───────────────────────── */

void showNotificationsSheet(BuildContext context) {
  const items = [
    ['Lina', 'started following you', '2m'],
    ['Omar', 'liked your review of Kinkaku-ji', '18m'],
    ['Sara', 'added Fushimi Inari Shrine to her list', '1h'],
    ['Yusuf', 'commented on your experience at Hegra', '3h'],
    ['Noor', 'started following you', '5h'],
  ];
  showSheet<void>(
    context,
    (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 8),
          Text(tr('Notifications'), style: ctx.h(22)),
          const SizedBox(height: 10),
          for (final n in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Avatar(n[0], size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: n[0], style: const TextStyle(fontWeight: FontWeight.w800)),
                    TextSpan(text: ' ${tr(n[1])}'),
                  ])),
                ),
                Text(ago(n[2]), style: TextStyle(color: ctx.c.muted, fontSize: 12)),
              ]),
            ),
        ],
      ),
    ),
  );
}

void showSettingsSheet(BuildContext context) {
  showSheet<void>(
    context,
    (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          _SheetTile(Icons.person_outline_rounded, tr('Edit profile'), tr('Name, bio and favorite countries'), () {
            Navigator.pop(ctx);
            showEditProfileSheet(context);
          }),
          _SheetTile(Icons.link_rounded, tr('Copy profile link'), 'dhan.app/@${app.handle}', () {
            Navigator.pop(ctx);
            Clipboard.setData(ClipboardData(text: 'https://dhan.app/@${app.handle}'));
            snack(ScaffoldMessenger.of(context), tr('Profile link copied'));
          }),
          _SheetTile(Icons.palette_outlined, tr('Appearance'), tr('Festive or Midnight theme'), () {
            Navigator.pop(ctx);
            showThemePicker(context);
          }),
          _SheetTile(Icons.language_rounded, tr('Language'), isAr ? 'العربية' : 'English', () {
            Navigator.pop(ctx);
            showLanguagePicker(context);
          }),
          _SheetTile(Icons.lock_outline_rounded, tr('Privacy'), tr('Your profile is public'), () {}),
          _SheetTile(Icons.info_outline_rounded, tr("About DHA'N"),
              tr("Version 1.0 · Social travel discovery & planning"), () {}),
          _SheetTile(Icons.logout_rounded, tr('Log out'),
              auth.isDemo ? tr('Browsing without an account') : auth.current?.email ?? '', () {
            Navigator.pop(ctx);
            confirmLogOut(context);
          }),
        ],
      ),
    ),
  );
}

void showLanguagePicker(BuildContext context) {
  showSheet<void>(
    context,
    (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SheetHandle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(tr('Language'), style: ctx.h(22)),
          ),
        ),
        for (final (code, flag, label) in const [('en', '🇺🇸', 'English'), ('ar', '🇸🇦', 'العربية')])
          ListTile(
            leading: Text(flag, style: const TextStyle(fontSize: 26)),
            title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            trailing: appLang.value == code
                ? Icon(Icons.check_circle_rounded, color: ctx.c.accent)
                : Icon(Icons.circle_outlined, color: ctx.c.line),
            onTap: () {
              Navigator.pop(ctx);
              appLang.value = code;
            },
          ),
      ]),
    ),
  );
}

void showEditProfileSheet(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  showSheet<void>(context, (ctx) => _EditProfileForm(messenger));
}

class _EditProfileForm extends StatefulWidget {
  final ScaffoldMessengerState messenger;
  const _EditProfileForm(this.messenger);
  @override
  State<_EditProfileForm> createState() => _EditProfileFormState();
}

class _EditProfileFormState extends State<_EditProfileForm> {
  late final nameCtrl = TextEditingController(text: app.displayName);
  late final bioCtrl = TextEditingController(text: app.bio);

  @override
  void dispose() {
    nameCtrl.dispose();
    bioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 8),
          Text(tr('Edit profile'), style: context.h(22)),
          const SizedBox(height: 14),
          TextField(
            controller: nameCtrl,
            cursorColor: context.c.accent,
            decoration: fieldDecoration(context, tr('Name')),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: bioCtrl,
            minLines: 2,
            maxLines: 4,
            cursorColor: context.c.accent,
            decoration: fieldDecoration(context, tr('Bio')),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 8),
            child: Text(tr('FAVORITE COUNTRIES'),
                style: TextStyle(
                    color: context.c.muted, fontSize: 12, letterSpacing: 1.4, fontWeight: FontWeight.w800)),
          ),
          ListenableBuilder(
            listenable: app,
            builder: (ctx, _) => GestureDetector(
              onTap: () => showFavCountries(context),
              child: Container(
                height: 58,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: context.c.surface2,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(children: [
                  for (final c in app.favCountries)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: Text(countryByName(c)?.flag ?? '', style: const TextStyle(fontSize: 24)),
                    ),
                  if (app.favCountries.isEmpty)
                    Text(tr('Choose up to 4 countries'), style: TextStyle(color: context.c.muted)),
                  const Spacer(),
                  Text('${app.favCountries.length}/4',
                      style: TextStyle(color: context.c.muted, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded, color: context.c.muted),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 18),
          ActionButton(Icons.check_rounded, tr('Save'), filled: true, onTap: () {
            app.updateProfile(nameCtrl.text, bioCtrl.text);
            Navigator.pop(context);
            snack(widget.messenger, tr('Profile updated'));
          }),
        ],
      ),
    );
  }
}

// GENERATED DATA — extra places and cities
const morePlaces = <Place>[
  Place(id: 'senso_ji_tokyo', name: 'Senso-ji', city: 'Tokyo', country: 'Japan', cat: Cat.attraction, img: 'Sensō-ji', rating: 4.7, reviews: 18900, blurb: 'Tokyo\'s oldest temple, reached through the thunder gate and a lively lane of snack stalls.', tags: ['Temple', 'Asakusa', 'Free entry']),
  Place(id: 'shibuya_crossing_tokyo', name: 'Shibuya Crossing', city: 'Tokyo', country: 'Japan', cat: Cat.attraction, img: 'Shibuya_Crossing', rating: 4.6, reviews: 22100, blurb: 'Thousands cross at once. Watch it from the Starbucks window or the Sky observation deck.', tags: ['Iconic', 'Night', 'Free']),
  Place(id: 'shimokitazawa_tokyo', name: 'Shimokitazawa', city: 'Tokyo', country: 'Japan', cat: Cat.gem, img: 'Shimokitazawa', rating: 4.5, reviews: 4100, blurb: 'Tiny vintage shops, record stores and coffee counters. Tokyo\'s best slow afternoon.', tags: ['Vintage', 'Cafés', 'Walks']),
  Place(id: 'naritaya_halal_ramen_tokyo', name: 'Naritaya Halal Ramen', city: 'Tokyo', country: 'Japan', cat: Cat.restaurant, img: 'Ramen', rating: 4.5, reviews: 3200, blurb: 'Halal-friendly ramen near Asakusa. Worth the queue after Sensō-ji.', price: '\$\$', halal: true, tags: ['Halal', 'Ramen', 'Asakusa']),
  Place(id: 'ayam_ya_tokyo', name: 'Ayam-Ya', city: 'Tokyo', country: 'Japan', cat: Cat.restaurant, img: 'Halal', rating: 4.4, reviews: 2100, blurb: 'A halal Japanese restaurant serving ramen and set meals. Muslim travellers love it.', price: '\$\$', halal: true, tags: ['Halal', 'Japanese', 'Ramen']),
  Place(id: 'osaka_castle_osaka', name: 'Osaka Castle', city: 'Osaka', country: 'Japan', cat: Cat.attraction, img: 'Osaka_Castle', rating: 4.6, reviews: 11300, blurb: 'A rebuilt 16th-century castle with a moat, a museum and cherry blossoms in spring.', tags: ['Castle', 'Park', 'Views']),
  Place(id: 'dotonbori_osaka', name: 'Dotonbori', city: 'Osaka', country: 'Japan', cat: Cat.attraction, img: 'Dōtonbori', rating: 4.7, reviews: 15400, blurb: 'The glowing canal strip with the famous Glico sign. Eat standing up and keep walking.', tags: ['Street food', 'Night', 'Neon']),
  Place(id: 'itsukushima_shrine_hiroshima', name: 'Itsukushima Shrine', city: 'Hiroshima', country: 'Japan', cat: Cat.historical, img: 'Itsukushima_Shrine', rating: 4.8, reviews: 9700, blurb: 'The floating torii gate of Miyajima. Time your visit with high tide.', tags: ['UNESCO', 'Island', 'Torii']),
  Place(id: 'hoshinoya_kyoto_kyoto', name: 'Hoshinoya Kyoto', city: 'Kyoto', country: 'Japan', cat: Cat.stay, img: 'Arashiyama', rating: 4.9, reviews: 870, blurb: 'A riverside ryokan reached only by boat, in the bamboo hills of Arashiyama.', price: '\$\$\$\$', tags: ['Ryokan', 'Riverside', 'Luxury']),
  Place(id: 'florence_cathedral_florence', name: 'Florence Cathedral', city: 'Florence', country: 'Italy', cat: Cat.historical, img: 'Florence_Cathedral', rating: 4.8, reviews: 19800, blurb: 'Brunelleschi\'s dome still dominates the skyline. Climb it for the best view in Tuscany.', tags: ['Duomo', 'Renaissance', 'Climb']),
  Place(id: 'uffizi_gallery_florence', name: 'Uffizi Gallery', city: 'Florence', country: 'Italy', cat: Cat.attraction, img: 'Uffizi', rating: 4.7, reviews: 16200, blurb: 'Botticelli, Leonardo and Michelangelo under one roof. Pre-book to skip the line.', tags: ['Art', 'Botticelli', 'Book ahead']),
  Place(id: 'trattoria_mario_florence', name: 'Trattoria Mario', city: 'Florence', country: 'Italy', cat: Cat.restaurant, img: 'Bistecca_alla_fiorentina', rating: 4.5, reviews: 8100, blurb: 'A shared-table lunch institution beloved by locals and travellers alike.', price: '\$\$', tags: ['Lunch only', 'Tuscan', 'Classic']),
  Place(id: 'st_mark_s_basilica_venice', name: 'St Mark\'s Basilica', city: 'Venice', country: 'Italy', cat: Cat.attraction, img: 'St_Mark\'s_Basilica', rating: 4.8, reviews: 14300, blurb: 'A golden Byzantine interior in the heart of Venice. Go first thing in the morning.', tags: ['Mosaics', 'Golden', 'Piazza']),
  Place(id: 'burano_venice', name: 'Burano', city: 'Venice', country: 'Italy', cat: Cat.gem, img: 'Burano', rating: 4.6, reviews: 5400, blurb: 'Painted houses and lace shops on a quiet lagoon island. Take the vaporetto.', tags: ['Colourful', 'Island', 'Lace']),
  Place(id: 'milan_cathedral_milan', name: 'Milan Cathedral', city: 'Milan', country: 'Italy', cat: Cat.historical, img: 'Milan_Cathedral', rating: 4.7, reviews: 13600, blurb: 'A forest of marble spires. Walk on the rooftop at golden hour.', tags: ['Gothic', 'Rooftop', 'Views']),
  Place(id: 'hotel_de_russie_rome', name: 'Hotel de Russie', city: 'Rome', country: 'Italy', cat: Cat.stay, img: 'Piazza_del_Popolo', rating: 4.7, reviews: 1320, blurb: 'A secret garden hotel steps from the Spanish Steps.', price: '\$\$\$\$', tags: ['Garden', 'Luxury', 'Central']),
  Place(id: 'blue_mosque_istanbul', name: 'Blue Mosque', city: 'Istanbul', country: 'Turkey', cat: Cat.historical, img: 'Sultan_Ahmed_Mosque', rating: 4.8, reviews: 23100, blurb: 'Six minarets and thousands of blue Iznik tiles. Visit outside prayer times.', tags: ['Mosque', 'Free', 'Iconic']),
  Place(id: 'grand_bazaar_istanbul', name: 'Grand Bazaar', city: 'Istanbul', country: 'Turkey', cat: Cat.attraction, img: 'Grand_Bazaar,_Istanbul', rating: 4.5, reviews: 19900, blurb: 'One of the oldest covered markets on earth. Bargain with a smile.', tags: ['Shopping', 'Bazaar', 'Covered']),
  Place(id: 'karakoy_gulluoglu_istanbul', name: 'Karaköy Güllüoğlu', city: 'Istanbul', country: 'Turkey', cat: Cat.restaurant, img: 'Baklava', rating: 4.7, reviews: 9800, blurb: 'Famous for its baklava. Pistachio, fresh and still warm.', price: '\$', halal: true, tags: ['Baklava', 'Halal', 'Dessert']),
  Place(id: 'hafz_mustafa_istanbul', name: 'Hafız Mustafa', city: 'Istanbul', country: 'Turkey', cat: Cat.restaurant, img: 'Turkish_delight', rating: 4.6, reviews: 11200, blurb: 'Turkish delight and desserts since 1864. Great gifts to take home.', price: '\$', halal: true, tags: ['Sweets', 'Halal', 'Since 1864']),
  Place(id: 'hot_air_balloon_at_goreme_cappadocia', name: 'Hot Air Balloon at Göreme', city: 'Cappadocia', country: 'Turkey', cat: Cat.attraction, img: 'Göreme_National_Park', rating: 4.9, reviews: 15000, blurb: 'Float over fairy chimneys as the sun rises. Book a few days ahead.', price: '\$\$\$', tags: ['Sunrise', 'Balloon', 'Bucket list']),
  Place(id: 'museum_hotel_cappadocia', name: 'Museum Hotel', city: 'Cappadocia', country: 'Turkey', cat: Cat.stay, img: 'Uçhisar', rating: 4.8, reviews: 2300, blurb: 'A cave hotel in Uçhisar with sweeping valley views and antique-filled rooms.', price: '\$\$\$\$', tags: ['Cave hotel', 'Terrace', 'Sunrise']),
  Place(id: 'kaleici_old_town_antalya', name: 'Kaleiçi Old Town', city: 'Antalya', country: 'Turkey', cat: Cat.gem, img: 'Kaleiçi', rating: 4.6, reviews: 7100, blurb: 'Ottoman houses, a Roman harbour and sea views at every corner.', tags: ['Old town', 'Harbour', 'Walks']),
  Place(id: 'jemaa_el_fnaa_marrakech', name: 'Jemaa el-Fnaa', city: 'Marrakech', country: 'Morocco', cat: Cat.attraction, img: 'Jemaa_el-Fnaa', rating: 4.7, reviews: 19700, blurb: 'The beating heart of Marrakech. It changes completely after sunset.', tags: ['Square', 'Night', 'Street food']),
  Place(id: 'nomad_marrakech_marrakech', name: 'Nomad Marrakech', city: 'Marrakech', country: 'Morocco', cat: Cat.restaurant, img: 'Tajine', rating: 4.6, reviews: 6100, blurb: 'A modern Moroccan rooftop restaurant over the spice market.', price: '\$\$', halal: true, tags: ['Rooftop', 'Moroccan', 'Halal']),
  Place(id: 'jardin_majorelle_marrakech', name: 'Jardin Majorelle', city: 'Marrakech', country: 'Morocco', cat: Cat.gem, img: 'Majorelle_Garden', rating: 4.6, reviews: 12400, blurb: 'A cobalt-blue villa among cacti and bamboo. Go at opening time.', tags: ['Gardens', 'Blue', 'Photography']),
  Place(id: 'al_qarawiyyin_fes', name: 'Al-Qarawiyyin', city: 'Fes', country: 'Morocco', cat: Cat.historical, img: 'University_of_al-Qarawiyyin', rating: 4.7, reviews: 2900, blurb: 'Founded in 859, often cited as the world\'s oldest university.', tags: ['Oldest university', 'Library', 'Heritage']),
  Place(id: 'blue_medina_chefchaouen', name: 'Blue Medina', city: 'Chefchaouen', country: 'Morocco', cat: Cat.gem, img: 'Chefchaouen', rating: 4.7, reviews: 9300, blurb: 'Every wall painted shades of blue. Wander the quiet lanes early.', tags: ['Blue', 'Photography', 'Mountains']),
  Place(id: 'hassan_ii_mosque_casablanca', name: 'Hassan II Mosque', city: 'Casablanca', country: 'Morocco', cat: Cat.historical, img: 'Hassan_II_Mosque', rating: 4.8, reviews: 15800, blurb: 'A giant mosque on the Atlantic. Take the guided tour inside.', tags: ['Mosque', 'Ocean', 'Architecture']),
  Place(id: 'eiffel_tower_paris', name: 'Eiffel Tower', city: 'Paris', country: 'France', cat: Cat.attraction, img: 'Eiffel_Tower', rating: 4.7, reviews: 34000, blurb: 'Sparkling every hour at night. Book the summit tickets weeks early.', tags: ['Iconic', 'Night', 'Sunset']),
  Place(id: 'louvre_museum_paris', name: 'Louvre Museum', city: 'Paris', country: 'France', cat: Cat.attraction, img: 'Louvre', rating: 4.7, reviews: 28500, blurb: 'The world\'s largest art museum. Pick three galleries and skip the rest.', tags: ['Art', 'Mona Lisa', 'Book ahead']),
  Place(id: 'notre_dame_de_paris_paris', name: 'Notre-Dame de Paris', city: 'Paris', country: 'France', cat: Cat.historical, img: 'Notre-Dame_de_Paris', rating: 4.8, reviews: 21700, blurb: 'The Gothic icon on Île de la Cité, reopened after restoration.', tags: ['Gothic', 'Cathedral', 'Seine']),
  Place(id: 'al_dar_lebanese_paris', name: 'Al Dar Lebanese', city: 'Paris', country: 'France', cat: Cat.restaurant, img: 'Mezze', rating: 4.4, reviews: 1800, blurb: 'A Lebanese table with mezze and grills. Halal-friendly and reliably good.', price: '\$\$', halal: true, tags: ['Halal', 'Lebanese', 'Saint-Germain']),
  Place(id: 'le_mansouria_paris', name: 'Le Mansouria', city: 'Paris', country: 'France', cat: Cat.restaurant, img: 'Couscous', rating: 4.6, reviews: 2700, blurb: 'Refined Moroccan classics, from couscous to lamb tagine.', price: '\$\$\$', tags: ['Moroccan', 'Couscous', 'Tagine']),
  Place(id: 'promenade_des_anglais_nice', name: 'Promenade des Anglais', city: 'Nice', country: 'France', cat: Cat.attraction, img: 'Promenade_des_Anglais', rating: 4.6, reviews: 8900, blurb: 'Seven kilometres of blue sea. Rent a bike at sunset.', tags: ['Seaside', 'Walks', 'Riviera']),
  Place(id: 'hotel_ritz_paris_paris', name: 'Hôtel Ritz Paris', city: 'Paris', country: 'France', cat: Cat.stay, img: 'Hôtel_Ritz_Paris', rating: 4.8, reviews: 2100, blurb: 'A historic palace hotel on Place Vendôme.', price: '\$\$\$\$', tags: ['Palace', 'Luxury', 'Place Vendôme']),
  Place(id: 'burj_khalifa_dubai', name: 'Burj Khalifa', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Burj_Khalifa', rating: 4.8, reviews: 32000, blurb: 'The world\'s tallest tower. Book sunset slots for the best light.', price: '\$\$', tags: ['Skyline', 'Observation deck', 'Iconic']),
  Place(id: 'dubai_mall_fountain_dubai', name: 'Dubai Mall Fountain', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Dubai_Fountain', rating: 4.7, reviews: 14100, blurb: 'Free water shows every evening against the Burj Khalifa.', tags: ['Free', 'Night', 'Show']),
  Place(id: 'al_fahidi_historic_district_dubai', name: 'Al Fahidi Historic District', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.gem, img: 'Al_Bastakiya', rating: 4.5, reviews: 4600, blurb: 'Windtower houses, tiny galleries and old Dubai quiet.', tags: ['Heritage', 'Galleries', 'Cafés']),
  Place(id: 'al_ustad_special_kebab_dubai', name: 'Al Ustad Special Kebab', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.restaurant, img: 'Kebab', rating: 4.6, reviews: 9100, blurb: 'A no-frills Dubai institution since 1978, packed every night.', price: '\$', halal: true, tags: ['Halal', 'Persian', 'Local favourite']),
  Place(id: 'burj_al_arab_dubai', name: 'Burj Al Arab', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.stay, img: 'Burj_Al_Arab', rating: 4.8, reviews: 6300, blurb: 'The sail-shaped hotel on its own island.', price: '\$\$\$\$', tags: ['Sail', 'Luxury', 'Iconic']),
  Place(id: 'louvre_abu_dhabi_abu_dhabi', name: 'Louvre Abu Dhabi', city: 'Abu Dhabi', country: 'United Arab Emirates', cat: Cat.historical, img: 'Louvre_Abu_Dhabi', rating: 4.8, reviews: 11800, blurb: 'A museum under a rain-of-light dome. Stay until dusk.', tags: ['Dome', 'Museum', 'Architecture']),
  Place(id: 'egyptian_museum_cairo', name: 'Egyptian Museum', city: 'Cairo', country: 'Egypt', cat: Cat.historical, img: 'Egyptian_Museum', rating: 4.6, reviews: 9800, blurb: 'Tutankhamun\'s treasures and thousands of years of history.', tags: ['Pharaohs', 'Museum', 'History']),
  Place(id: 'khan_el_khalili_cairo', name: 'Khan el-Khalili', city: 'Cairo', country: 'Egypt', cat: Cat.gem, img: 'Khan_el-Khalili', rating: 4.5, reviews: 10200, blurb: 'A 14th-century bazaar of lamps, spices and mint tea.', tags: ['Bazaar', 'Tea', 'Evenings']),
  Place(id: 'abou_el_sid_cairo', name: 'Abou El Sid', city: 'Cairo', country: 'Egypt', cat: Cat.restaurant, img: 'Koshary', rating: 4.5, reviews: 5600, blurb: 'Home-style Egyptian food in a warm, lantern-lit room.', price: '\$\$', halal: true, tags: ['Egyptian', 'Halal', 'Zamalek']),
  Place(id: 'valley_of_the_kings_luxor', name: 'Valley of the Kings', city: 'Luxor', country: 'Egypt', cat: Cat.historical, img: 'Valley_of_the_Kings', rating: 4.8, reviews: 12700, blurb: 'Painted royal tombs in the desert cliffs. Go at opening time.', tags: ['Tombs', 'UNESCO', 'Early start']),
  Place(id: 'karnak_temple_luxor', name: 'Karnak Temple', city: 'Luxor', country: 'Egypt', cat: Cat.historical, img: 'Karnak', rating: 4.8, reviews: 11900, blurb: 'A forest of colossal columns. The sound-and-light show is worth it.', tags: ['Temple', 'Columns', 'Night show']),
  Place(id: 'old_cataract_hotel_aswan', name: 'Old Cataract Hotel', city: 'Aswan', country: 'Egypt', cat: Cat.stay, img: 'Old_Cataract_Hotel', rating: 4.7, reviews: 1900, blurb: 'A colonial hotel with Nile views, where Agatha Christie wrote.', price: '\$\$\$\$', tags: ['Nile view', 'Historic', 'Colonial']),
  Place(id: 'acropolis_of_athens_athens', name: 'Acropolis of Athens', city: 'Athens', country: 'Greece', cat: Cat.historical, img: 'Acropolis_of_Athens', rating: 4.8, reviews: 26700, blurb: 'The Parthenon at sunrise, before heat and crowds.', tags: ['UNESCO', 'Parthenon', 'Sunrise']),
  Place(id: 'plaka_athens', name: 'Plaka', city: 'Athens', country: 'Greece', cat: Cat.gem, img: 'Plaka', rating: 4.5, reviews: 8700, blurb: 'Whitewashed lanes under the Acropolis, full of little cafés and family restaurants.', tags: ['Old town', 'Cafés', 'Walks']),
  Place(id: 'oia_sunset_santorini', name: 'Oia Sunset', city: 'Santorini', country: 'Greece', cat: Cat.attraction, img: 'Oia,_Greece', rating: 4.8, reviews: 18200, blurb: 'Arrive early. The sunset crowd forms about 90 minutes ahead.', tags: ['Sunset', 'Views', 'Blue domes']),
  Place(id: 'canaves_oia_santorini', name: 'Canaves Oia', city: 'Santorini', country: 'Greece', cat: Cat.stay, img: 'Oia,_Greece', rating: 4.8, reviews: 1700, blurb: 'Cliffside suites with private plunge pools facing the caldera.', price: '\$\$\$\$', tags: ['Caldera', 'Cave', 'Views']),
  Place(id: 'sagrada_familia_barcelona', name: 'Sagrada Família', city: 'Barcelona', country: 'Spain', cat: Cat.historical, img: 'Sagrada_Família', rating: 4.8, reviews: 31000, blurb: 'Gaudí\'s unfinished masterpiece. Morning light through the stained glass is unreal.', tags: ['Gaudí', 'Basilica', 'Book ahead']),
  Place(id: 'park_guell_barcelona', name: 'Park Güell', city: 'Barcelona', country: 'Spain', cat: Cat.attraction, img: 'Park_Güell', rating: 4.6, reviews: 17600, blurb: 'A hilltop park of mosaics and gingerbread houses.', tags: ['Gaudí', 'Mosaic', 'Views']),
  Place(id: 'prado_museum_madrid', name: 'Prado Museum', city: 'Madrid', country: 'Spain', cat: Cat.attraction, img: 'Museo_del_Prado', rating: 4.8, reviews: 13200, blurb: 'Velázquez, Goya and El Greco. The free evening hours are popular.', tags: ['Art', 'Velázquez', 'Goya']),
  Place(id: 'alhambra_granada', name: 'Alhambra', city: 'Granada', country: 'Spain', cat: Cat.historical, img: 'Alhambra', rating: 4.9, reviews: 24500, blurb: 'A Moorish palace city above Granada. Tickets sell out weeks ahead.', tags: ['Palace', 'UNESCO', 'Book early']),
  Place(id: 'real_alcazar_of_seville_seville', name: 'Real Alcázar of Seville', city: 'Seville', country: 'Spain', cat: Cat.historical, img: 'Alcázar_of_Seville', rating: 4.8, reviews: 14800, blurb: 'Mudéjar courtyards and tiled gardens. A highlight of Andalusia.', tags: ['Palace', 'Gardens', 'Mudéjar']),
  Place(id: 'hotel_arts_barcelona_barcelona', name: 'Hotel Arts Barcelona', city: 'Barcelona', country: 'Spain', cat: Cat.stay, img: 'Hotel_Arts', rating: 4.7, reviews: 1500, blurb: 'A tower on the seafront with sweeping views of the Mediterranean.', price: '\$\$\$\$', tags: ['Seafront', 'Pool', 'Views']),
  Place(id: 'taj_mahal_agra', name: 'Taj Mahal', city: 'Agra', country: 'India', cat: Cat.historical, img: 'Taj_Mahal', rating: 4.9, reviews: 45000, blurb: 'The ivory-white mausoleum glows pink at sunrise. Fridays it is closed.', tags: ['UNESCO', 'Sunrise', 'Love']),
  Place(id: 'red_fort_delhi', name: 'Red Fort', city: 'Delhi', country: 'India', cat: Cat.historical, img: 'Red_Fort', rating: 4.5, reviews: 13800, blurb: 'A Mughal fort of red sandstone. Light show in the evening.', tags: ['Mughal', 'Fort', 'UNESCO']),
  Place(id: 'karim_s_delhi', name: 'Karim\'s', city: 'Delhi', country: 'India', cat: Cat.restaurant, img: 'Karim\'s', rating: 4.6, reviews: 9400, blurb: 'A century-old Mughlai institution near Jama Masjid, famous for kebabs and curries.', price: '\$', halal: true, tags: ['Halal', 'Mughlai', 'Old Delhi']),
  Place(id: 'amber_fort_jaipur', name: 'Amber Fort', city: 'Jaipur', country: 'India', cat: Cat.attraction, img: 'Amer_Fort', rating: 4.7, reviews: 15800, blurb: 'A hilltop fort of mirrors and marble courtyards.', tags: ['Fort', 'Elephant hill', 'Views']),
  Place(id: 'hawa_mahal_jaipur', name: 'Hawa Mahal', city: 'Jaipur', country: 'India', cat: Cat.historical, img: 'Hawa_Mahal', rating: 4.5, reviews: 13100, blurb: 'Nearly a thousand windows in a pink facade. Best from the cafe across the street.', tags: ['Palace of Winds', 'Pink', 'Photography']),
  Place(id: 'bademiya_mumbai', name: 'Bademiya', city: 'Mumbai', country: 'India', cat: Cat.restaurant, img: 'Seekh_kebab', rating: 4.4, reviews: 7200, blurb: 'Late-night kebabs and rolls behind the Taj hotel.', price: '\$', halal: true, tags: ['Halal', 'Kebabs', 'Colaba']),
  Place(id: 'statue_of_liberty_new_york_city', name: 'Statue of Liberty', city: 'New York City', country: 'United States', cat: Cat.attraction, img: 'Statue_of_Liberty', rating: 4.7, reviews: 39000, blurb: 'A gift from France. Take the first ferry to avoid crowds.', tags: ['Iconic', 'Ferry', 'Harbour']),
  Place(id: 'central_park_new_york_city', name: 'Central Park', city: 'New York City', country: 'United States', cat: Cat.attraction, img: 'Central_Park', rating: 4.8, reviews: 42000, blurb: '843 acres in the middle of Manhattan. Rent a bike or just wander.', tags: ['Park', 'Free', 'Walks']),
  Place(id: 'the_halal_guys_new_york_city', name: 'The Halal Guys', city: 'New York City', country: 'United States', cat: Cat.restaurant, img: 'The_Halal_Guys', rating: 4.4, reviews: 18800, blurb: 'The famous chicken-and-rice cart with the white sauce. A New York must.', price: '\$', halal: true, tags: ['Halal', 'Street food', 'Iconic']),
  Place(id: 'the_plaza_new_york_city', name: 'The Plaza', city: 'New York City', country: 'United States', cat: Cat.stay, img: 'The_Plaza_(New_York_City)', rating: 4.6, reviews: 7400, blurb: 'A French-Renaissance landmark hotel beside Central Park.', price: '\$\$\$\$', tags: ['Landmark', 'Fifth Avenue', 'Classic']),
  Place(id: 'golden_gate_bridge_san_francisco', name: 'Golden Gate Bridge', city: 'San Francisco', country: 'United States', cat: Cat.attraction, img: 'Golden_Gate_Bridge', rating: 4.8, reviews: 36500, blurb: 'Walk or cycle across. Fog adds drama.', tags: ['Iconic', 'Bridge', 'Cycling']),
  Place(id: 'grand_canyon_grand_canyon', name: 'Grand Canyon', city: 'Grand Canyon', country: 'United States', cat: Cat.attraction, img: 'Grand_Canyon', rating: 4.9, reviews: 31000, blurb: 'Almost 300 km long and 1.6 km deep. The South Rim at sunrise is unforgettable.', tags: ['Canyon', 'Hike', 'Sunset']),
  Place(id: 'santa_monica_pier_los_angeles', name: 'Santa Monica Pier', city: 'Los Angeles', country: 'United States', cat: Cat.attraction, img: 'Santa_Monica_Pier', rating: 4.5, reviews: 16400, blurb: 'A classic pier with a Ferris wheel and ocean sunsets.', tags: ['Beach', 'Sunset', 'Ferris wheel']),
  Place(id: 'gardens_by_the_bay_singapore', name: 'Gardens by the Bay', city: 'Singapore', country: 'Singapore', cat: Cat.attraction, img: 'Gardens_by_the_Bay', rating: 4.8, reviews: 28000, blurb: 'Giant Supertrees glow at night. The light show is free.', tags: ['Supertrees', 'Night light show', 'Gardens']),
  Place(id: 'marina_bay_sands_singapore', name: 'Marina Bay Sands', city: 'Singapore', country: 'Singapore', cat: Cat.attraction, img: 'Marina_Bay_Sands', rating: 4.7, reviews: 24100, blurb: 'The hotel with a boat-shaped sky park. Stunning from the waterfront.', tags: ['Skyline', 'Infinity pool', 'Iconic']),
  Place(id: 'zam_zam_singapore', name: 'Zam Zam', city: 'Singapore', country: 'Singapore', cat: Cat.restaurant, img: 'Murtabak', rating: 4.5, reviews: 6100, blurb: 'A 1908 eatery famous for murtabak and biryani on Arab Street.', price: '\$', halal: true, tags: ['Halal', 'Murtabak', 'Arab Street']),
  Place(id: 'maxwell_food_centre_singapore', name: 'Maxwell Food Centre', city: 'Singapore', country: 'Singapore', cat: Cat.restaurant, img: 'Hainanese_chicken_rice', rating: 4.5, reviews: 12200, blurb: 'A legendary hawker centre. Join the queue at the chicken-rice stall.', price: '\$', tags: ['Hawker', 'Chicken rice', 'Local']),
  Place(id: 'raffles_hotel_singapore', name: 'Raffles Hotel', city: 'Singapore', country: 'Singapore', cat: Cat.stay, img: 'Raffles_Hotel', rating: 4.8, reviews: 7400, blurb: 'A colonial landmark of white verandas and tropical courtyards.', price: '\$\$\$\$', tags: ['Colonial', 'Courtyards', 'Heritage']),
  Place(id: 'petra_treasury_petra', name: 'Petra Treasury', city: 'Petra', country: 'Jordan', cat: Cat.historical, img: 'Al-Khazneh', rating: 4.9, reviews: 21000, blurb: 'The rose-red facade of Al-Khazneh. Walk through the Siq at dawn.', tags: ['UNESCO', 'Wonder', 'Sunrise']),
  Place(id: 'wadi_rum_wadi_rum', name: 'Wadi Rum', city: 'Wadi Rum', country: 'Jordan', cat: Cat.gem, img: 'Wadi_Rum', rating: 4.9, reviews: 13000, blurb: 'Red desert, rock arches and star-filled nights. Sleep in a Bedouin camp.', price: '\$\$', tags: ['Desert', 'Camps', 'Stargazing']),
  Place(id: 'hashem_restaurant_amman', name: 'Hashem Restaurant', city: 'Amman', country: 'Jordan', cat: Cat.restaurant, img: 'Falafel', rating: 4.7, reviews: 8800, blurb: 'Open 24 hours, famous for hummus, falafel and ful.', price: '\$', halal: true, tags: ['Halal', 'Hummus', 'Downtown']),
  Place(id: 'red_sea_reefs_aqaba', name: 'Red Sea Reefs', city: 'Aqaba', country: 'Jordan', cat: Cat.attraction, img: 'Gulf_of_Aqaba', rating: 4.6, reviews: 3900, blurb: 'Easy snorkelling over coral gardens just offshore.', tags: ['Snorkelling', 'Diving', 'Reefs']),
  Place(id: 'machu_picchu_machu_picchu', name: 'Machu Picchu', city: 'Machu Picchu', country: 'Peru', cat: Cat.historical, img: 'Machu_Picchu', rating: 4.9, reviews: 36000, blurb: 'Peru\'s most famous site. Book the early entry in advance.', tags: ['UNESCO', 'Inca', 'Sunrise']),
  Place(id: 'sacsayhuaman_cusco', name: 'Sacsayhuamán', city: 'Cusco', country: 'Peru', cat: Cat.historical, img: 'Sacsayhuamán', rating: 4.7, reviews: 6400, blurb: 'Colossal Inca stonework above Cusco.', tags: ['Inca', 'Ruins', 'Views']),
  Place(id: 'rainbow_mountain_cusco', name: 'Rainbow Mountain', city: 'Cusco', country: 'Peru', cat: Cat.gem, img: 'Vinicunca', rating: 4.6, reviews: 5800, blurb: 'A striped mountain at 5,000 m. Start before dawn.', tags: ['Hike', 'Altitude', 'Colour']),
  Place(id: 'central_lima', name: 'Central', city: 'Lima', country: 'Peru', cat: Cat.restaurant, img: 'Ceviche', rating: 4.8, reviews: 2100, blurb: 'Peruvian biodiversity on a plate.', price: '\$\$\$\$', tags: ['Fine dining', 'Ceviche', 'Peruvian']),
  Place(id: 'angkor_wat_siem_reap', name: 'Angkor Wat', city: 'Siem Reap', country: 'Cambodia', cat: Cat.historical, img: 'Angkor_Wat', rating: 4.9, reviews: 33000, blurb: 'The largest religious monument in the world. Sunrise is the classic.', tags: ['UNESCO', 'Sunrise', 'Khmer']),
  Place(id: 'ta_prohm_siem_reap', name: 'Ta Prohm', city: 'Siem Reap', country: 'Cambodia', cat: Cat.historical, img: 'Ta_Prohm', rating: 4.8, reviews: 13800, blurb: 'Tree roots swallowing temple walls. Visit early or late.', tags: ['Jungle', 'Roots', 'Photography']),
  Place(id: 'royal_palace_phnom_penh', name: 'Royal Palace', city: 'Phnom Penh', country: 'Cambodia', cat: Cat.historical, img: 'Royal_Palace,_Phnom_Penh', rating: 4.5, reviews: 4800, blurb: 'Golden spires on the riverfront.', tags: ['Palace', 'Silver Pagoda', 'Culture']),
  Place(id: 'great_wall_at_mutianyu_beijing', name: 'Great Wall at Mutianyu', city: 'Beijing', country: 'China', cat: Cat.historical, img: 'Mutianyu', rating: 4.8, reviews: 17400, blurb: 'A restored section with fewer crowds than Badaling.', tags: ['Great Wall', 'Hiking', 'Cable car']),
  Place(id: 'forbidden_city_beijing', name: 'Forbidden City', city: 'Beijing', country: 'China', cat: Cat.historical, img: 'Forbidden_City', rating: 4.7, reviews: 27000, blurb: 'Nearly 1,000 buildings of the imperial palace.', tags: ['Imperial', 'Palace', 'Book ahead']),
  Place(id: 'the_bund_shanghai', name: 'The Bund', city: 'Shanghai', country: 'China', cat: Cat.attraction, img: 'The_Bund', rating: 4.7, reviews: 15400, blurb: 'Colonial facades facing Pudong\'s glowing towers.', tags: ['Skyline', 'Night', 'Walk']),
  Place(id: 'terracotta_army_xi_an', name: 'Terracotta Army', city: 'Xi\'an', country: 'China', cat: Cat.historical, img: 'Terracotta_Army', rating: 4.8, reviews: 19800, blurb: 'Thousands of life-sized clay warriors guarding the first emperor.', tags: ['UNESCO', 'Warriors', 'History']),
  Place(id: 'la_boca_caminito_buenos_aires', name: 'La Boca Caminito', city: 'Buenos Aires', country: 'Argentina', cat: Cat.attraction, img: 'Caminito', rating: 4.4, reviews: 7200, blurb: 'A street museum of painted houses and tango dancers.', tags: ['Colourful', 'Tango', 'Street art']),
  Place(id: 'fitz_roy_el_chalten', name: 'Fitz Roy', city: 'El Chaltén', country: 'Argentina', cat: Cat.attraction, img: 'Mount_Fitz_Roy', rating: 4.9, reviews: 6200, blurb: 'One of the most dramatic peaks in the Andes.', tags: ['Hiking', 'Patagonia', 'Mountains']),
  Place(id: 'recoleta_cemetery_buenos_aires', name: 'Recoleta Cemetery', city: 'Buenos Aires', country: 'Argentina', cat: Cat.gem, img: 'Recoleta_Cemetery', rating: 4.6, reviews: 8100, blurb: 'An elaborate city of marble tombs.', tags: ['Heritage', 'Cemetery', 'Eva Perón']),
  Place(id: 'al_balad_jeddah', name: 'Al-Balad', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Al-Balad,_Jeddah', rating: 4.7, reviews: 9100, blurb: 'Coral-stone houses with carved wooden balconies. A UNESCO site.', price: '\$', tags: ['UNESCO', 'Souq', 'Heritage']),
  Place(id: 'jeddah_corniche_jeddah', name: 'Jeddah Corniche', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Jeddah_Corniche', rating: 4.5, reviews: 7600, blurb: 'Waterfront promenade with sculptures and the floating mosque.', tags: ['Seaside', 'Sunset', 'Walks']),
  Place(id: 'al_baik_jeddah', name: 'Al Baik', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'Fried_chicken', rating: 4.8, reviews: 21000, blurb: 'Saudi\'s beloved fried chicken. A true local legend.', price: '\$', halal: true, tags: ['Halal', 'Local', 'Iconic']),
  Place(id: 'rijal_almaa_abha', name: 'Rijal Almaa', city: 'Abha', country: 'Saudi Arabia', cat: Cat.gem, img: 'Asir_Region', rating: 4.8, reviews: 3500, blurb: 'A village of stone towers and colourful windows.', tags: ['Heritage', 'Mountains', 'Village']),
  Place(id: 'najd_village_riyadh', name: 'Najd Village', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'Kabsa', rating: 4.6, reviews: 7800, blurb: 'Traditional Najdi dishes in a heritage-style setting.', price: '\$\$', halal: true, tags: ['Halal', 'Najdi', 'Traditional']),
  Place(id: 'edge_of_the_world_riyadh', name: 'Edge of the World', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Tuwaiq_Escarpment', rating: 4.8, reviews: 5400, blurb: 'Dramatic cliffs just outside Riyadh. Go before sunset.', tags: ['Cliffs', 'Sunset', 'Desert']),
  Place(id: 'ritz_carlton_riyadh_riyadh', name: 'Ritz-Carlton Riyadh', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.stay, img: 'Riyadh', rating: 4.7, reviews: 2100, blurb: 'A palace-like hotel set within lush gardens.', price: '\$\$\$\$', tags: ['Palace', 'Gardens', 'Luxury']),
  Place(id: 'quba_mosque_madinah', name: 'Quba Mosque', city: 'Madinah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Quba_Mosque', rating: 4.9, reviews: 12000, blurb: 'The first mosque built in Islam. A peaceful visit.', tags: ['Mosque', 'Historic', 'First mosque']),
  Place(id: 'tower_of_london_london', name: 'Tower of London', city: 'London', country: 'United Kingdom', cat: Cat.historical, img: 'Tower_of_London', rating: 4.7, reviews: 24500, blurb: 'A thousand years of royal history, and the Crown Jewels.', tags: ['Crown Jewels', 'Fortress', 'History']),
  Place(id: 'british_museum_london', name: 'British Museum', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'British_Museum', rating: 4.8, reviews: 27100, blurb: 'Free entry and millions of objects. Pick a wing and go deep.', tags: ['Free', 'Rosetta Stone', 'History']),
  Place(id: 'tower_bridge_london', name: 'Tower Bridge', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'Tower_Bridge', rating: 4.8, reviews: 26700, blurb: 'Walk the glass-floored high-level walkways.', tags: ['Iconic', 'Thames', 'Glass walkway']),
  Place(id: 'tayyabs_london', name: 'Tayyabs', city: 'London', country: 'United Kingdom', cat: Cat.restaurant, img: 'Whitechapel', rating: 4.6, reviews: 11400, blurb: 'A Punjabi grill house in Whitechapel, loud, packed and loved for lamb chops.', price: '\$\$', halal: true, tags: ['Halal', 'Punjabi', 'Lamb chops']),
  Place(id: 'mangal_1_london', name: 'Mangal 1', city: 'London', country: 'United Kingdom', cat: Cat.restaurant, img: 'Adana_kebabı', rating: 4.5, reviews: 4300, blurb: 'A Turkish ocakbasi in Dalston, known for its charcoal-grilled lamb.', price: '\$\$', halal: true, tags: ['Halal', 'Turkish', 'Dalston']),
  Place(id: 'edinburgh_castle_edinburgh', name: 'Edinburgh Castle', city: 'Edinburgh', country: 'United Kingdom', cat: Cat.historical, img: 'Edinburgh_Castle', rating: 4.7, reviews: 18700, blurb: 'Perched on an extinct volcano above the city.', tags: ['Castle', 'Views', 'Royal']),
  Place(id: 'the_savoy_london', name: 'The Savoy', city: 'London', country: 'United Kingdom', cat: Cat.stay, img: 'Savoy_Hotel', rating: 4.7, reviews: 5200, blurb: 'A grand Thames-side landmark hotel.', price: '\$\$\$\$', tags: ['Thames', 'Art deco', 'Historic']),
  Place(id: 'brandenburg_gate_berlin', name: 'Brandenburg Gate', city: 'Berlin', country: 'Germany', cat: Cat.historical, img: 'Brandenburg_Gate', rating: 4.7, reviews: 20100, blurb: 'The neoclassical symbol of a reunited city.', tags: ['Iconic', 'History', 'Free']),
  Place(id: 'museum_island_berlin', name: 'Museum Island', city: 'Berlin', country: 'Germany', cat: Cat.attraction, img: 'Museum_Island', rating: 4.7, reviews: 9100, blurb: 'Five world-class museums on one island in the Spree.', tags: ['UNESCO', 'Museums', 'Pergamon']),
  Place(id: 'marienplatz_munich', name: 'Marienplatz', city: 'Munich', country: 'Germany', cat: Cat.attraction, img: 'Marienplatz', rating: 4.6, reviews: 11600, blurb: 'The heart of Munich with a daily glockenspiel show.', tags: ['Square', 'Glockenspiel', 'Old town']),
  Place(id: 'neuschwanstein_castle_fussen', name: 'Neuschwanstein Castle', city: 'Füssen', country: 'Germany', cat: Cat.historical, img: 'Neuschwanstein_Castle', rating: 4.8, reviews: 23400, blurb: 'The fairytale castle that inspired Disney.', tags: ['Fairytale', 'Castle', 'Alps']),
  Place(id: 'mustafa_s_gemuse_kebap_berlin', name: 'Mustafa\'s Gemüse Kebap', city: 'Berlin', country: 'Germany', cat: Cat.restaurant, img: 'Döner_kebab', rating: 4.6, reviews: 8800, blurb: 'Berlin\'s famous veggie-packed döner. The line is part of the experience.', price: '\$', halal: true, tags: ['Halal', 'Döner', 'Street food']),
  Place(id: 'jungfraujoch_interlaken', name: 'Jungfraujoch', city: 'Interlaken', country: 'Switzerland', cat: Cat.attraction, img: 'Jungfraujoch', rating: 4.8, reviews: 12700, blurb: 'Europe\'s highest railway station, among glaciers and ice.', price: '\$\$\$', tags: ['Glacier', 'Train', 'Top of Europe']),
  Place(id: 'matterhorn_zermatt', name: 'Matterhorn', city: 'Zermatt', country: 'Switzerland', cat: Cat.attraction, img: 'Matterhorn', rating: 4.9, reviews: 11500, blurb: 'The most photographed peak in the Alps.', tags: ['Alps', 'Hiking', 'Iconic']),
  Place(id: 'chapel_bridge_lucerne', name: 'Chapel Bridge', city: 'Lucerne', country: 'Switzerland', cat: Cat.historical, img: 'Chapel_Bridge', rating: 4.6, reviews: 7600, blurb: 'A covered wooden bridge from 1333.', tags: ['Wooden bridge', 'Lake', 'Old town']),
  Place(id: 'jet_d_eau_geneva', name: 'Jet d\'Eau', city: 'Geneva', country: 'Switzerland', cat: Cat.attraction, img: 'Jet_d\'Eau', rating: 4.5, reviews: 6100, blurb: 'A 140-m fountain on Lake Geneva.', tags: ['Lake', 'Fountain', 'Free']),
  Place(id: 'schonbrunn_palace_vienna', name: 'Schönbrunn Palace', city: 'Vienna', country: 'Austria', cat: Cat.historical, img: 'Schönbrunn_Palace', rating: 4.7, reviews: 15600, blurb: 'The Habsburgs\' summer palace and gardens.', tags: ['Palace', 'Gardens', 'Imperial']),
  Place(id: 'hohensalzburg_fortress_salzburg', name: 'Hohensalzburg Fortress', city: 'Salzburg', country: 'Austria', cat: Cat.historical, img: 'Hohensalzburg_Fortress', rating: 4.6, reviews: 7700, blurb: 'A hilltop fortress above the old town.', tags: ['Castle', 'Views', 'Mozart city']),
  Place(id: 'hallstatt_hallstatt', name: 'Hallstatt', city: 'Hallstatt', country: 'Austria', cat: Cat.gem, img: 'Hallstatt', rating: 4.7, reviews: 8200, blurb: 'An alpine village mirrored in a lake.', tags: ['Lake', 'Village', 'Photography']),
  Place(id: 'rijksmuseum_amsterdam', name: 'Rijksmuseum', city: 'Amsterdam', country: 'Netherlands', cat: Cat.attraction, img: 'Rijksmuseum', rating: 4.8, reviews: 14900, blurb: 'Rembrandt\'s Night Watch and Dutch masters.', tags: ['Rembrandt', 'Art', 'Museum']),
  Place(id: 'anne_frank_house_amsterdam', name: 'Anne Frank House', city: 'Amsterdam', country: 'Netherlands', cat: Cat.historical, img: 'Anne_Frank_House', rating: 4.7, reviews: 13800, blurb: 'The hiding place where Anne wrote her diary.', tags: ['History', 'Museum', 'Book ahead']),
  Place(id: 'keukenhof_gardens_keukenhof', name: 'Keukenhof Gardens', city: 'Keukenhof', country: 'Netherlands', cat: Cat.attraction, img: 'Keukenhof', rating: 4.8, reviews: 8900, blurb: 'Seven million tulips in bloom each spring.', tags: ['Tulips', 'Spring', 'Gardens']),
  Place(id: 'prague_castle_prague', name: 'Prague Castle', city: 'Prague', country: 'Czechia', cat: Cat.historical, img: 'Prague_Castle', rating: 4.8, reviews: 14400, blurb: 'The largest ancient castle complex in the world.', tags: ['Castle', 'Views', 'Gothic']),
  Place(id: 'charles_bridge_prague', name: 'Charles Bridge', city: 'Prague', country: 'Czechia', cat: Cat.historical, img: 'Charles_Bridge', rating: 4.7, reviews: 17100, blurb: 'Walk at sunrise for empty views.', tags: ['Sunrise', 'Statues', 'Free']),
  Place(id: 'belem_tower_lisbon', name: 'Belém Tower', city: 'Lisbon', country: 'Portugal', cat: Cat.historical, img: 'Belém_Tower', rating: 4.6, reviews: 11200, blurb: 'A Manueline tower on the Tagus river.', tags: ['Manueline', 'UNESCO', 'Riverside']),
  Place(id: 'alfama_lisbon', name: 'Alfama', city: 'Lisbon', country: 'Portugal', cat: Cat.gem, img: 'Alfama', rating: 4.7, reviews: 9100, blurb: 'Winding lanes, fado houses and tiled walls.', price: '\$', tags: ['Fado', 'Old town', 'Viewpoints']),
  Place(id: 'pena_palace_sintra', name: 'Pena Palace', city: 'Sintra', country: 'Portugal', cat: Cat.historical, img: 'Pena_Palace', rating: 4.7, reviews: 13500, blurb: 'A candy-coloured palace above the forest.', tags: ['Palace', 'Colourful', 'Hilltop']),
  Place(id: 'ribeira_porto', name: 'Ribeira', city: 'Porto', country: 'Portugal', cat: Cat.attraction, img: 'Ribeira_Square', rating: 4.6, reviews: 6700, blurb: 'Colourful houses on the Douro river.', tags: ['Riverside', 'UNESCO', 'Sunset']),
  Place(id: 'dubrovnik_city_walls_dubrovnik', name: 'Dubrovnik City Walls', city: 'Dubrovnik', country: 'Croatia', cat: Cat.historical, img: 'Walls_of_Dubrovnik', rating: 4.8, reviews: 13400, blurb: 'Walk the walls at sunset.', tags: ['Walls', 'Sea views', 'Sunset']),
  Place(id: 'plitvice_lakes_plitvice', name: 'Plitvice Lakes', city: 'Plitvice', country: 'Croatia', cat: Cat.attraction, img: 'Plitvice_Lakes_National_Park', rating: 4.9, reviews: 10100, blurb: 'Sixteen terraced lakes linked by waterfalls.', tags: ['UNESCO', 'Waterfalls', 'Boardwalks']),
  Place(id: 'diocletian_s_palace_split', name: 'Diocletian\'s Palace', city: 'Split', country: 'Croatia', cat: Cat.historical, img: 'Diocletian\'s_Palace', rating: 4.7, reviews: 8600, blurb: 'A Roman palace you can live inside.', tags: ['Roman', 'Old town', 'Living history']),
  Place(id: 'blue_lagoon_reykjavik', name: 'Blue Lagoon', city: 'Reykjavík', country: 'Iceland', cat: Cat.attraction, img: 'Blue_Lagoon_(geothermal_spa)', rating: 4.6, reviews: 15100, blurb: 'A milky-blue geothermal spa.', price: '\$\$\$', tags: ['Geothermal', 'Spa', 'Milky blue']),
  Place(id: 'skogafoss_vik', name: 'Skógafoss', city: 'Vík', country: 'Iceland', cat: Cat.attraction, img: 'Skógafoss', rating: 4.8, reviews: 8200, blurb: 'A 60-m waterfall right off the ring road.', tags: ['Waterfall', 'South coast', 'Free']),
  Place(id: 'northern_lights_reykjavik', name: 'Northern Lights', city: 'Reykjavík', country: 'Iceland', cat: Cat.attraction, img: 'Aurora', rating: 4.8, reviews: 9100, blurb: 'Chase the aurora from September to March.', price: '\$\$', tags: ['Aurora', 'Winter', 'Night']),
  Place(id: 'geirangerfjord_flam', name: 'Geirangerfjord', city: 'Flåm', country: 'Norway', cat: Cat.attraction, img: 'Geirangerfjord', rating: 4.9, reviews: 6700, blurb: 'A dramatic fjord with waterfalls and steep cliffs.', tags: ['UNESCO', 'Fjord', 'Cruise']),
  Place(id: 'troms_northern_lights_troms', name: 'Tromsø Northern Lights', city: 'Tromsø', country: 'Norway', cat: Cat.attraction, img: 'Tromsø', rating: 4.8, reviews: 4800, blurb: 'One of the best places to see the aurora.', price: '\$\$', tags: ['Aurora', 'Arctic', 'Winter']),
  Place(id: 'red_square_moscow', name: 'Red Square', city: 'Moscow', country: 'Russia', cat: Cat.historical, img: 'Red_Square', rating: 4.8, reviews: 19700, blurb: 'The Kremlin and the colourful domes of St Basil\'s.', tags: ['Kremlin', 'Iconic', 'Free']),
  Place(id: 'hermitage_museum_saint_petersburg', name: 'Hermitage Museum', city: 'Saint Petersburg', country: 'Russia', cat: Cat.attraction, img: 'Hermitage_Museum', rating: 4.8, reviews: 12400, blurb: 'Millions of works inside the former Winter Palace.', tags: ['Art', 'Palace', 'Imperial']),
  Place(id: 'szechenyi_thermal_bath_budapest', name: 'Széchenyi Thermal Bath', city: 'Budapest', country: 'Hungary', cat: Cat.attraction, img: 'Széchenyi_thermal_bath', rating: 4.7, reviews: 15100, blurb: 'Soak in a yellow palace of steaming pools.', price: '\$\$', tags: ['Spa', 'Thermal', 'Neo-baroque']),
  Place(id: 'hungarian_parliament_budapest', name: 'Hungarian Parliament', city: 'Budapest', country: 'Hungary', cat: Cat.historical, img: 'Hungarian_Parliament_Building', rating: 4.8, reviews: 11700, blurb: 'The Danube\'s most beautiful building, lit at night.', tags: ['Danube', 'Gothic', 'Night']),
  Place(id: 'grand_palace_bangkok', name: 'Grand Palace', city: 'Bangkok', country: 'Thailand', cat: Cat.historical, img: 'Grand_Palace', rating: 4.7, reviews: 22400, blurb: 'The glittering former royal residence.', tags: ['Palace', 'Emerald Buddha', 'Dress code']),
  Place(id: 'wat_arun_bangkok', name: 'Wat Arun', city: 'Bangkok', country: 'Thailand', cat: Cat.historical, img: 'Wat_Arun', rating: 4.7, reviews: 13100, blurb: 'A riverside temple, best at sunset.', tags: ['Temple', 'River', 'Sunset']),
  Place(id: 'phi_phi_islands_phuket', name: 'Phi Phi Islands', city: 'Phuket', country: 'Thailand', cat: Cat.attraction, img: 'Phi_Phi_Islands', rating: 4.7, reviews: 10800, blurb: 'Turquoise lagoons and cliffs off Phuket.', price: '\$\$', tags: ['Boat', 'Snorkelling', 'Beaches']),
  Place(id: 'doi_suthep_chiang_mai', name: 'Doi Suthep', city: 'Chiang Mai', country: 'Thailand', cat: Cat.historical, img: 'Wat_Phra_That_Doi_Suthep', rating: 4.7, reviews: 6900, blurb: 'A golden mountaintop temple above Chiang Mai.', tags: ['Temple', 'Mountain', 'Views']),
  Place(id: 'petronas_towers_kuala_lumpur', name: 'Petronas Towers', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.attraction, img: 'Petronas_Towers', rating: 4.8, reviews: 21000, blurb: 'The twin towers glow beautifully at night.', price: '\$\$', tags: ['Skybridge', 'Iconic', 'Night']),
  Place(id: 'nasi_kandar_pelita_kuala_lumpur', name: 'Nasi Kandar Pelita', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.restaurant, img: 'Nasi_kandar', rating: 4.4, reviews: 6300, blurb: 'A popular Indian-Muslim restaurant serving rice with curries, open late.', price: '\$', halal: true, tags: ['Halal', 'Local', 'Nasi kandar']),
  Place(id: 'langkawi_sky_bridge_langkawi', name: 'Langkawi Sky Bridge', city: 'Langkawi', country: 'Malaysia', cat: Cat.attraction, img: 'Langkawi_Sky_Bridge', rating: 4.6, reviews: 5100, blurb: 'A curved bridge hovering above the rainforest.', price: '\$', tags: ['Cable car', 'Views', 'Island']),
  Place(id: 'george_town_penang', name: 'George Town', city: 'Penang', country: 'Malaysia', cat: Cat.gem, img: 'George_Town,_Penang', rating: 4.7, reviews: 8400, blurb: 'Murals, temples and Malaysia\'s best street food.', tags: ['UNESCO', 'Street art', 'Food']),
  Place(id: 'uluwatu_temple_bali', name: 'Uluwatu Temple', city: 'Bali', country: 'Indonesia', cat: Cat.historical, img: 'Uluwatu_Temple', rating: 4.7, reviews: 9100, blurb: 'A clifftop temple with sunset dances.', tags: ['Cliff', 'Sunset', 'Kecak dance']),
  Place(id: 'tegallalang_rice_terraces_bali', name: 'Tegallalang Rice Terraces', city: 'Bali', country: 'Indonesia', cat: Cat.gem, img: 'Tegallalang', rating: 4.5, reviews: 7100, blurb: 'Emerald terraces near Ubud.', tags: ['Rice', 'Swing', 'Photography']),
  Place(id: 'borobudur_yogyakarta', name: 'Borobudur', city: 'Yogyakarta', country: 'Indonesia', cat: Cat.historical, img: 'Borobudur', rating: 4.9, reviews: 14200, blurb: 'The world\'s largest Buddhist temple.', tags: ['UNESCO', 'Buddhist', 'Sunrise']),
  Place(id: 'istiqlal_mosque_jakarta', name: 'Istiqlal Mosque', city: 'Jakarta', country: 'Indonesia', cat: Cat.historical, img: 'Istiqlal_Mosque,_Jakarta', rating: 4.8, reviews: 5800, blurb: 'Southeast Asia\'s largest mosque.', tags: ['Mosque', 'Largest in SE Asia', 'Free']),
  Place(id: 'ha_long_bay_ha_long', name: 'Ha Long Bay', city: 'Hạ Long', country: 'Vietnam', cat: Cat.attraction, img: 'Ha_Long_Bay', rating: 4.8, reviews: 14800, blurb: 'Thousands of limestone islands.', price: '\$\$', tags: ['UNESCO', 'Cruise', 'Limestone']),
  Place(id: 'hoi_an_ancient_town_hoi_an', name: 'Hoi An Ancient Town', city: 'Hội An', country: 'Vietnam', cat: Cat.gem, img: 'Hoi_An_Ancient_Town', rating: 4.8, reviews: 11300, blurb: 'A lantern-lit old trading port.', tags: ['Lanterns', 'UNESCO', 'Tailors']),
  Place(id: 'pho_gia_truyen_hanoi', name: 'Pho Gia Truyen', city: 'Hanoi', country: 'Vietnam', cat: Cat.restaurant, img: 'Phở', rating: 4.6, reviews: 5200, blurb: 'A beloved pho shop with a daily queue.', price: '\$', tags: ['Pho', 'Local', 'Old Quarter']),
  Place(id: 'gyeongbokgung_palace_seoul', name: 'Gyeongbokgung Palace', city: 'Seoul', country: 'South Korea', cat: Cat.historical, img: 'Gyeongbokgung', rating: 4.7, reviews: 16700, blurb: 'The grandest of Seoul\'s palaces.', tags: ['Palace', 'Hanbok', 'Guard change']),
  Place(id: 'n_seoul_tower_seoul', name: 'N Seoul Tower', city: 'Seoul', country: 'South Korea', cat: Cat.attraction, img: 'N_Seoul_Tower', rating: 4.5, reviews: 11500, blurb: 'A tower on Namsan Mountain with panoramic views.', tags: ['Views', 'Night', 'Love locks']),
  Place(id: 'hallasan_jeju', name: 'Hallasan', city: 'Jeju', country: 'South Korea', cat: Cat.attraction, img: 'Hallasan', rating: 4.7, reviews: 5100, blurb: 'South Korea\'s highest peak.', tags: ['Hike', 'Volcano', 'Nature']),
  Place(id: 'hanifaru_bay_baa_atoll', name: 'Hanifaru Bay', city: 'Baa Atoll', country: 'Maldives', cat: Cat.attraction, img: 'Manta_ray', rating: 4.9, reviews: 2100, blurb: 'Mass gatherings of manta rays (May to November).', price: '\$\$\$', tags: ['Manta rays', 'UNESCO', 'Snorkel']),
  Place(id: 'overwater_villas_male', name: 'Overwater Villas', city: 'Malé', country: 'Maldives', cat: Cat.stay, img: 'Maldives', rating: 4.9, reviews: 3200, blurb: 'The iconic overwater villa stay.', price: '\$\$\$\$', tags: ['Overwater', 'Lagoon', 'Honeymoon']),
  Place(id: 'sigiriya_sigiriya', name: 'Sigiriya', city: 'Sigiriya', country: 'Sri Lanka', cat: Cat.historical, img: 'Sigiriya', rating: 4.8, reviews: 9600, blurb: 'A rock fortress rising from the jungle.', tags: ['UNESCO', 'Rock fortress', 'Sunrise']),
  Place(id: 'nine_arches_bridge_ella', name: 'Nine Arches Bridge', city: 'Ella', country: 'Sri Lanka', cat: Cat.gem, img: 'Nine_Arches_Bridge', rating: 4.7, reviews: 5300, blurb: 'A famous railway viaduct in the tea hills.', tags: ['Train', 'Photography', 'Tea']),
  Place(id: 'old_tbilisi_tbilisi', name: 'Old Tbilisi', city: 'Tbilisi', country: 'Georgia', cat: Cat.gem, img: 'Tbilisi', rating: 4.6, reviews: 7600, blurb: 'Wooden balconies and sulfur baths.', tags: ['Old town', 'Baths', 'Cafés']),
  Place(id: 'gergeti_trinity_church_kazbegi', name: 'Gergeti Trinity Church', city: 'Kazbegi', country: 'Georgia', cat: Cat.attraction, img: 'Gergeti_Trinity_Church', rating: 4.9, reviews: 4500, blurb: 'A church set against the Caucasus.', tags: ['Mountains', 'Church', 'Hike']),
  Place(id: 'old_city_baku_baku', name: 'Old City Baku', city: 'Baku', country: 'Azerbaijan', cat: Cat.historical, img: 'Icheri_Sheher', rating: 4.6, reviews: 5800, blurb: 'A walled old city with the Maiden Tower.', tags: ['UNESCO', 'Maiden Tower', 'Walls']),
  Place(id: 'flame_towers_baku', name: 'Flame Towers', city: 'Baku', country: 'Azerbaijan', cat: Cat.attraction, img: 'Flame_Towers', rating: 4.7, reviews: 6100, blurb: 'Three towers that shimmer like flames.', tags: ['Skyline', 'Night', 'Lights']),
  Place(id: 'stari_most_mostar', name: 'Stari Most', city: 'Mostar', country: 'Bosnia and Herzegovina', cat: Cat.historical, img: 'Stari_Most', rating: 4.8, reviews: 7100, blurb: 'The reconstructed Ottoman bridge.', tags: ['UNESCO', 'Bridge', 'Diving']),
  Place(id: 'cevabdzinica_zeljo_sarajevo', name: 'Ćevabdžinica Željo', city: 'Sarajevo', country: 'Bosnia and Herzegovina', cat: Cat.restaurant, img: 'Ćevapi', rating: 4.7, reviews: 4900, blurb: 'Famous for ćevapi grilled over charcoal.', price: '\$', halal: true, tags: ['Halal', 'Ćevapi', 'Baščaršija']),
  Place(id: 'berat_berat', name: 'Berat', city: 'Berat', country: 'Albania', cat: Cat.historical, img: 'Berat', rating: 4.7, reviews: 2900, blurb: 'The town of a thousand windows.', tags: ['UNESCO', 'City of 1000 windows', 'Walks']),
  Place(id: 'ksamil_beaches_ksamil', name: 'Ksamil Beaches', city: 'Ksamil', country: 'Albania', cat: Cat.attraction, img: 'Ksamil', rating: 4.6, reviews: 2400, blurb: 'Turquoise water at the Greek border.', tags: ['Beaches', 'Turquoise', 'Summer']),
  Place(id: 'registan_samarkand', name: 'Registan', city: 'Samarkand', country: 'Uzbekistan', cat: Cat.historical, img: 'Registan', rating: 4.9, reviews: 6700, blurb: 'A trio of madrasas glittering with tilework.', tags: ['Silk Road', 'UNESCO', 'Madrasa']),
  Place(id: 'kalyan_minaret_bukhara', name: 'Kalyan Minaret', city: 'Bukhara', country: 'Uzbekistan', cat: Cat.historical, img: 'Kalyan_Minaret', rating: 4.7, reviews: 3500, blurb: 'A 12th-century minaret in old Bukhara.', tags: ['Minaret', 'Silk Road', 'Old town']),
  Place(id: 'sultan_qaboos_grand_mosque_muscat', name: 'Sultan Qaboos Grand Mosque', city: 'Muscat', country: 'Oman', cat: Cat.historical, img: 'Sultan_Qaboos_Grand_Mosque', rating: 4.9, reviews: 9300, blurb: 'One of the most beautiful mosques in the Gulf.', tags: ['Mosque', 'Chandelier', 'Free']),
  Place(id: 'wahiba_sands_wahiba', name: 'Wahiba Sands', city: 'Wahiba', country: 'Oman', cat: Cat.gem, img: 'Arabian_Desert', rating: 4.7, reviews: 2800, blurb: 'Orange dunes and desert camps.', price: '\$\$', tags: ['Desert', 'Camp', 'Stars']),
  Place(id: 'nizwa_fort_nizwa', name: 'Nizwa Fort', city: 'Nizwa', country: 'Oman', cat: Cat.historical, img: 'Nizwa_Fort', rating: 4.7, reviews: 2500, blurb: 'A round fort and Friday goat market.', tags: ['Fort', 'Souq', 'Goat market']),
  Place(id: 'museum_of_islamic_art_doha', name: 'Museum of Islamic Art', city: 'Doha', country: 'Qatar', cat: Cat.attraction, img: 'Museum_of_Islamic_Art,_Doha', rating: 4.8, reviews: 6200, blurb: 'A striking waterfront museum.', tags: ['Museum', 'I.M. Pei', 'Free']),
  Place(id: 'souq_waqif_doha', name: 'Souq Waqif', city: 'Doha', country: 'Qatar', cat: Cat.gem, img: 'Souq_Waqif', rating: 4.7, reviews: 9100, blurb: 'A traditional market, best after sunset.', price: '\$\$', tags: ['Souq', 'Halal', 'Evenings']),
  Place(id: 'qal_at_al_bahrain_manama', name: 'Qal\'at al-Bahrain', city: 'Manama', country: 'Bahrain', cat: Cat.historical, img: 'Bahrain_Fort', rating: 4.5, reviews: 2600, blurb: 'A UNESCO fort with layers of history.', tags: ['UNESCO', 'Fort', 'Archaeology']),
  Place(id: 'bahrain_world_trade_center_manama', name: 'Bahrain World Trade Center', city: 'Manama', country: 'Bahrain', cat: Cat.attraction, img: 'Bahrain_World_Trade_Center', rating: 4.4, reviews: 2000, blurb: 'Twin towers with built-in turbines.', tags: ['Skyline', 'Turbines', 'Modern']),
  Place(id: 'kuwait_towers_kuwait_city', name: 'Kuwait Towers', city: 'Kuwait City', country: 'Kuwait', cat: Cat.attraction, img: 'Kuwait_Towers', rating: 4.6, reviews: 4000, blurb: 'Slim towers on the Arabian Gulf.', tags: ['Iconic', 'Sea', 'Sunset']),
  Place(id: 'grand_mosque_kuwait_kuwait_city', name: 'Grand Mosque Kuwait', city: 'Kuwait City', country: 'Kuwait', cat: Cat.historical, img: 'Grand_Mosque_(Kuwait)', rating: 4.7, reviews: 2800, blurb: 'The country\'s largest mosque.', tags: ['Mosque', 'Architecture', 'Free']),
  Place(id: 'baalbek_baalbek', name: 'Baalbek', city: 'Baalbek', country: 'Lebanon', cat: Cat.historical, img: 'Baalbek', rating: 4.8, reviews: 3300, blurb: 'Colossal Roman temples.', tags: ['Roman', 'UNESCO', 'Temple']),
  Place(id: 'raouche_rocks_beirut', name: 'Raouché Rocks', city: 'Beirut', country: 'Lebanon', cat: Cat.attraction, img: 'Raouché', rating: 4.6, reviews: 4100, blurb: 'Sea arches off the Beirut coast.', tags: ['Sea', 'Rocks', 'Sunset']),
  Place(id: 'sidi_bou_said_sidi_bou_said', name: 'Sidi Bou Said', city: 'Sidi Bou Said', country: 'Tunisia', cat: Cat.gem, img: 'Sidi_Bou_Said', rating: 4.6, reviews: 3500, blurb: 'A blue-and-white cliff village.', tags: ['Blue', 'White', 'Sea']),
  Place(id: 'carthage_tunis', name: 'Carthage', city: 'Tunis', country: 'Tunisia', cat: Cat.historical, img: 'Carthage', rating: 4.5, reviews: 3100, blurb: 'The ruins of a great ancient capital.', tags: ['Punic', 'Roman', 'UNESCO']),
  Place(id: 'table_mountain_cape_town', name: 'Table Mountain', city: 'Cape Town', country: 'South Africa', cat: Cat.attraction, img: 'Table_Mountain', rating: 4.8, reviews: 14900, blurb: 'A flat-topped mountain over the city.', tags: ['Cable car', 'Views', 'Hike']),
  Place(id: 'bo_kaap_cape_town', name: 'Bo-Kaap', city: 'Cape Town', country: 'South Africa', cat: Cat.gem, img: 'Bo-Kaap', rating: 4.6, reviews: 5300, blurb: 'Pastel houses and Cape Malay food, with many halal kitchens.', price: '\$', tags: ['Colourful', 'Cape Malay', 'Halal food']),
  Place(id: 'kruger_national_park_kruger', name: 'Kruger National Park', city: 'Kruger', country: 'South Africa', cat: Cat.attraction, img: 'Kruger_National_Park', rating: 4.8, reviews: 8900, blurb: 'A Big Five safari.', price: '\$\$\$', tags: ['Safari', 'Big Five', 'Wildlife']),
  Place(id: 'maasai_mara_maasai_mara', name: 'Maasai Mara', city: 'Maasai Mara', country: 'Kenya', cat: Cat.attraction, img: 'Maasai_Mara', rating: 4.9, reviews: 7200, blurb: 'Home of the Great Migration.', price: '\$\$\$', tags: ['Safari', 'Great Migration', 'Wildlife']),
  Place(id: 'stone_town_zanzibar', name: 'Stone Town', city: 'Zanzibar', country: 'Tanzania', cat: Cat.historical, img: 'Stone_Town', rating: 4.7, reviews: 4100, blurb: 'A UNESCO old town of carved doors.', price: '\$\$', tags: ['UNESCO', 'Swahili', 'Spices']),
  Place(id: 'serengeti_serengeti', name: 'Serengeti', city: 'Serengeti', country: 'Tanzania', cat: Cat.attraction, img: 'Serengeti_National_Park', rating: 4.9, reviews: 6800, blurb: 'Endless plains and wildebeest herds.', price: '\$\$\$', tags: ['Safari', 'Migration', 'Plains']),
  Place(id: 'teotihuacan_teotihuacan', name: 'Teotihuacan', city: 'Teotihuacán', country: 'Mexico', cat: Cat.historical, img: 'Teotihuacan', rating: 4.8, reviews: 11600, blurb: 'Pyramids of the Sun and Moon.', tags: ['Pyramids', 'UNESCO', 'Sunrise']),
  Place(id: 'chichen_itza_chichen_itza', name: 'Chichén Itzá', city: 'Chichén Itzá', country: 'Mexico', cat: Cat.historical, img: 'Chichen_Itza', rating: 4.8, reviews: 14100, blurb: 'A Maya pyramid and one of the new seven wonders.', tags: ['Maya', 'Pyramid', 'Wonder']),
  Place(id: 'tulum_cancun', name: 'Tulum', city: 'Cancún', country: 'Mexico', cat: Cat.attraction, img: 'Tulum', rating: 4.6, reviews: 8200, blurb: 'Maya ruins above a Caribbean beach.', price: '\$\$', tags: ['Beach', 'Ruins', 'Cenotes']),
  Place(id: 'christ_the_redeemer_rio_de_janeiro', name: 'Christ the Redeemer', city: 'Rio de Janeiro', country: 'Brazil', cat: Cat.attraction, img: 'Christ_the_Redeemer_(statue)', rating: 4.8, reviews: 26400, blurb: 'The statue over Rio.', tags: ['Iconic', 'Views', 'Wonder']),
  Place(id: 'iguazu_falls_foz_do_iguacu', name: 'Iguazu Falls', city: 'Foz do Iguaçu', country: 'Brazil', cat: Cat.attraction, img: 'Iguazu_Falls', rating: 4.9, reviews: 11200, blurb: '275 waterfalls on the border.', tags: ['Waterfalls', 'Wonder', 'National park']),
  Place(id: 'lake_louise_banff', name: 'Lake Louise', city: 'Banff', country: 'Canada', cat: Cat.attraction, img: 'Lake_Louise_(Alberta)', rating: 4.9, reviews: 14100, blurb: 'An unreal turquoise lake in the Rockies.', tags: ['Lake', 'Rockies', 'Turquoise']),
  Place(id: 'niagara_falls_niagara_falls', name: 'Niagara Falls', city: 'Niagara Falls', country: 'Canada', cat: Cat.attraction, img: 'Niagara_Falls', rating: 4.7, reviews: 17100, blurb: 'The world-famous waterfalls.', tags: ['Waterfalls', 'Boat tour', 'Iconic']),
  Place(id: 'cn_tower_toronto', name: 'CN Tower', city: 'Toronto', country: 'Canada', cat: Cat.attraction, img: 'CN_Tower', rating: 4.6, reviews: 11900, blurb: 'Toronto\'s glass-floor tower.', price: '\$\$', tags: ['Skyline', 'EdgeWalk', 'Views']),
  Place(id: 'sydney_opera_house_sydney', name: 'Sydney Opera House', city: 'Sydney', country: 'Australia', cat: Cat.attraction, img: 'Sydney_Opera_House', rating: 4.8, reviews: 21700, blurb: 'An icon of modern architecture.', tags: ['Iconic', 'Harbour', 'Sails']),
  Place(id: 'great_barrier_reef_cairns', name: 'Great Barrier Reef', city: 'Cairns', country: 'Australia', cat: Cat.attraction, img: 'Great_Barrier_Reef', rating: 4.9, reviews: 13400, blurb: 'The world\'s largest coral reef.', price: '\$\$\$', tags: ['Reef', 'Snorkel', 'UNESCO']),
  Place(id: 'milford_sound_milford_sound', name: 'Milford Sound', city: 'Milford Sound', country: 'New Zealand', cat: Cat.attraction, img: 'Milford_Sound', rating: 4.9, reviews: 8300, blurb: 'A spectacular fiord.', price: '\$\$', tags: ['Fjord', 'Cruise', 'Waterfalls']),
  Place(id: 'queenstown_queenstown', name: 'Queenstown', city: 'Queenstown', country: 'New Zealand', cat: Cat.attraction, img: 'Queenstown,_New_Zealand', rating: 4.8, reviews: 7100, blurb: 'Bungee, ski and Lake Wakatipu.', price: '\$\$\$', tags: ['Adventure', 'Lake', 'Mountains']),
  Place(id: 'everest_base_camp_everest_region', name: 'Everest Base Camp', city: 'Everest Region', country: 'Nepal', cat: Cat.attraction, img: 'Mount_Everest', rating: 4.9, reviews: 5900, blurb: 'The trek of a lifetime.', price: '\$\$', tags: ['Trek', 'Himalayas', 'Bucket list']),
  Place(id: 'boudhanath_stupa_kathmandu', name: 'Boudhanath Stupa', city: 'Kathmandu', country: 'Nepal', cat: Cat.historical, img: 'Boudhanath', rating: 4.7, reviews: 4600, blurb: 'One of the largest stupas in the world.', tags: ['Stupa', 'Buddhist', 'Prayer flags']),
  Place(id: 'el_nido_lagoons_el_nido', name: 'El Nido Lagoons', city: 'El Nido', country: 'Philippines', cat: Cat.attraction, img: 'El_Nido,_Palawan', rating: 4.8, reviews: 5200, blurb: 'Limestone cliffs and hidden lagoons.', price: '\$\$', tags: ['Island hopping', 'Lagoons', 'Kayak']),
  Place(id: 'chocolate_hills_bohol', name: 'Chocolate Hills', city: 'Bohol', country: 'Philippines', cat: Cat.attraction, img: 'Chocolate_Hills', rating: 4.6, reviews: 3800, blurb: '1,200 grass-covered hills.', tags: ['Hills', 'Tarsier', 'Views']),
  Place(id: 'big_almaty_lake_almaty', name: 'Big Almaty Lake', city: 'Almaty', country: 'Kazakhstan', cat: Cat.attraction, img: 'Big_Almaty_Lake', rating: 4.8, reviews: 2700, blurb: 'A glacial lake above Almaty.', tags: ['Lake', 'Mountains', 'Hike']),
  Place(id: 'bayterek_tower_astana', name: 'Bayterek Tower', city: 'Astana', country: 'Kazakhstan', cat: Cat.attraction, img: 'Bayterek_Tower', rating: 4.5, reviews: 2100, blurb: 'The symbol of modern Astana.', tags: ['Skyline', 'Futuristic', 'Capital']),
  Place(id: 'badshahi_mosque_lahore', name: 'Badshahi Mosque', city: 'Lahore', country: 'Pakistan', cat: Cat.historical, img: 'Badshahi_Mosque', rating: 4.8, reviews: 5200, blurb: 'One of the largest mosques in the world.', tags: ['Mughal', 'Mosque', 'Sandstone']),
  Place(id: 'hunza_valley_hunza', name: 'Hunza Valley', city: 'Hunza', country: 'Pakistan', cat: Cat.gem, img: 'Hunza_Valley', rating: 4.9, reviews: 2600, blurb: 'A valley under snow-covered peaks.', tags: ['Mountains', 'Apricots', 'Karakoram']),
  Place(id: 'cliffs_of_moher_clare', name: 'Cliffs of Moher', city: 'Clare', country: 'Ireland', cat: Cat.attraction, img: 'Cliffs_of_Moher', rating: 4.8, reviews: 10200, blurb: 'Atlantic cliffs rising 214 m.', tags: ['Cliffs', 'Atlantic', 'Hike']),
  Place(id: 'gamla_stan_stockholm', name: 'Gamla Stan', city: 'Stockholm', country: 'Sweden', cat: Cat.attraction, img: 'Gamla_stan', rating: 4.7, reviews: 7400, blurb: 'Stockholm\'s medieval old town.', tags: ['Old town', 'Cafés', 'Islands']),
  Place(id: 'wawel_castle_krakow', name: 'Wawel Castle', city: 'Kraków', country: 'Poland', cat: Cat.historical, img: 'Wawel_Castle', rating: 4.7, reviews: 7900, blurb: 'A royal castle on a hill.', tags: ['Castle', 'Royal', 'Old town']),
  Place(id: 'casbah_of_algiers_algiers', name: 'Casbah of Algiers', city: 'Algiers', country: 'Algeria', cat: Cat.historical, img: 'Casbah_of_Algiers', rating: 4.4, reviews: 1500, blurb: 'A hilltop medina above the bay.', tags: ['UNESCO', 'Medina', 'Heritage']),
  Place(id: 'park_hyatt_tokyo_tokyo', name: 'Park Hyatt Tokyo', city: 'Tokyo', country: 'Japan', cat: Cat.stay, img: 'Park_Hyatt_Tokyo', rating: 4.8, reviews: 3900, blurb: 'Views of Mount Fuji from the 52nd floor.', price: '\$\$\$\$', tags: ['Skyline', 'Luxury', 'Shinjuku']),
  Place(id: 'kuromon_market_osaka', name: 'Kuromon Market', city: 'Osaka', country: 'Japan', cat: Cat.restaurant, img: 'Takoyaki', rating: 4.5, reviews: 7200, blurb: 'Osaka\'s kitchen: grilled seafood, wagyu skewers and fruit.', price: '\$\$', tags: ['Market', 'Seafood', 'Street food']),
  Place(id: 'nishiki_market_kyoto', name: 'Nishiki Market', city: 'Kyoto', country: 'Japan', cat: Cat.restaurant, img: 'Nishiki_Market', rating: 4.5, reviews: 10400, blurb: 'Five blocks of pickles, tofu and sweets, known as Kyoto\'s kitchen.', price: '\$\$', tags: ['Market', 'Tsukemono', 'Kyoto food']),
  Place(id: 'hotel_hassler_roma_rome', name: 'Hotel Hassler Roma', city: 'Rome', country: 'Italy', cat: Cat.stay, img: 'Trinità_dei_Monti', rating: 4.8, reviews: 1600, blurb: 'Perched above the Spanish Steps with rooftop views.', price: '\$\$\$\$', tags: ['Spanish Steps', 'Views', 'Classic']),
  Place(id: 'osteria_francescana_modena', name: 'Osteria Francescana', city: 'Modena', country: 'Italy', cat: Cat.restaurant, img: 'Massimo_Bottura', rating: 4.9, reviews: 1800, blurb: 'Massimo Bottura\'s three-star restaurant, a bucket-list meal.', price: '\$\$\$\$', tags: ['Fine dining', 'Michelin', 'Modena']),
  Place(id: 'la_boqueria_barcelona', name: 'La Boqueria', city: 'Barcelona', country: 'Spain', cat: Cat.restaurant, img: 'La_Boqueria', rating: 4.5, reviews: 24000, blurb: 'A giant market of fruit, fresh juices, seafood and sweets.', price: '\$\$', tags: ['Market', 'Juices', 'Ramblas']),
  Place(id: 'cafe_de_flore_paris', name: 'Café de Flore', city: 'Paris', country: 'France', cat: Cat.restaurant, img: 'Café_de_Flore', rating: 4.3, reviews: 13500, blurb: 'Where Sartre and de Beauvoir wrote. Go for hot chocolate.', price: '\$\$\$', tags: ['Café', 'Literary', 'Saint-Germain']),
  Place(id: 'le_bristol_paris_paris', name: 'Le Bristol Paris', city: 'Paris', country: 'France', cat: Cat.stay, img: 'Hôtel_Le_Bristol_Paris', rating: 4.8, reviews: 1700, blurb: 'A palace hotel with a lovely garden.', price: '\$\$\$\$', tags: ['Palace', 'Garden', 'Faubourg']),
  Place(id: 'lahore_kebab_house_london', name: 'Lahore Kebab House', city: 'London', country: 'United Kingdom', cat: Cat.restaurant, img: 'Seekh_kebab', rating: 4.5, reviews: 7800, blurb: 'No-frills halal grill house serving smoky seekh kebabs and lamb chops.', price: '\$', halal: true, tags: ['Halal', 'Punjabi', 'Whitechapel']),
  Place(id: 'borough_market_london', name: 'Borough Market', city: 'London', country: 'United Kingdom', cat: Cat.restaurant, img: 'Borough_Market', rating: 4.6, reviews: 27000, blurb: 'London\'s oldest food market, great on weekdays.', price: '\$\$', tags: ['Market', 'Street food', 'Historic']),
  Place(id: 'kebab_cafe_astoria_new_york_city', name: 'Kebab Cafe Astoria', city: 'New York City', country: 'United States', cat: Cat.restaurant, img: 'Kebab', rating: 4.6, reviews: 1700, blurb: 'Egyptian kebabs and home cooking in Astoria.', price: '\$\$', halal: true, tags: ['Halal', 'Egyptian', 'Astoria']),
  Place(id: 'joe_s_pizza_new_york_city', name: 'Joe\'s Pizza', city: 'New York City', country: 'United States', cat: Cat.restaurant, img: 'New_York-style_pizza', rating: 4.6, reviews: 13600, blurb: 'A classic New York slice on a paper plate.', price: '\$', tags: ['Pizza', 'Slice', 'Greenwich Village']),
  Place(id: 'grand_central_market_los_angeles', name: 'Grand Central Market', city: 'Los Angeles', country: 'United States', cat: Cat.restaurant, img: 'Grand_Central_Market', rating: 4.6, reviews: 18000, blurb: 'A historic food hall with taquerias and bakeries.', price: '\$\$', tags: ['Market', 'Food hall', 'Downtown']),
  Place(id: 'atlantis_the_palm_dubai', name: 'Atlantis The Palm', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.stay, img: 'Atlantis,_The_Palm', rating: 4.6, reviews: 11200, blurb: 'Resort with a waterpark and underwater suites.', price: '\$\$\$\$', tags: ['Resort', 'Aquaventure', 'Palm']),
  Place(id: 'al_fanar_restaurant_dubai', name: 'Al Fanar Restaurant', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.restaurant, img: 'Machboos', rating: 4.6, reviews: 8300, blurb: 'Emirati home cooking in a heritage-style setting.', price: '\$\$', halal: true, tags: ['Halal', 'Emirati', 'Heritage']),
  Place(id: 'bu_qtair_dubai', name: 'Bu Qtair', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.restaurant, img: 'Seafood', rating: 4.7, reviews: 7200, blurb: 'A casual seafood shack beside the Burj Al Arab.', price: '\$', halal: true, tags: ['Halal', 'Seafood', 'Jumeirah']),
  Place(id: 'cragan_palace_kempinski_istanbul', name: 'Çırağan Palace Kempinski', city: 'Istanbul', country: 'Turkey', cat: Cat.stay, img: 'Çırağan_Palace', rating: 4.8, reviews: 4100, blurb: 'An Ottoman palace hotel on the Bosphorus.', price: '\$\$\$\$', tags: ['Bosphorus', 'Ottoman', 'Palace']),
  Place(id: 'ciya_sofras_istanbul', name: 'Çiya Sofrası', city: 'Istanbul', country: 'Turkey', cat: Cat.restaurant, img: 'Turkish_cuisine', rating: 4.7, reviews: 6700, blurb: 'A Kadıköy kitchen reviving regional Anatolian dishes.', price: '\$\$', halal: true, tags: ['Halal', 'Anatolian', 'Kadıköy']),
  Place(id: 'balat_istanbul', name: 'Balat', city: 'Istanbul', country: 'Turkey', cat: Cat.gem, img: 'Balat,_Istanbul', rating: 4.6, reviews: 4900, blurb: 'Pastel houses, antique shops and cafés in a quiet district.', tags: ['Colourful', 'Cafés', 'Walks']),
  Place(id: 'koshary_abou_tarek_cairo', name: 'Koshary Abou Tarek', city: 'Cairo', country: 'Egypt', cat: Cat.restaurant, img: 'Koshary', rating: 4.6, reviews: 12000, blurb: 'Egypt\'s national dish, served in huge bowls since 1950.', price: '\$', halal: true, tags: ['Halal', 'Koshary', 'Downtown']),
  Place(id: 'mena_house_cairo', name: 'Mena House', city: 'Cairo', country: 'Egypt', cat: Cat.stay, img: 'Mena_House', rating: 4.7, reviews: 6100, blurb: 'A historic palace hotel with views of the Giza pyramids.', price: '\$\$\$\$', tags: ['Pyramid views', 'Palace', 'Historic']),
  Place(id: 'cafe_des_epices_marrakech', name: 'Café des Épices', city: 'Marrakech', country: 'Morocco', cat: Cat.restaurant, img: 'Moroccan_cuisine', rating: 4.5, reviews: 7400, blurb: 'A rooftop café over the spice souk.', price: '\$\$', halal: true, tags: ['Halal', 'Rooftop', 'Spice market']),
  Place(id: 'al_fassia_marrakech', name: 'Al Fassia', city: 'Marrakech', country: 'Morocco', cat: Cat.restaurant, img: 'Pastilla', rating: 4.6, reviews: 3200, blurb: 'A restaurant run by women, beloved for pastilla.', price: '\$\$', halal: true, tags: ['Halal', 'Pastilla', 'Women-run']),
  Place(id: 'al_romansiah_riyadh', name: 'Al Romansiah', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'Kabsa', rating: 4.6, reviews: 6500, blurb: 'A Saudi staple for kabsa and mandi.', price: '\$\$', halal: true, tags: ['Halal', 'Saudi', 'Local favourite']),
  Place(id: 'mama_noura_jeddah', name: 'Mama Noura', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'Shawarma', rating: 4.6, reviews: 7900, blurb: 'A legendary Saudi shawarma and falafel chain.', price: '\$', halal: true, tags: ['Halal', 'Shawarma', 'Local']),
  Place(id: 'park_hyatt_jeddah_jeddah', name: 'Park Hyatt Jeddah', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.stay, img: 'Jeddah_Corniche', rating: 4.7, reviews: 1900, blurb: 'A seafront stay by the Red Sea.', price: '\$\$\$\$', tags: ['Marina', 'Red Sea', 'Luxury']),
  Place(id: 'habitas_alula_alula', name: 'Habitas AlUla', city: 'AlUla', country: 'Saudi Arabia', cat: Cat.stay, img: 'AlUla', rating: 4.8, reviews: 820, blurb: 'Eco-luxury desert villas in an AlUla canyon.', price: '\$\$\$\$', tags: ['Desert', 'Eco', 'Stargazing']),
  Place(id: 'banyan_tree_alula_alula', name: 'Banyan Tree AlUla', city: 'AlUla', country: 'Saudi Arabia', cat: Cat.stay, img: 'AlUla', rating: 4.8, reviews: 760, blurb: 'Private villas in the Ashar Valley.', price: '\$\$\$\$', tags: ['Resort', 'Desert', 'Spa']),
  Place(id: 'masjid_al_haram_makkah', name: 'Masjid al-Haram', city: 'Makkah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Masjid_al-Haram', rating: 5.0, reviews: 99000, blurb: 'The holiest mosque in Islam and home to the Kaaba.', tags: ['Kaaba', 'Hajj', 'Umrah']),
  Place(id: 'makkah_royal_clock_tower_makkah', name: 'Makkah Royal Clock Tower', city: 'Makkah', country: 'Saudi Arabia', cat: Cat.stay, img: 'Abraj_Al_Bait', rating: 4.7, reviews: 6200, blurb: 'Hotels right beside the Haram.', price: '\$\$\$\$', tags: ['Clock tower', 'Haram view', 'Luxury']),
  Place(id: 'al_masjid_an_nabawi_madinah', name: 'Al-Masjid an-Nabawi', city: 'Madinah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Al-Masjid_an-Nabawi', rating: 5.0, reviews: 85000, blurb: 'The Prophet\'s Mosque and the green dome.', tags: ['Prophet\'s Mosque', 'Umbrellas', 'Green dome']),
  Place(id: 'lau_pa_sat_singapore', name: 'Lau Pa Sat', city: 'Singapore', country: 'Singapore', cat: Cat.restaurant, img: 'Lau_Pa_Sat', rating: 4.4, reviews: 9800, blurb: 'A Victorian hawker market; satay street opens at night.', price: '\$', tags: ['Hawker', 'Satay street', 'Night']),
  Place(id: 'nasi_kandar_line_clear_penang', name: 'Nasi Kandar Line Clear', city: 'Penang', country: 'Malaysia', cat: Cat.restaurant, img: 'Nasi_kandar', rating: 4.4, reviews: 9800, blurb: 'A hole-in-the-wall serving rice drenched in curries.', price: '\$', halal: true, tags: ['Halal', 'Nasi kandar', 'George Town']),
  Place(id: 'jalan_alor_kuala_lumpur', name: 'Jalan Alor', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.restaurant, img: 'Jalan_Alor', rating: 4.3, reviews: 8200, blurb: 'KL\'s street-food strip, mixed halal and non-halal stalls.', price: '\$\$', halal: true, tags: ['Night market', 'Street food', 'Bukit Bintang']),
  Place(id: 'jay_fai_bangkok', name: 'Jay Fai', city: 'Bangkok', country: 'Thailand', cat: Cat.restaurant, img: 'Raan_Jay_Fai', rating: 4.7, reviews: 4100, blurb: 'A Michelin-starred street kitchen famed for its crab omelette.', price: '\$\$\$', tags: ['Michelin', 'Crab omelette', 'Street food']),
  Place(id: 'mandarin_oriental_bangkok_bangkok', name: 'Mandarin Oriental Bangkok', city: 'Bangkok', country: 'Thailand', cat: Cat.stay, img: 'Mandarin_Oriental,_Bangkok', rating: 4.8, reviews: 3900, blurb: 'A riverside legend of Bangkok hospitality.', price: '\$\$\$\$', tags: ['Riverside', 'Historic', 'Spa']),
  Place(id: 'four_seasons_sayan_bali', name: 'Four Seasons Sayan', city: 'Bali', country: 'Indonesia', cat: Cat.stay, img: 'Ubud', rating: 4.8, reviews: 1400, blurb: 'A jungle retreat above the Ayung River.', price: '\$\$\$\$', tags: ['Jungle', 'Ubud', 'Spa']),
  Place(id: 'movenpick_resort_petra_petra', name: 'Mövenpick Resort Petra', city: 'Petra', country: 'Jordan', cat: Cat.stay, img: 'Wadi_Musa', rating: 4.6, reviews: 2100, blurb: 'A stay right next to Petra\'s entrance.', price: '\$\$\$', tags: ['Petra', 'Walk to gate', 'Views']),
  Place(id: 'gwangjang_market_seoul', name: 'Gwangjang Market', city: 'Seoul', country: 'South Korea', cat: Cat.restaurant, img: 'Gwangjang_Market', rating: 4.5, reviews: 9300, blurb: 'Mung-bean pancakes and kimbap in a century-old market.', price: '\$', tags: ['Market', 'Street food', 'Bindaetteok']),
  Place(id: 'mercado_de_coyoacan_mexico_city', name: 'Mercado de Coyoacán', city: 'Mexico City', country: 'Mexico', cat: Cat.restaurant, img: 'Coyoacán', rating: 4.5, reviews: 5100, blurb: 'Tostadas and tacos near the Frida Kahlo house.', price: '\$', tags: ['Market', 'Tostadas', 'Frida']),
  Place(id: 'mercado_de_surquillo_lima', name: 'Mercado de Surquillo', city: 'Lima', country: 'Peru', cat: Cat.restaurant, img: 'Ceviche', rating: 4.4, reviews: 2100, blurb: 'Fresh ceviche and Peruvian produce.', price: '\$', tags: ['Market', 'Ceviche', 'Local']),
  Place(id: 'foodhallen_amsterdam', name: 'Foodhallen', city: 'Amsterdam', country: 'Netherlands', cat: Cat.restaurant, img: 'Amsterdam', rating: 4.4, reviews: 7200, blurb: 'A food hall in a former tram depot.', price: '\$\$', tags: ['Food hall', 'Street food', 'Oud-West']),
  Place(id: 'sydney_fish_market_sydney', name: 'Sydney Fish Market', city: 'Sydney', country: 'Australia', cat: Cat.restaurant, img: 'Sydney_Fish_Market', rating: 4.4, reviews: 8400, blurb: 'Fresh oysters and prawns by the bay.', price: '\$\$', tags: ['Seafood', 'Market', 'Harbour']),
  Place(id: 'st_lawrence_market_toronto', name: 'St. Lawrence Market', city: 'Toronto', country: 'Canada', cat: Cat.restaurant, img: 'St._Lawrence_Market', rating: 4.6, reviews: 9200, blurb: 'A historic market and Toronto\'s best weekend breakfast.', price: '\$\$', tags: ['Market', 'Breakfast', 'Historic']),
  Place(id: 'biesmiellah_cape_town', name: 'Biesmiellah', city: 'Cape Town', country: 'South Africa', cat: Cat.restaurant, img: 'Bobotie', rating: 4.6, reviews: 1900, blurb: 'A Bo-Kaap restaurant serving Cape Malay curries.', price: '\$\$', halal: true, tags: ['Halal', 'Cape Malay', 'Bo-Kaap']),
];

const moreCities = <City>[
  City('Osaka', 'Japan', 'Osaka_Castle', 'Street food capital: neon canals, takoyaki stalls and a castle in the middle of it all.'),
  City('Hiroshima', 'Japan', 'Itsukushima_Shrine', 'A city of remembrance and calm, with the floating torii gate of Miyajima a ferry ride away.'),
  City('Florence', 'Italy', 'Florence_Cathedral', 'The cradle of the Renaissance: domes, galleries and the best views from across the Arno.'),
  City('Venice', 'Italy', 'Grand_Canal_(Venice)', 'Canals, palazzos and quiet back lanes once the day-trippers leave.'),
  City('Milan', 'Italy', 'Milan_Cathedral', 'Fashion, design and a cathedral you can climb for free views.'),
  City('Cappadocia', 'Turkey', 'Cappadocia', 'Fairy chimneys, cave hotels and balloons rising at sunrise.'),
  City('Antalya', 'Turkey', 'Kaleiçi', 'A Mediterranean old town with turquoise beaches below the Taurus mountains.'),
  City('Fes', 'Morocco', 'Fes_el_Bali', 'The world\'s largest car-free medina. Get lost on purpose.'),
  City('Chefchaouen', 'Morocco', 'Chefchaouen', 'The blue city of the Rif mountains, perfect for slow walks.'),
  City('Nice', 'France', 'Nice', 'Pastel old town, a pebble promenade and the best of the Riviera.'),
  City('Abu Dhabi', 'United Arab Emirates', 'Sheikh_Zayed_Grand_Mosque', 'A city of calm marble and sweeping coast, with a grand mosque at its heart.'),
  City('Cairo', 'Egypt', 'Cairo', 'Pyramids, bazaars and endless late-night cafés along the Nile.'),
  City('Luxor', 'Egypt', 'Luxor_Temple', 'The world\'s biggest open-air museum, on both banks of the Nile.'),
  City('Athens', 'Greece', 'Parthenon', 'A city of ancient ruins, rooftop views and neighbourhoods that never sleep.'),
  City('Barcelona', 'Spain', 'Sagrada_Família', 'Gaudí, beaches and late dinners: a city that rewards wandering.'),
  City('Madrid', 'Spain', 'Royal_Palace_of_Madrid', 'Grand boulevards, world-class museums and dinners that go on past midnight.'),
  City('Granada', 'Spain', 'Alhambra', 'Moorish palaces under the Sierra Nevada.'),
  City('Delhi', 'India', 'Red_Fort', 'Markets, Mughal monuments and street food that rewards the brave.'),
  City('Jaipur', 'India', 'Hawa_Mahal', 'The Pink City: palaces, forts and bazaars in sandstone.'),
  City('New York City', 'United States', 'Manhattan', 'The city that never sleeps: skyline, subways and slices at 2am.'),
  City('San Francisco', 'United States', 'Golden_Gate_Bridge', 'Fog, hills and cable cars on the edge of the Pacific.'),
  City('Los Angeles', 'United States', 'Hollywood_Sign', 'Beaches, canyons and taco trucks beneath endless sun.'),
  City('Singapore', 'Singapore', 'Gardens_by_the_Bay', 'A clean, green and delicious city-state where every food court is a feast.'),
  City('Amman', 'Jordan', 'Amman_Citadel', 'Hilltop ruins and Levantine hospitality.'),
  City('Petra', 'Jordan', 'Petra', 'The Rose City carved into red sandstone.'),
  City('Cusco', 'Peru', 'Cusco', 'The old Inca capital, a high-altitude base for the Sacred Valley.'),
  City('Siem Reap', 'Cambodia', 'Angkor_Wat', 'Gateway to the temples of Angkor.'),
  City('Beijing', 'China', 'Forbidden_City', 'Imperial palaces, hutong lanes and Peking duck.'),
  City('Shanghai', 'China', 'The_Bund', 'A futuristic skyline above a historic waterfront.'),
  City('Buenos Aires', 'Argentina', 'Buenos_Aires', 'Tango, steakhouses and wide boulevards in South America\'s Paris.'),
  City('Jeddah', 'Saudi Arabia', 'Jeddah', 'The Red Sea city: coral-stone houses, waterfront corniche and great seafood.'),
  City('Abha', 'Saudi Arabia', 'Abha', 'Cool mountain air, terraced villages and cloud-level views.'),
  City('London', 'United Kingdom', 'Tower_Bridge', 'Royal parks, world-class museums and curry houses on every corner.'),
  City('Edinburgh', 'United Kingdom', 'Edinburgh_Castle', 'A castle on a volcano and a medieval Old Town full of stories.'),
  City('Berlin', 'Germany', 'Brandenburg_Gate', 'History at every corner, with creative neighbourhoods and late nights.'),
  City('Munich', 'Germany', 'Marienplatz', 'Bavarian charm, grand squares and the Alps on the doorstep.'),
  City('Lucerne', 'Switzerland', 'Chapel_Bridge', 'Lakeside old town with mountain views in every direction.'),
  City('Vienna', 'Austria', 'Schönbrunn_Palace', 'Waltzes, coffee houses and imperial palaces.'),
  City('Amsterdam', 'Netherlands', 'Amsterdam', 'Canals, bikes and world-class museums.'),
  City('Prague', 'Czechia', 'Prague_Castle', 'A fairytale skyline of spires and bridges.'),
  City('Lisbon', 'Portugal', 'Belém_Tower', 'Hills, trams and pastéis de nata.'),
  City('Dubrovnik', 'Croatia', 'Dubrovnik', 'A walled Adriatic gem.'),
  City('Reykjavík', 'Iceland', 'Reykjavík', 'Colourful houses and gateway to glaciers, waterfalls and the aurora.'),
  City('Bergen', 'Norway', 'Bryggen', 'Fjords and colourful wharves.'),
  City('Moscow', 'Russia', 'Red_Square', 'Domes, metros and a city of grand scale.'),
  City('Budapest', 'Hungary', 'Hungarian_Parliament_Building', 'Two cities split by the Danube, famous for thermal baths and grand cafés.'),
  City('Bangkok', 'Thailand', 'Wat_Arun', 'Temples, street food and rooftop views in a never-sleeping capital.'),
  City('Phuket', 'Thailand', 'Phuket_Province', 'Beaches and islands on the Andaman Sea.'),
  City('Kuala Lumpur', 'Malaysia', 'Petronas_Towers', 'Twin towers, hawker streets and a multicultural food scene.'),
  City('Bali', 'Indonesia', 'Bali', 'Temples, rice terraces and surf beaches.'),
  City('Hanoi', 'Vietnam', 'Hoan_Kiem_Lake', 'Old quarter lanes, egg coffee and motorbikes.'),
  City('Seoul', 'South Korea', 'Gyeongbokgung', 'K-culture, palaces and street food.'),
  City('Malé', 'Maldives', 'Malé', 'Overwater villas and turquoise lagoons.'),
  City('Kandy', 'Sri Lanka', 'Temple_of_the_Tooth', 'Hill country, tea and temples.'),
  City('Tbilisi', 'Georgia', 'Tbilisi', 'Sulfur baths, balconies and mountain valleys.'),
  City('Baku', 'Azerbaijan', 'Baku', 'Flame Towers, old walls and Caspian breezes.'),
  City('Sarajevo', 'Bosnia and Herzegovina', 'Baščaršija', 'Ottoman bazaars and Balkan history.'),
  City('Tirana', 'Albania', 'Tirana', 'Colourful capital and Adriatic coast.'),
  City('Samarkand', 'Uzbekistan', 'Registan', 'Silk Road domes and blue tilework.'),
  City('Muscat', 'Oman', 'Sultan_Qaboos_Grand_Mosque', 'Calm, welcoming and full of wadis and forts.'),
  City('Doha', 'Qatar', 'Doha', 'Skyline, souks and the Corniche.'),
  City('Manama', 'Bahrain', 'Bahrain_Fort', 'A small island with deep heritage.'),
  City('Kuwait City', 'Kuwait', 'Kuwait_Towers', 'Gulf capital of markets and sea views.'),
  City('Beirut', 'Lebanon', 'Beirut', 'Mezze, mountains and a Mediterranean waterfront.'),
  City('Tunis', 'Tunisia', 'Medina_of_Tunis', 'Whitewashed Mediterranean towns and Roman ruins.'),
  City('Cape Town', 'South Africa', 'Table_Mountain', 'Mountains, beaches and ocean in one city.'),
  City('Nairobi', 'Kenya', 'Nairobi', 'Safari gateway.'),
  City('Zanzibar', 'Tanzania', 'Stone_Town', 'Spice islands and the Serengeti.'),
  City('Mexico City', 'Mexico', 'Mexico_City', 'Tacos, murals and ancient pyramids.'),
  City('Rio de Janeiro', 'Brazil', 'Christ_the_Redeemer_(statue)', 'Beaches, mountains and samba.'),
  City('Vancouver', 'Canada', 'Vancouver', 'Ocean, mountains and a food-loving city.'),
  City('Sydney', 'Australia', 'Sydney_Opera_House', 'Harbour, beaches and the outback.'),
  City('Queenstown', 'New Zealand', 'Queenstown,_New_Zealand', 'Adventure capital in the Southern Alps.'),
  City('Kathmandu', 'Nepal', 'Boudhanath', 'Temples, trekking and Himalayan views.'),
  City('Palawan', 'Philippines', 'El_Nido,_Palawan', 'Island hopping and turquoise lagoons.'),
  City('Almaty', 'Kazakhstan', 'Almaty', 'Mountains and Silk Road cities.'),
  City('Lahore', 'Pakistan', 'Badshahi_Mosque', 'Mughal mosques and Himalayan valleys.'),
  City('Dublin', 'Ireland', 'Dublin', 'Castles, cliffs and green hills.'),
  City('Stockholm', 'Sweden', 'Gamla_stan', 'Islands, design and fika.'),
  City('Kraków', 'Poland', 'Kraków', 'Medieval squares and moving history.'),
  City('Algiers', 'Algeria', 'Casbah_of_Algiers', 'Mediterranean coast and the Sahara.'),
];

// WORLD DATA — wider coverage: hidden gems, stays and restaurants for every region
const worldPlaces = <Place>[
  Place(id: 'todai_ji_nara', name: 'Tōdai-ji', city: 'Nara', country: 'Japan', cat: Cat.historical, img: 'Tōdai-ji', rating: 4.8, reviews: 14200, blurb: 'A wooden hall of record size sheltering a 15-metre bronze Buddha. Squeeze through the pillar hole for luck.', tags: ['Great Buddha', 'UNESCO', 'Temple']),
  Place(id: 'nara_park_nara', name: 'Nara Park', city: 'Nara', country: 'Japan', cat: Cat.attraction, img: 'Nara_Park', rating: 4.7, reviews: 16800, blurb: 'Over a thousand bowing deer roam between temples and lawns. Buy the rice crackers and watch them bow back.', tags: ['Deer', 'Park', 'Free']),
  Place(id: 'kenroku_en_kanazawa', name: 'Kenroku-en', city: 'Kanazawa', country: 'Japan', cat: Cat.attraction, img: 'Kenroku-en', rating: 4.7, reviews: 7600, blurb: 'One of Japan\'s three great gardens, beautiful in every season and magical under winter snow ropes.', tags: ['Garden', 'Seasons', 'Teahouse']),
  Place(id: 'higashi_chaya_district_kanazawa', name: 'Higashi Chaya District', city: 'Kanazawa', country: 'Japan', cat: Cat.gem, img: 'Kanazawa', rating: 4.6, reviews: 3900, blurb: 'Wooden teahouses where geisha still perform. Try the gold-leaf ice cream.', tags: ['Geisha', 'Gold leaf', 'Old town']),
  Place(id: 'shirakawa_go_shirakawa_go', name: 'Shirakawa-go', city: 'Shirakawa-go', country: 'Japan', cat: Cat.gem, img: 'Shirakawa-gō', rating: 4.7, reviews: 6200, blurb: 'Steep thatched farmhouses in a mountain valley. Stay overnight for the quiet after the day buses leave.', tags: ['UNESCO', 'Village', 'Snow']),
  Place(id: 'tsumago_juku_kiso_valley', name: 'Tsumago-juku', city: 'Kiso Valley', country: 'Japan', cat: Cat.gem, img: 'Tsumago-juku', rating: 4.7, reviews: 2400, blurb: 'A perfectly preserved post town on the old Nakasendo road. Walk the 8 km trail to Magome.', tags: ['Edo trail', 'Hike', 'Village']),
  Place(id: 'naoshima_naoshima', name: 'Naoshima', city: 'Naoshima', country: 'Japan', cat: Cat.gem, img: 'Naoshima', rating: 4.6, reviews: 3100, blurb: 'An island of museums by Tadao Ando and Yayoi Kusama\'s famous yellow pumpkin on the pier.', tags: ['Art island', 'Kusama', 'Ferry']),
  Place(id: 'lake_ashi_hakone', name: 'Lake Ashi', city: 'Hakone', country: 'Japan', cat: Cat.attraction, img: 'Lake_Ashi', rating: 4.5, reviews: 5800, blurb: 'Cruise past the red torii of Hakone Shrine with Mount Fuji rising on clear mornings.', tags: ['Fuji views', 'Boat', 'Onsen']),
  Place(id: 'gora_kadan_hakone', name: 'Gora Kadan', city: 'Hakone', country: 'Japan', cat: Cat.stay, img: 'Hakone', rating: 4.8, reviews: 640, blurb: 'A former imperial summer villa turned ryokan, with private hot-spring baths and kaiseki dinners.', price: '\$\$\$\$', tags: ['Ryokan', 'Onsen', 'Kaiseki']),
  Place(id: 'himeji_castle_himeji', name: 'Himeji Castle', city: 'Himeji', country: 'Japan', cat: Cat.historical, img: 'Himeji_Castle', rating: 4.8, reviews: 12500, blurb: 'The White Heron castle, Japan\'s finest original feudal fortress. An easy day trip from Osaka.', tags: ['UNESCO', 'Castle', 'White Heron']),
  Place(id: 'hiroshima_peace_memorial_hiroshima', name: 'Hiroshima Peace Memorial', city: 'Hiroshima', country: 'Japan', cat: Cat.historical, img: 'Hiroshima_Peace_Memorial', rating: 4.8, reviews: 13100, blurb: 'The A-Bomb Dome and peace park. A quiet, moving place that every visitor should see.', tags: ['UNESCO', 'Memorial', 'Museum']),
  Place(id: 'kiyomizu_dera_kyoto', name: 'Kiyomizu-dera', city: 'Kyoto', country: 'Japan', cat: Cat.historical, img: 'Kiyomizu-dera', rating: 4.8, reviews: 17600, blurb: 'A wooden temple stage hanging over the hillside. Go at dawn or during the evening illuminations.', tags: ['UNESCO', 'Wooden stage', 'Views']),
  Place(id: 'philosopher_s_path_kyoto', name: 'Philosopher\'s Path', city: 'Kyoto', country: 'Japan', cat: Cat.gem, img: 'Philosopher\'s_Walk', rating: 4.6, reviews: 6900, blurb: 'A stone path along a cherry-lined canal linking quiet temples. Perfect in spring and autumn.', tags: ['Canal', 'Cherry blossom', 'Walk']),
  Place(id: 'tsukiji_outer_market_tokyo', name: 'Tsukiji Outer Market', city: 'Tokyo', country: 'Japan', cat: Cat.restaurant, img: 'Tsukiji_fish_market', rating: 4.6, reviews: 14800, blurb: 'Tamagoyaki, fresh sushi and grilled scallops from the stalls that stayed after the fish market moved.', price: '\$\$', tags: ['Seafood', 'Breakfast', 'Market']),
  Place(id: 'omoide_yokocho_tokyo', name: 'Omoide Yokocho', city: 'Tokyo', country: 'Japan', cat: Cat.gem, img: 'Shinjuku', rating: 4.5, reviews: 7200, blurb: 'Smoky lantern-lit alleys beside Shinjuku station with tiny counters seating six.', price: '\$', tags: ['Alleys', 'Yakitori', 'Night']),
  Place(id: 'meiji_jingu_tokyo', name: 'Meiji Jingu', city: 'Tokyo', country: 'Japan', cat: Cat.historical, img: 'Meiji_Shrine', rating: 4.7, reviews: 15400, blurb: 'A shrine hidden in a 70-hectare forest right next to Harajuku.', tags: ['Shrine', 'Forest', 'Free']),
  Place(id: 'aman_tokyo_tokyo', name: 'Aman Tokyo', city: 'Tokyo', country: 'Japan', cat: Cat.stay, img: 'Otemachi', rating: 4.8, reviews: 980, blurb: 'Calm, stone-and-washi rooms high above Otemachi with views to Mount Fuji.', price: '\$\$\$\$', tags: ['Skyline', 'Spa', 'Minimal']),
  Place(id: 'otaru_canal_otaru', name: 'Otaru Canal', city: 'Otaru', country: 'Japan', cat: Cat.gem, img: 'Otaru', rating: 4.5, reviews: 4100, blurb: 'Old stone warehouses along a gas-lit canal in Hokkaido, beautiful in winter snow.', tags: ['Canal', 'Glass', 'Snow']),
  Place(id: 'pantheon_rome', name: 'Pantheon', city: 'Rome', country: 'Italy', cat: Cat.historical, img: 'Pantheon,_Rome', rating: 4.8, reviews: 29800, blurb: 'A 2,000-year-old temple with an open oculus that still lets the rain fall inside.', tags: ['Ancient Rome', 'Dome', 'Iconic']),
  Place(id: 'trastevere_rome', name: 'Trastevere', city: 'Rome', country: 'Italy', cat: Cat.gem, img: 'Trastevere', rating: 4.6, reviews: 10400, blurb: 'Ivy-covered lanes across the Tiber. Come for dinner and stay for the evening stroll.', tags: ['Cobblestones', 'Trattorias', 'Evenings']),
  Place(id: 'da_enzo_al_29_rome', name: 'Da Enzo al 29', city: 'Rome', country: 'Italy', cat: Cat.restaurant, img: 'Cacio_e_pepe', rating: 4.6, reviews: 5200, blurb: 'A tiny Trastevere trattoria serving textbook Roman classics. Queue before opening.', price: '\$\$', tags: ['Roman', 'Cacio e pepe', 'Trastevere']),
  Place(id: 'pompeii_naples', name: 'Pompeii', city: 'Naples', country: 'Italy', cat: Cat.historical, img: 'Pompeii', rating: 4.8, reviews: 21500, blurb: 'A Roman city frozen by Vesuvius in 79 AD. Wear good shoes and give it a full day.', price: '\$', tags: ['UNESCO', 'Ruins', 'Day trip']),
  Place(id: 'sassi_di_matera_matera', name: 'Sassi di Matera', city: 'Matera', country: 'Italy', cat: Cat.gem, img: 'Sassi_di_Matera', rating: 4.8, reviews: 6800, blurb: 'Ancient cave dwellings carved into a ravine. Watch the town light up from the opposite rim.', tags: ['Cave city', 'UNESCO', 'Sunset']),
  Place(id: 'civita_di_bagnoregio_bagnoregio', name: 'Civita di Bagnoregio', city: 'Bagnoregio', country: 'Italy', cat: Cat.gem, img: 'Civita_di_Bagnoregio', rating: 4.7, reviews: 4200, blurb: 'The dying town on a crumbling hilltop, reached only by a long footbridge.', price: '\$', tags: ['Hilltop', 'Village', 'Bridge']),
  Place(id: 'tre_cime_di_lavaredo_dolomites', name: 'Tre Cime di Lavaredo', city: 'Dolomites', country: 'Italy', cat: Cat.attraction, img: 'Tre_Cime_di_Lavaredo', rating: 4.9, reviews: 5600, blurb: 'Three iconic rock towers and one of the Alps\' best loop hikes. Start early in summer.', tags: ['Hike', 'Dolomites', 'Mountains']),
  Place(id: 'rialto_bridge_venice', name: 'Rialto Bridge', city: 'Venice', country: 'Italy', cat: Cat.historical, img: 'Rialto_Bridge', rating: 4.6, reviews: 15300, blurb: 'The oldest bridge over the Grand Canal, beside a morning fish market.', tags: ['Grand Canal', 'Iconic', 'Market']),
  Place(id: 'belmond_hotel_cipriani_venice', name: 'Belmond Hotel Cipriani', city: 'Venice', country: 'Italy', cat: Cat.stay, img: 'Giudecca', rating: 4.8, reviews: 1100, blurb: 'A quiet island hideaway on Giudecca with Venice\'s only Olympic-size pool.', price: '\$\$\$\$', tags: ['Pool', 'Lagoon', 'Luxury']),
  Place(id: 'bellagio_lake_como', name: 'Bellagio', city: 'Lake Como', country: 'Italy', cat: Cat.attraction, img: 'Bellagio,_Lombardy', rating: 4.7, reviews: 7400, blurb: 'The pearl of Lake Como: stepped lanes, villas and ferries to every shore.', tags: ['Lake', 'Ferries', 'Gardens']),
  Place(id: 'villa_d_este_lake_como', name: 'Villa d\'Este', city: 'Lake Como', country: 'Italy', cat: Cat.stay, img: 'Villa_d\'Este_(Cernobbio)', rating: 4.8, reviews: 1300, blurb: 'A 16th-century villa hotel with a floating pool on the lake.', price: '\$\$\$\$', tags: ['Lakefront', 'Historic', 'Gardens']),
  Place(id: 'leaning_tower_of_pisa_pisa', name: 'Leaning Tower of Pisa', city: 'Pisa', country: 'Italy', cat: Cat.historical, img: 'Leaning_Tower_of_Pisa', rating: 4.6, reviews: 26100, blurb: 'Climb the 294 steps of the world\'s most famous tilt.', price: '\$', tags: ['Iconic', 'Climb', 'Piazza']),
  Place(id: 'valley_of_the_temples_agrigento', name: 'Valley of the Temples', city: 'Agrigento', country: 'Italy', cat: Cat.historical, img: 'Valle_dei_Templi', rating: 4.8, reviews: 7300, blurb: 'Some of the best-preserved Greek temples anywhere, glowing gold at sunset.', price: '\$', tags: ['Greek temples', 'Sicily', 'Sunset']),
  Place(id: 'st_peter_s_basilica_vatican_city', name: 'St. Peter\'s Basilica', city: 'Vatican City', country: 'Vatican City', cat: Cat.historical, img: 'St._Peter\'s_Basilica', rating: 4.9, reviews: 31000, blurb: 'The largest church in the world. Climb the dome for a view over Rome.', tags: ['Dome', 'Michelangelo', 'Free']),
  Place(id: 'vatican_museums_vatican_city', name: 'Vatican Museums', city: 'Vatican City', country: 'Vatican City', cat: Cat.attraction, img: 'Vatican_Museums', rating: 4.7, reviews: 27400, blurb: 'Endless galleries ending in the Sistine Chapel. Book the first slot of the day.', price: '\$\$', tags: ['Sistine Chapel', 'Art', 'Book ahead']),
  Place(id: 'casa_batllo_barcelona', name: 'Casa Batlló', city: 'Barcelona', country: 'Spain', cat: Cat.historical, img: 'Casa_Batlló', rating: 4.7, reviews: 16300, blurb: 'Gaudí\'s dragon-backed house on Passeig de Gràcia. The evening rooftop visit is special.', price: '\$\$', tags: ['Gaudí', 'Modernisme', 'Night visit']),
  Place(id: 'mosquecathedral_of_cordoba_cordoba', name: 'Mosque–Cathedral of Córdoba', city: 'Córdoba', country: 'Spain', cat: Cat.historical, img: 'Mosque–Cathedral_of_Córdoba', rating: 4.9, reviews: 19200, blurb: 'A forest of red-and-white arches from Al-Andalus. Go at opening for silence.', price: '\$', tags: ['UNESCO', 'Arches', 'Islamic heritage']),
  Place(id: 'plaza_de_espana_seville', name: 'Plaza de España', city: 'Seville', country: 'Spain', cat: Cat.attraction, img: 'Plaza_de_España_(Seville)', rating: 4.8, reviews: 22400, blurb: 'A sweeping semicircle of painted tiles and bridges. Rent a rowing boat on the canal.', tags: ['Tiles', 'Canal', 'Free']),
  Place(id: 'puente_nuevo_ronda', name: 'Puente Nuevo', city: 'Ronda', country: 'Spain', cat: Cat.attraction, img: 'Puente_Nuevo', rating: 4.8, reviews: 9800, blurb: 'An 18th-century bridge spanning a 120-metre gorge in a white Andalusian town.', tags: ['Gorge', 'Bridge', 'Views']),
  Place(id: 'guggenheim_museum_bilbao_bilbao', name: 'Guggenheim Museum Bilbao', city: 'Bilbao', country: 'Spain', cat: Cat.attraction, img: 'Guggenheim_Museum_Bilbao', rating: 4.6, reviews: 12200, blurb: 'Frank Gehry\'s titanium ship that changed a whole city.', price: '\$\$', tags: ['Architecture', 'Art', 'Gehry']),
  Place(id: 'la_concha_beach_san_sebastian', name: 'La Concha Beach', city: 'San Sebastián', country: 'Spain', cat: Cat.attraction, img: 'La_Concha_Bay', rating: 4.8, reviews: 8600, blurb: 'A perfect shell-shaped bay with a promenade made for evening walks.', tags: ['Beach', 'Bay', 'Promenade']),
  Place(id: 'hotel_alfonso_xiii_seville', name: 'Hotel Alfonso XIII', city: 'Seville', country: 'Spain', cat: Cat.stay, img: 'Hotel_Alfonso_XIII', rating: 4.7, reviews: 2100, blurb: 'A Moorish-revival palace hotel built for the 1929 Ibero-American Exposition.', price: '\$\$\$\$', tags: ['Mudéjar', 'Palace', 'Central']),
  Place(id: 'setenil_de_las_bodegas_setenil', name: 'Setenil de las Bodegas', city: 'Setenil', country: 'Spain', cat: Cat.gem, img: 'Setenil_de_las_Bodegas', rating: 4.6, reviews: 2900, blurb: 'A white village tucked under giant rock overhangs. Lunch in the shade of the cliff.', tags: ['Rock houses', 'White village', 'Road trip']),
  Place(id: 'mont_saint_michel_normandy', name: 'Mont-Saint-Michel', city: 'Normandy', country: 'France', cat: Cat.historical, img: 'Mont-Saint-Michel', rating: 4.8, reviews: 21300, blurb: 'An abbey island cut off by the tides. Stay until the day crowds leave.', price: '\$', tags: ['UNESCO', 'Abbey', 'Tides']),
  Place(id: 'palace_of_versailles_versailles', name: 'Palace of Versailles', city: 'Versailles', country: 'France', cat: Cat.historical, img: 'Palace_of_Versailles', rating: 4.7, reviews: 30500, blurb: 'The Hall of Mirrors and endless gardens. Rent a bike to reach the Trianons.', price: '\$\$', tags: ['Hall of Mirrors', 'Gardens', 'Royal']),
  Place(id: 'montmartre_paris', name: 'Montmartre', city: 'Paris', country: 'France', cat: Cat.gem, img: 'Montmartre', rating: 4.6, reviews: 18800, blurb: 'Steep lanes, painters and the white domes of Sacré-Cœur at the top.', tags: ['Sacré-Cœur', 'Artists', 'Views']),
  Place(id: 'sainte_chapelle_paris', name: 'Sainte-Chapelle', city: 'Paris', country: 'France', cat: Cat.historical, img: 'Sainte-Chapelle', rating: 4.8, reviews: 14100, blurb: 'Fifteen-metre walls of stained glass. Visit on a bright afternoon.', price: '\$', tags: ['Stained glass', 'Gothic', 'Sunny days']),
  Place(id: 'musee_d_orsay_paris', name: 'Musée d\'Orsay', city: 'Paris', country: 'France', cat: Cat.attraction, img: 'Gare_d\'Orsay', rating: 4.8, reviews: 19400, blurb: 'Impressionist masterpieces in a Beaux-Arts railway station.', price: '\$\$', tags: ['Impressionists', 'Clock', 'Art']),
  Place(id: 'bouillon_chartier_paris', name: 'Bouillon Chartier', city: 'Paris', country: 'France', cat: Cat.restaurant, img: 'Bouillon_Chartier', rating: 4.3, reviews: 12800, blurb: 'A belle-époque dining hall serving French classics at old-fashioned prices.', price: '\$', tags: ['Since 1896', 'Classic', 'Affordable']),
  Place(id: 'gordes_provence', name: 'Gordes', city: 'Provence', country: 'France', cat: Cat.gem, img: 'Gordes', rating: 4.7, reviews: 5100, blurb: 'A stone village spilling down a hill above the Luberon lavender fields.', tags: ['Hilltop', 'Lavender', 'Villages']),
  Place(id: 'colmar_alsace', name: 'Colmar', city: 'Alsace', country: 'France', cat: Cat.gem, img: 'Colmar', rating: 4.7, reviews: 7900, blurb: 'Pastel half-timbered houses along Little Venice\'s canals.', tags: ['Half-timbered', 'Canals', 'Christmas']),
  Place(id: 'annecy_annecy', name: 'Annecy', city: 'Annecy', country: 'France', cat: Cat.gem, img: 'Annecy', rating: 4.8, reviews: 8400, blurb: 'Canals, flowers and one of Europe\'s cleanest lakes under the Alps.', tags: ['Lake', 'Alps', 'Old town']),
  Place(id: 'eze_nice', name: 'Èze', city: 'Nice', country: 'France', cat: Cat.gem, img: 'Èze', rating: 4.7, reviews: 5700, blurb: 'An eagle\'s-nest village above the Riviera with an exotic garden at the summit.', tags: ['Hilltop', 'Riviera', 'Gardens']),
  Place(id: 'aiguille_du_midi_chamonix', name: 'Aiguille du Midi', city: 'Chamonix', country: 'France', cat: Cat.attraction, img: 'Aiguille_du_Midi', rating: 4.8, reviews: 8900, blurb: 'A cable car to 3,842 m and a glass box over the void facing Mont Blanc.', price: '\$\$\$', tags: ['Mont Blanc', 'Cable car', 'Glass box']),
  Place(id: 'hotel_negresco_nice', name: 'Hôtel Negresco', city: 'Nice', country: 'France', cat: Cat.stay, img: 'Hotel_Negresco', rating: 4.6, reviews: 2600, blurb: 'The pink-domed palace on the Promenade des Anglais, filled with art.', price: '\$\$\$\$', tags: ['Belle Époque', 'Seafront', 'Art']),
  Place(id: 'les_halles_paul_bocuse_lyon', name: 'Les Halles Paul Bocuse', city: 'Lyon', country: 'France', cat: Cat.restaurant, img: 'Lyon', rating: 4.6, reviews: 7300, blurb: 'Lyon\'s gourmet food hall. Graze on oysters, cheese and quenelles.', price: '\$\$', tags: ['Food hall', 'Lyonnaise', 'Oysters']),
  Place(id: 'pamukkale_pamukkale', name: 'Pamukkale', city: 'Pamukkale', country: 'Turkey', cat: Cat.attraction, img: 'Pamukkale', rating: 4.7, reviews: 17400, blurb: 'White travertine terraces and warm pools above the ruins of Hierapolis.', price: '\$', tags: ['Travertines', 'UNESCO', 'Hierapolis']),
  Place(id: 'ephesus_selcuk', name: 'Ephesus', city: 'Selçuk', country: 'Turkey', cat: Cat.historical, img: 'Ephesus', rating: 4.8, reviews: 18900, blurb: 'The Library of Celsus and a marble street once walked by a quarter million people.', price: '\$\$', tags: ['Ancient city', 'Library', 'UNESCO']),
  Place(id: 'topkap_palace_istanbul', name: 'Topkapı Palace', city: 'Istanbul', country: 'Turkey', cat: Cat.historical, img: 'Topkapı_Palace', rating: 4.7, reviews: 23500, blurb: 'The Ottoman sultans\' palace with sacred relics, the harem and Bosphorus terraces.', price: '\$\$', tags: ['Ottoman', 'Harem', 'Bosphorus']),
  Place(id: 'basilica_cistern_istanbul', name: 'Basilica Cistern', city: 'Istanbul', country: 'Turkey', cat: Cat.historical, img: 'Basilica_Cistern', rating: 4.7, reviews: 21700, blurb: 'A forest of 336 columns underground, lit in shifting colours.', price: '\$\$', tags: ['Underground', 'Medusa', 'Byzantine']),
  Place(id: 'suleymaniye_mosque_istanbul', name: 'Süleymaniye Mosque', city: 'Istanbul', country: 'Turkey', cat: Cat.historical, img: 'Süleymaniye_Mosque', rating: 4.9, reviews: 14100, blurb: 'Mimar Sinan\'s masterpiece, with a terrace overlooking the Golden Horn.', tags: ['Sinan', 'Mosque', 'Views']),
  Place(id: 'hamdi_restaurant_istanbul', name: 'Hamdi Restaurant', city: 'Istanbul', country: 'Turkey', cat: Cat.restaurant, img: 'Kebab', rating: 4.5, reviews: 9300, blurb: 'Pistachio kebab and lahmacun on a rooftop over Eminönü.', price: '\$\$', halal: true, tags: ['Halal', 'Kebab', 'Golden Horn views']),
  Place(id: 'kebapc_iskender_bursa', name: 'Kebapçı İskender', city: 'Bursa', country: 'Turkey', cat: Cat.restaurant, img: 'İskender_kebap', rating: 4.6, reviews: 5400, blurb: 'The family that invented İskender kebab still serves it in the city that made it.', price: '\$\$', halal: true, tags: ['Halal', 'Since 1867', 'Original']),
  Place(id: 'kas_kas', name: 'Kaş', city: 'Kaş', country: 'Turkey', cat: Cat.gem, img: 'Kaş', rating: 4.7, reviews: 3800, blurb: 'A whitewashed harbour town on the Turquoise Coast, base for kayaking over sunken ruins.', tags: ['Coast', 'Diving', 'Lycian Way']),
  Place(id: 'butterfly_valley_fethiye', name: 'Butterfly Valley', city: 'Fethiye', country: 'Turkey', cat: Cat.gem, img: 'Butterfly_Valley,_Fethiye', rating: 4.6, reviews: 2600, blurb: 'A cliff-walled beach reached only by boat. Bring a day\'s worth of everything.', tags: ['Beach', 'Boat', 'Cliffs']),
  Place(id: 'argos_in_cappadocia_cappadocia', name: 'Argos in Cappadocia', city: 'Cappadocia', country: 'Turkey', cat: Cat.stay, img: 'Uçhisar', rating: 4.8, reviews: 1200, blurb: 'Restored cave mansions and a former monastery facing Pigeon Valley.', price: '\$\$\$\$', tags: ['Cave hotel', 'Monastery', 'Valley view']),
  Place(id: 'qasr_al_watan_abu_dhabi', name: 'Qasr Al Watan', city: 'Abu Dhabi', country: 'United Arab Emirates', cat: Cat.historical, img: 'Qasr_Al_Watan', rating: 4.7, reviews: 6700, blurb: 'A working presidential palace with a grand dome and an evening light show.', price: '\$\$', tags: ['Palace', 'Library', 'Light show']),
  Place(id: 'emirates_palace_abu_dhabi', name: 'Emirates Palace', city: 'Abu Dhabi', country: 'United Arab Emirates', cat: Cat.stay, img: 'Emirates_Palace', rating: 4.8, reviews: 5200, blurb: 'A palace hotel on its own beach, famous for its gold-flake cappuccino.', price: '\$\$\$\$', tags: ['Palace', 'Beach', 'Gold']),
  Place(id: 'museum_of_the_future_dubai', name: 'Museum of the Future', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Museum_of_the_Future', rating: 4.6, reviews: 9800, blurb: 'A silver torus wrapped in Arabic calligraphy. Inside, a journey to 2071.', price: '\$\$', tags: ['Architecture', 'Futuristic', 'Book ahead']),
  Place(id: 'hatta_hatta', name: 'Hatta', city: 'Hatta', country: 'United Arab Emirates', cat: Cat.gem, img: 'Hatta_Dam', rating: 4.6, reviews: 3100, blurb: 'A mountain enclave with a turquoise dam, kayaks and a heritage village.', tags: ['Mountains', 'Kayaking', 'Heritage']),
  Place(id: 'jebel_jais_ras_al_khaimah', name: 'Jebel Jais', city: 'Ras Al Khaimah', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Jebel_Jais', rating: 4.7, reviews: 4600, blurb: 'The UAE\'s highest peak and the world\'s longest zipline.', price: '\$\$', tags: ['Zipline', 'Mountains', 'Cool air']),
  Place(id: 'ravi_restaurant_dubai', name: 'Ravi Restaurant', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.restaurant, img: 'Biryani', rating: 4.5, reviews: 7900, blurb: 'A legendary Satwa canteen for Pakistani curries and biryani at midnight.', price: '\$', halal: true, tags: ['Halal', 'Pakistani', 'Since 1978']),
  Place(id: 'al_seef_dubai', name: 'Al Seef', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.gem, img: 'Dubai_Creek', rating: 4.5, reviews: 4200, blurb: 'A creekside promenade of wind-towers and cafés. Cross to the souks by abra for one dirham.', tags: ['Creek', 'Abra', 'Heritage']),
  Place(id: 'elephant_rock_alula', name: 'Elephant Rock', city: 'AlUla', country: 'Saudi Arabia', cat: Cat.gem, img: 'Elephant_Rock_(Saudi_Arabia)', rating: 4.8, reviews: 4900, blurb: 'A 52-metre sandstone elephant in the desert. Sit in the sunken lounges as the stars come out.', tags: ['Rock formation', 'Sunset', 'Desert']),
  Place(id: 'maraya_alula', name: 'Maraya', city: 'AlUla', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Maraya_(building)', rating: 4.7, reviews: 3800, blurb: 'The world\'s largest mirrored building, reflecting the canyon around it.', price: '\$\$', tags: ['Mirrored', 'Architecture', 'Concerts']),
  Place(id: 'national_museum_riyadh', name: 'National Museum', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.historical, img: 'National_Museum_of_Saudi_Arabia', rating: 4.7, reviews: 4300, blurb: 'From prehistoric Arabia to the unification of the Kingdom, beautifully told.', price: '\$', tags: ['Museum', 'History', 'Arabia']),
  Place(id: 'al_ahsa_oasis_al_ahsa', name: 'Al-Ahsa Oasis', city: 'Al-Ahsa', country: 'Saudi Arabia', cat: Cat.historical, img: 'Hofuf', rating: 4.7, reviews: 3100, blurb: 'One of the world\'s largest oases, with over two million date palms.', tags: ['UNESCO', 'Palm groves', 'Oasis']),
  Place(id: 'jabal_al_qarah_al_ahsa', name: 'Jabal Al Qarah', city: 'Al-Ahsa', country: 'Saudi Arabia', cat: Cat.gem, img: 'Hofuf', rating: 4.7, reviews: 2400, blurb: 'Cool, narrow sandstone caves that stay pleasant even in summer.', price: '\$', tags: ['Caves', 'Cool', 'Canyon']),
  Place(id: 'farasan_islands_jazan', name: 'Farasan Islands', city: 'Jazan', country: 'Saudi Arabia', cat: Cat.gem, img: 'Farasan_Islands', rating: 4.6, reviews: 1400, blurb: 'Quiet coral islands in the Red Sea, home to gazelles and empty beaches.', tags: ['Islands', 'Red Sea', 'Snorkelling']),
  Place(id: 'taif_rose_farms_taif', name: 'Taif Rose Farms', city: 'Taif', country: 'Saudi Arabia', cat: Cat.gem, img: 'Taif', rating: 4.6, reviews: 2700, blurb: 'Mountain farms that distil Taif rose oil every April. Cool air and sweet scent.', tags: ['Roses', 'Mountains', 'Spring']),
  Place(id: 'shawarmer_riyadh', name: 'Shawarmer', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'Shawarma', rating: 4.4, reviews: 6100, blurb: 'A Saudi shawarma chain loved for its saj wraps and garlic sauce.', price: '\$', halal: true, tags: ['Halal', 'Shawarma', 'Local favourite']),
  Place(id: 'six_senses_southern_dunes_red_sea', name: 'Six Senses Southern Dunes', city: 'Red Sea', country: 'Saudi Arabia', cat: Cat.stay, img: 'Red_Sea_Project', rating: 4.8, reviews: 640, blurb: 'A low desert resort inspired by Hejazi architecture, near the Red Sea coast.', price: '\$\$\$\$', tags: ['Desert', 'Red Sea', 'Wellness']),
  Place(id: 'bab_samhan_riyadh', name: 'Bab Samhan', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.stay, img: 'Diriyah', rating: 4.8, reviews: 820, blurb: 'A Najdi-style hotel in Diriyah overlooking the mud-brick UNESCO site of At-Turaif.', price: '\$\$\$\$', tags: ['Diriyah', 'Najdi', 'Heritage']),
  Place(id: 'abu_simbel_aswan', name: 'Abu Simbel', city: 'Aswan', country: 'Egypt', cat: Cat.historical, img: 'Abu_Simbel', rating: 4.9, reviews: 13800, blurb: 'Four colossal statues of Ramesses II, moved block by block to save them from Lake Nasser.', price: '\$\$', tags: ['UNESCO', 'Ramesses II', 'Sunrise']),
  Place(id: 'philae_temple_aswan', name: 'Philae Temple', city: 'Aswan', country: 'Egypt', cat: Cat.historical, img: 'Philae', rating: 4.8, reviews: 7900, blurb: 'A temple of Isis on an island, reached by small boat.', price: '\$', tags: ['Island temple', 'Isis', 'Boat']),
  Place(id: 'siwa_oasis_siwa', name: 'Siwa Oasis', city: 'Siwa', country: 'Egypt', cat: Cat.gem, img: 'Siwa_Oasis', rating: 4.7, reviews: 2900, blurb: 'Salt lakes, date palms and a mud-brick fortress near the Libyan border.', tags: ['Oasis', 'Salt lakes', 'Desert']),
  Place(id: 'white_desert_farafra', name: 'White Desert', city: 'Farafra', country: 'Egypt', cat: Cat.gem, img: 'White_Desert_National_Park', rating: 4.8, reviews: 2600, blurb: 'Chalk-white rock mushrooms rising from the sand. Camp overnight under the stars.', price: '\$\$', tags: ['Chalk formations', 'Camping', 'Stars']),
  Place(id: 'blue_hole_dahab', name: 'Blue Hole', city: 'Dahab', country: 'Egypt', cat: Cat.attraction, img: 'Blue_Hole_(Red_Sea)', rating: 4.7, reviews: 5100, blurb: 'A famous reef sinkhole. Snorkel the rim even if you don\'t dive.', tags: ['Diving', 'Snorkelling', 'Red Sea']),
  Place(id: 'al_azhar_mosque_cairo', name: 'Al-Azhar Mosque', city: 'Cairo', country: 'Egypt', cat: Cat.historical, img: 'Al-Azhar_Mosque', rating: 4.8, reviews: 7300, blurb: 'Founded in 970, one of the oldest centres of Islamic learning in the world.', tags: ['Mosque', 'Fatimid', 'Free']),
  Place(id: 'cairo_citadel_cairo', name: 'Cairo Citadel', city: 'Cairo', country: 'Egypt', cat: Cat.historical, img: 'Cairo_Citadel', rating: 4.6, reviews: 9600, blurb: 'Saladin\'s hilltop fortress crowned by the alabaster Mosque of Muhammad Ali.', price: '\$', tags: ['Saladin', 'Mosque of Muhammad Ali', 'Views']),
  Place(id: 'felfela_cairo', name: 'Felfela', city: 'Cairo', country: 'Egypt', cat: Cat.restaurant, img: 'Ful_medames', rating: 4.4, reviews: 5300, blurb: 'A downtown classic since 1959 for ful, taameya and stuffed pigeon.', price: '\$', halal: true, tags: ['Halal', 'Egyptian', 'Downtown']),
  Place(id: 'sofitel_winter_palace_luxor', name: 'Sofitel Winter Palace', city: 'Luxor', country: 'Egypt', cat: Cat.stay, img: 'Winter_Palace_Hotel', rating: 4.7, reviews: 3800, blurb: 'A Victorian hotel on the Nile corniche where Carter announced Tutankhamun\'s tomb.', price: '\$\$\$', tags: ['Nile', 'Historic', 'Gardens']),
  Place(id: 'bibliotheca_alexandrina_alexandria', name: 'Bibliotheca Alexandrina', city: 'Alexandria', country: 'Egypt', cat: Cat.attraction, img: 'Bibliotheca_Alexandrina', rating: 4.6, reviews: 6400, blurb: 'A modern revival of the ancient library, a tilted disc facing the sea.', price: '\$', tags: ['Library', 'Architecture', 'Seafront']),
  Place(id: 'citadel_of_qaitbay_alexandria', name: 'Citadel of Qaitbay', city: 'Alexandria', country: 'Egypt', cat: Cat.historical, img: 'Citadel_of_Qaitbay', rating: 4.6, reviews: 7700, blurb: 'A 15th-century fortress built on the site of the ancient lighthouse.', price: '\$', tags: ['Fortress', 'Sea', 'Pharos']),
  Place(id: 'ait_benhaddou_ouarzazate', name: 'Aït Benhaddou', city: 'Ouarzazate', country: 'Morocco', cat: Cat.historical, img: 'Aït_Benhaddou', rating: 4.8, reviews: 9400, blurb: 'A fortified clay village on the old caravan route, star of many films.', tags: ['Ksar', 'UNESCO', 'Film sets']),
  Place(id: 'erg_chebbi_merzouga', name: 'Erg Chebbi', city: 'Merzouga', country: 'Morocco', cat: Cat.gem, img: 'Erg_Chebbi', rating: 4.9, reviews: 7600, blurb: 'Sahara dunes up to 150 m tall. Ride out at sunset and sleep in a desert camp.', price: '\$\$', tags: ['Dunes', 'Camel trek', 'Desert camp']),
  Place(id: 'essaouira_essaouira', name: 'Essaouira', city: 'Essaouira', country: 'Morocco', cat: Cat.gem, img: 'Essaouira', rating: 4.7, reviews: 7100, blurb: 'A breezy walled port with blue boats, grilled sardines and a relaxed medina.', tags: ['Seaside', 'Medina', 'Wind']),
  Place(id: 'bahia_palace_marrakech', name: 'Bahia Palace', city: 'Marrakech', country: 'Morocco', cat: Cat.historical, img: 'Bahia_Palace', rating: 4.6, reviews: 13300, blurb: 'Painted cedar ceilings and courtyards of zellige tilework.', price: '\$', tags: ['Palace', 'Zellige', 'Gardens']),
  Place(id: 'ben_youssef_madrasa_marrakech', name: 'Ben Youssef Madrasa', city: 'Marrakech', country: 'Morocco', cat: Cat.historical, img: 'Ben_Youssef_Madrasa', rating: 4.8, reviews: 9800, blurb: 'A 16th-century Quranic school with breathtaking carved courtyards.', price: '\$', tags: ['Madrasa', 'Carved stucco', 'Courtyard']),
  Place(id: 'chouara_tannery_fes', name: 'Chouara Tannery', city: 'Fes', country: 'Morocco', cat: Cat.gem, img: 'Chouara_Tannery', rating: 4.4, reviews: 6700, blurb: 'Honeycomb dye pits worked the same way for centuries. Take the mint they give you.', tags: ['Leather', 'Medieval', 'Terrace']),
  Place(id: 'riad_fes_fes', name: 'Riad Fes', city: 'Fes', country: 'Morocco', cat: Cat.stay, img: 'Fes_el_Bali', rating: 4.7, reviews: 1800, blurb: 'An elegant riad in the old medina with courtyard pool and rooftop views.', price: '\$\$\$', tags: ['Riad', 'Medina', 'Pool']),
  Place(id: 'royal_mansour_marrakech', name: 'Royal Mansour', city: 'Marrakech', country: 'Morocco', cat: Cat.stay, img: 'Marrakesh', rating: 4.9, reviews: 1100, blurb: 'Every guest gets a private three-storey riad, linked to the palace by tunnels.', price: '\$\$\$\$', tags: ['Private riads', 'Spa', 'Palace']),
  Place(id: 'meteora_kalambaka', name: 'Meteora', city: 'Kalambaka', country: 'Greece', cat: Cat.historical, img: 'Meteora', rating: 4.9, reviews: 14600, blurb: 'Monasteries perched on towering rock pillars. Sunset from the viewpoints is unreal.', price: '\$', tags: ['Monasteries', 'UNESCO', 'Cliffs']),
  Place(id: 'navagio_beach_zakynthos', name: 'Navagio Beach', city: 'Zakynthos', country: 'Greece', cat: Cat.gem, img: 'Navagio', rating: 4.7, reviews: 8100, blurb: 'The shipwreck cove with impossibly blue water. See it from the cliff and by boat.', tags: ['Shipwreck', 'Boat', 'Viewpoint']),
  Place(id: 'delphi_delphi', name: 'Delphi', city: 'Delphi', country: 'Greece', cat: Cat.historical, img: 'Delphi', rating: 4.8, reviews: 9200, blurb: 'The oracle\'s sanctuary on the slopes of Mount Parnassus.', price: '\$', tags: ['Oracle', 'UNESCO', 'Mountains']),
  Place(id: 'balos_lagoon_crete', name: 'Balos Lagoon', city: 'Crete', country: 'Greece', cat: Cat.gem, img: 'Balos', rating: 4.8, reviews: 6300, blurb: 'Shallow turquoise water and pink sand on Crete\'s wild north-west tip.', tags: ['Lagoon', 'Beach', 'Crete']),
  Place(id: 'knossos_crete', name: 'Knossos', city: 'Crete', country: 'Greece', cat: Cat.historical, img: 'Knossos', rating: 4.5, reviews: 10100, blurb: 'The Minoan palace linked to the labyrinth of the Minotaur.', price: '\$', tags: ['Minoan', 'Palace', 'Myth']),
  Place(id: 'sarakiniko_milos', name: 'Sarakiniko', city: 'Milos', country: 'Greece', cat: Cat.gem, img: 'Sarakiniko', rating: 4.8, reviews: 4400, blurb: 'White volcanic rock like the surface of the moon, with deep blue swimming coves.', tags: ['Moonscape', 'Swimming', 'Milos']),
  Place(id: 'hotel_grande_bretagne_athens', name: 'Hotel Grande Bretagne', city: 'Athens', country: 'Greece', cat: Cat.stay, img: 'Hotel_Grande_Bretagne', rating: 4.8, reviews: 4900, blurb: 'A grand 1874 hotel with a rooftop facing the Acropolis.', price: '\$\$\$\$', tags: ['Syntagma', 'Rooftop', 'Historic']),
  Place(id: 'thanasis_athens', name: 'Thanasis', city: 'Athens', country: 'Greece', cat: Cat.restaurant, img: 'Souvlaki', rating: 4.4, reviews: 7800, blurb: 'Monastiraki\'s famous kebab spot since 1964.', price: '\$', tags: ['Kebab', 'Monastiraki', 'Classic']),
  Place(id: 'stonehenge_salisbury', name: 'Stonehenge', city: 'Salisbury', country: 'United Kingdom', cat: Cat.historical, img: 'Stonehenge', rating: 4.6, reviews: 25400, blurb: 'The 5,000-year-old stone circle on Salisbury Plain.', price: '\$\$', tags: ['Prehistoric', 'UNESCO', 'Solstice']),
  Place(id: 'roman_baths_bath', name: 'Roman Baths', city: 'Bath', country: 'United Kingdom', cat: Cat.historical, img: 'Roman_Baths_(Bath)', rating: 4.7, reviews: 15600, blurb: 'A steaming Roman bathing complex in the heart of Georgian Bath.', price: '\$\$', tags: ['Roman', 'Spa', 'Georgian city']),
  Place(id: 'old_man_of_storr_isle_of_skye', name: 'Old Man of Storr', city: 'Isle of Skye', country: 'United Kingdom', cat: Cat.gem, img: 'Old_Man_of_Storr', rating: 4.8, reviews: 6100, blurb: 'A rock pinnacle on the Isle of Skye. The hour-long climb pays off at sunrise.', tags: ['Hike', 'Skye', 'Sunrise']),
  Place(id: 'lake_district_windermere', name: 'Lake District', city: 'Windermere', country: 'United Kingdom', cat: Cat.attraction, img: 'Lake_District', rating: 4.8, reviews: 9800, blurb: 'Fells, lakes and stone villages that inspired Wordsworth.', tags: ['Lakes', 'Hiking', 'National park']),
  Place(id: 'bibury_cotswolds', name: 'Bibury', city: 'Cotswolds', country: 'United Kingdom', cat: Cat.gem, img: 'Bibury', rating: 4.6, reviews: 4700, blurb: 'Honey-stone weavers\' cottages on Arlington Row.', tags: ['Cotswolds', 'Village', 'Arlington Row']),
  Place(id: 'giant_s_causeway_bushmills', name: 'Giant\'s Causeway', city: 'Bushmills', country: 'United Kingdom', cat: Cat.attraction, img: 'Giant\'s_Causeway', rating: 4.7, reviews: 14700, blurb: 'Forty thousand hexagonal basalt columns stepping into the sea.', tags: ['Basalt columns', 'UNESCO', 'Coast']),
  Place(id: 'dean_village_edinburgh', name: 'Dean Village', city: 'Edinburgh', country: 'United Kingdom', cat: Cat.gem, img: 'Dean_Village', rating: 4.6, reviews: 4300, blurb: 'A storybook mill village by the Water of Leith, minutes from Princes Street.', tags: ['Riverside', 'Mill houses', 'Walk']),
  Place(id: 'natural_history_museum_london', name: 'Natural History Museum', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'Natural_History_Museum,_London', rating: 4.8, reviews: 21800, blurb: 'A cathedral of nature with a blue whale skeleton in the hall. Free.', tags: ['Free', 'Dinosaurs', 'Hintze Hall']),
  Place(id: 'dishoom_london', name: 'Dishoom', city: 'London', country: 'United Kingdom', cat: Cat.restaurant, img: 'Dishoom', rating: 4.6, reviews: 16500, blurb: 'Bombay Irani café classics in a buzzing room. Go early for the breakfast naan rolls.', price: '\$\$', tags: ['Bombay café', 'Breakfast', 'Queue']),
  Place(id: 'the_ritz_london_london', name: 'The Ritz London', city: 'London', country: 'United Kingdom', cat: Cat.stay, img: 'The_Ritz_London', rating: 4.7, reviews: 6100, blurb: 'Louis XVI interiors and the most famous afternoon tea in London.', price: '\$\$\$\$', tags: ['Piccadilly', 'Afternoon tea', 'Classic']),
  Place(id: 'yosemite_valley_yosemite', name: 'Yosemite Valley', city: 'Yosemite', country: 'United States', cat: Cat.attraction, img: 'Yosemite_Valley', rating: 4.9, reviews: 18200, blurb: 'Granite walls, waterfalls and Half Dome. Tunnel View at sunset is a must.', price: '\$', tags: ['Half Dome', 'Waterfalls', 'National park']),
  Place(id: 'antelope_canyon_page', name: 'Antelope Canyon', city: 'Page', country: 'United States', cat: Cat.gem, img: 'Antelope_Canyon', rating: 4.8, reviews: 11400, blurb: 'Wave-shaped sandstone lit by beams of midday light. Guided tours only.', price: '\$\$', tags: ['Slot canyon', 'Light beams', 'Guided']),
  Place(id: 'times_square_new_york_city', name: 'Times Square', city: 'New York City', country: 'United States', cat: Cat.attraction, img: 'Times_Square', rating: 4.4, reviews: 38700, blurb: 'The neon crossroads of the world. Go once at night, then head to a Broadway show.', tags: ['Neon', 'Broadway', 'Night']),
  Place(id: 'brooklyn_bridge_new_york_city', name: 'Brooklyn Bridge', city: 'New York City', country: 'United States', cat: Cat.attraction, img: 'Brooklyn_Bridge', rating: 4.8, reviews: 24600, blurb: 'Walk from Brooklyn toward Manhattan for the best skyline view.', tags: ['Walk', 'Skyline', 'Free']),
  Place(id: 'the_met_new_york_city', name: 'The Met', city: 'New York City', country: 'United States', cat: Cat.attraction, img: 'Metropolitan_Museum_of_Art', rating: 4.8, reviews: 22100, blurb: 'Five thousand years of art. Don\'t miss the Temple of Dendur.', price: '\$\$', tags: ['Art', 'Temple of Dendur', 'Rooftop']),
  Place(id: 'old_faithful_yellowstone', name: 'Old Faithful', city: 'Yellowstone', country: 'United States', cat: Cat.attraction, img: 'Old_Faithful', rating: 4.7, reviews: 13200, blurb: 'A geyser erupting about every 90 minutes in the world\'s first national park.', price: '\$', tags: ['Geyser', 'National park', 'Wildlife']),
  Place(id: 'zion_national_park_springdale', name: 'Zion National Park', city: 'Springdale', country: 'United States', cat: Cat.gem, img: 'Zion_National_Park', rating: 4.9, reviews: 12600, blurb: 'Wade the Narrows or climb Angels Landing in red-rock Utah.', price: '\$', tags: ['Canyon', 'The Narrows', 'Hiking']),
  Place(id: 'cloud_gate_chicago', name: 'Cloud Gate', city: 'Chicago', country: 'United States', cat: Cat.attraction, img: 'Cloud_Gate', rating: 4.7, reviews: 15200, blurb: 'The mirror-polished Bean reflecting Chicago\'s skyline.', tags: ['The Bean', 'Millennium Park', 'Free']),
  Place(id: 'lincoln_memorial_washington_d_c', name: 'Lincoln Memorial', city: 'Washington, D.C.', country: 'United States', cat: Cat.historical, img: 'Lincoln_Memorial', rating: 4.8, reviews: 17300, blurb: 'A Greek temple for Lincoln at the end of the Reflecting Pool.', tags: ['Monument', 'Free', 'National Mall']),
  Place(id: 'waikiki_beach_honolulu', name: 'Waikiki Beach', city: 'Honolulu', country: 'United States', cat: Cat.attraction, img: 'Waikiki', rating: 4.5, reviews: 13600, blurb: 'Gentle surf for beginners with Diamond Head on the horizon.', tags: ['Surf', 'Diamond Head', 'Beach']),
  Place(id: 'ferry_building_marketplace_san_francisco', name: 'Ferry Building Marketplace', city: 'San Francisco', country: 'United States', cat: Cat.restaurant, img: 'San_Francisco_Ferry_Building', rating: 4.6, reviews: 9400, blurb: 'Artisan food stalls in the historic ferry terminal on the Bay.', price: '\$\$', tags: ['Food hall', 'Bay', 'Farmers market']),
  Place(id: 'fairmont_san_francisco_san_francisco', name: 'Fairmont San Francisco', city: 'San Francisco', country: 'United States', cat: Cat.stay, img: 'Fairmont_San_Francisco', rating: 4.6, reviews: 4200, blurb: 'A grand Nob Hill hotel with a cable car right outside the door.', price: '\$\$\$', tags: ['Nob Hill', 'Historic', 'Views']),
  Place(id: 'ghats_of_varanasi_varanasi', name: 'Ghats of Varanasi', city: 'Varanasi', country: 'India', cat: Cat.historical, img: 'Ghats_in_Varanasi', rating: 4.7, reviews: 9800, blurb: 'Riverside steps alive with ritual. Take a dawn boat on the Ganges.', tags: ['Ganges', 'Aarti', 'Boat ride']),
  Place(id: 'kerala_backwaters_alleppey', name: 'Kerala Backwaters', city: 'Alleppey', country: 'India', cat: Cat.attraction, img: 'Kerala_backwaters', rating: 4.7, reviews: 8700, blurb: 'Drift through palm-lined canals on a traditional houseboat.', price: '\$\$', tags: ['Houseboat', 'Lagoons', 'Slow travel']),
  Place(id: 'golden_temple_amritsar', name: 'Golden Temple', city: 'Amritsar', country: 'India', cat: Cat.historical, img: 'Golden_Temple', rating: 4.9, reviews: 21400, blurb: 'The holiest Sikh shrine, serving free meals to 100,000 people a day.', tags: ['Sikh', 'Free meals', 'Lake']),
  Place(id: 'city_palace_udaipur_udaipur', name: 'City Palace, Udaipur', city: 'Udaipur', country: 'India', cat: Cat.historical, img: 'City_Palace,_Udaipur', rating: 4.7, reviews: 9300, blurb: 'A palace complex rising from the shores of Lake Pichola.', price: '\$', tags: ['Palace', 'Lake Pichola', 'Rajput']),
  Place(id: 'taj_lake_palace_udaipur', name: 'Taj Lake Palace', city: 'Udaipur', country: 'India', cat: Cat.stay, img: 'Taj_Lake_Palace', rating: 4.9, reviews: 3100, blurb: 'A white marble palace that seems to float on Lake Pichola.', price: '\$\$\$\$', tags: ['Floating palace', 'Lake', 'Romantic']),
  Place(id: 'umaid_bhawan_palace_jodhpur', name: 'Umaid Bhawan Palace', city: 'Jodhpur', country: 'India', cat: Cat.stay, img: 'Umaid_Bhawan_Palace', rating: 4.9, reviews: 2100, blurb: 'Part royal home, part museum, part one of the world\'s grandest hotels.', price: '\$\$\$\$', tags: ['Royal residence', 'Art deco', 'Palace']),
  Place(id: 'hampi_hampi', name: 'Hampi', city: 'Hampi', country: 'India', cat: Cat.historical, img: 'Hampi', rating: 4.8, reviews: 7400, blurb: 'The ruins of the Vijayanagara empire scattered across a boulder landscape.', tags: ['UNESCO', 'Ruins', 'Boulders']),
  Place(id: 'jama_masjid_delhi', name: 'Jama Masjid', city: 'Delhi', country: 'India', cat: Cat.historical, img: 'Jama_Masjid,_Delhi', rating: 4.6, reviews: 11100, blurb: 'India\'s largest mosque. Climb the south minaret over Old Delhi.', tags: ['Mughal', 'Mosque', 'Old Delhi']),
  Place(id: 'chandni_chowk_delhi', name: 'Chandni Chowk', city: 'Delhi', country: 'India', cat: Cat.gem, img: 'Chandni_Chowk', rating: 4.4, reviews: 9700, blurb: 'A chaotic Mughal-era market lane of spices, sweets and parathas.', tags: ['Market', 'Street food', 'Old Delhi']),
  Place(id: 'al_jawahar_delhi', name: 'Al Jawahar', city: 'Delhi', country: 'India', cat: Cat.restaurant, img: 'Mughlai_cuisine', rating: 4.5, reviews: 6300, blurb: 'Old Delhi\'s beloved Mughlai kitchen beside Jama Masjid since 1947.', price: '\$', halal: true, tags: ['Halal', 'Mughlai', 'Jama Masjid']),
  Place(id: 'charminar_hyderabad', name: 'Charminar', city: 'Hyderabad', country: 'India', cat: Cat.historical, img: 'Charminar', rating: 4.6, reviews: 10200, blurb: 'A 1591 monument of four minarets above the bangle bazaar.', tags: ['Monument', 'Bazaar', 'Night']),
  Place(id: 'paradise_biryani_hyderabad', name: 'Paradise Biryani', city: 'Hyderabad', country: 'India', cat: Cat.restaurant, img: 'Hyderabadi_biryani', rating: 4.4, reviews: 14300, blurb: 'The city\'s most famous name for Hyderabadi dum biryani.', price: '\$', halal: true, tags: ['Halal', 'Biryani', 'Iconic']),
  Place(id: 'gateway_of_india_mumbai', name: 'Gateway of India', city: 'Mumbai', country: 'India', cat: Cat.attraction, img: 'Gateway_of_India', rating: 4.5, reviews: 16100, blurb: 'A basalt arch on the harbour. Take a ferry to Elephanta Caves from here.', tags: ['Waterfront', 'Colonial', 'Ferries']),
  Place(id: 'wat_pho_bangkok', name: 'Wat Pho', city: 'Bangkok', country: 'Thailand', cat: Cat.historical, img: 'Wat_Pho', rating: 4.7, reviews: 17200, blurb: 'A 46-metre gold reclining Buddha and the birthplace of Thai massage.', price: '\$', tags: ['Reclining Buddha', 'Massage school', 'Temple']),
  Place(id: 'chatuchak_weekend_market_bangkok', name: 'Chatuchak Weekend Market', city: 'Bangkok', country: 'Thailand', cat: Cat.attraction, img: 'Chatuchak_Weekend_Market', rating: 4.5, reviews: 12400, blurb: 'Over 15,000 stalls. Go early, drink coconut water and get lost.', tags: ['Market', 'Shopping', 'Weekends']),
  Place(id: 'roti_mataba_bangkok', name: 'Roti-Mataba', city: 'Bangkok', country: 'Thailand', cat: Cat.restaurant, img: 'Roti_canai', rating: 4.5, reviews: 3900, blurb: 'A Thai-Muslim shophouse since 1943 famous for roti and massaman curry.', price: '\$', halal: true, tags: ['Halal', 'Roti', 'Phra Athit']),
  Place(id: 'thipsamai_bangkok', name: 'Thipsamai', city: 'Bangkok', country: 'Thailand', cat: Cat.restaurant, img: 'Pad_thai', rating: 4.3, reviews: 8800, blurb: 'Bangkok\'s most famous pad thai, wrapped in a thin egg omelette.', price: '\$', tags: ['Pad thai', 'Since 1966', 'Night']),
  Place(id: 'ayutthaya_ayutthaya', name: 'Ayutthaya', city: 'Ayutthaya', country: 'Thailand', cat: Cat.historical, img: 'Ayutthaya_Historical_Park', rating: 4.7, reviews: 9900, blurb: 'Ruined temples of the old Siamese capital. Rent a bike to see them all.', price: '\$', tags: ['UNESCO', 'Ruins', 'Bike']),
  Place(id: 'white_temple_chiang_rai', name: 'White Temple', city: 'Chiang Rai', country: 'Thailand', cat: Cat.historical, img: 'Wat_Rong_Khun', rating: 4.7, reviews: 11800, blurb: 'A dazzling white temple full of surprising modern details.', price: '\$', tags: ['Contemporary', 'White', 'Art']),
  Place(id: 'railay_beach_krabi', name: 'Railay Beach', city: 'Krabi', country: 'Thailand', cat: Cat.gem, img: 'Railay_Beach', rating: 4.8, reviews: 9600, blurb: 'Limestone cliffs and white sand, reachable only by long-tail boat.', tags: ['Cliffs', 'Climbing', 'Long-tail boat']),
  Place(id: 'pai_pai', name: 'Pai', city: 'Pai', country: 'Thailand', cat: Cat.gem, img: 'Pai_District', rating: 4.5, reviews: 4300, blurb: 'A mountain valley town of hot springs, canyons and slow days.', tags: ['Mountains', 'Canyon', 'Laid-back']),
  Place(id: 'khao_sok_surat_thani', name: 'Khao Sok', city: 'Surat Thani', country: 'Thailand', cat: Cat.gem, img: 'Khao_Sok_National_Park', rating: 4.8, reviews: 4100, blurb: 'Ancient rainforest and floating bungalows on emerald Cheow Lan Lake.', price: '\$\$', tags: ['Rainforest', 'Lake', 'Floating huts']),
  Place(id: 'rayavadee_krabi', name: 'Rayavadee', city: 'Krabi', country: 'Thailand', cat: Cat.stay, img: 'Railay_Beach', rating: 4.8, reviews: 1400, blurb: 'Pavilions in a coconut grove between three beaches near Railay.', price: '\$\$\$\$', tags: ['Beach', 'Cliffs', 'Pavilions']),
  Place(id: 'batu_caves_kuala_lumpur', name: 'Batu Caves', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.historical, img: 'Batu_Caves', rating: 4.5, reviews: 16400, blurb: '272 rainbow steps up to a limestone cave temple.', tags: ['Temple', 'Rainbow steps', 'Free']),
  Place(id: 'putra_mosque_putrajaya', name: 'Putra Mosque', city: 'Putrajaya', country: 'Malaysia', cat: Cat.historical, img: 'Putra_Mosque', rating: 4.7, reviews: 6900, blurb: 'A rose-tinted granite mosque on the edge of Putrajaya Lake.', tags: ['Pink dome', 'Lake', 'Mosque']),
  Place(id: 'cameron_highlands_cameron_highlands', name: 'Cameron Highlands', city: 'Cameron Highlands', country: 'Malaysia', cat: Cat.gem, img: 'Cameron_Highlands', rating: 4.5, reviews: 7700, blurb: 'Rolling tea estates and strawberry farms in cool mountain air.', tags: ['Tea', 'Cool air', 'Hikes']),
  Place(id: 'mount_kinabalu_sabah', name: 'Mount Kinabalu', city: 'Sabah', country: 'Malaysia', cat: Cat.attraction, img: 'Mount_Kinabalu', rating: 4.8, reviews: 4300, blurb: 'Borneo\'s highest peak. Summit at sunrise above a sea of clouds.', price: '\$\$\$', tags: ['Summit', 'Borneo', 'UNESCO']),
  Place(id: 'jonker_street_malacca', name: 'Jonker Street', city: 'Malacca', country: 'Malaysia', cat: Cat.historical, img: 'Jonker_Walk', rating: 4.4, reviews: 8100, blurb: 'Peranakan shophouses and a lively weekend night market.', tags: ['Heritage', 'Night market', 'Peranakan']),
  Place(id: 'village_park_kuala_lumpur', name: 'Village Park', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.restaurant, img: 'Nasi_lemak', rating: 4.5, reviews: 7400, blurb: 'A Petaling Jaya favourite for crispy fried chicken nasi lemak.', price: '\$', halal: true, tags: ['Halal', 'Nasi lemak', 'Breakfast']),
  Place(id: 'the_majestic_hotel_kuala_lumpur', name: 'The Majestic Hotel', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.stay, img: 'Kuala_Lumpur_railway_station', rating: 4.6, reviews: 3300, blurb: 'A restored 1932 colonial hotel with an orchid conservatory.', price: '\$\$\$', tags: ['Colonial', 'Orchid room', 'Tea']),
  Place(id: 'komodo_national_park_labuan_bajo', name: 'Komodo National Park', city: 'Labuan Bajo', country: 'Indonesia', cat: Cat.attraction, img: 'Komodo_National_Park', rating: 4.8, reviews: 6900, blurb: 'Komodo dragons, pink sand and some of the world\'s best diving.', price: '\$\$\$', tags: ['Dragons', 'Pink beach', 'Diving']),
  Place(id: 'raja_ampat_papua', name: 'Raja Ampat', city: 'Papua', country: 'Indonesia', cat: Cat.gem, img: 'Raja_Ampat_Islands', rating: 4.9, reviews: 2700, blurb: 'The richest coral reefs on earth among mushroom-shaped islands.', price: '\$\$\$', tags: ['Diving', 'Karst islands', 'Remote']),
  Place(id: 'prambanan_yogyakarta', name: 'Prambanan', city: 'Yogyakarta', country: 'Indonesia', cat: Cat.historical, img: 'Prambanan', rating: 4.7, reviews: 10600, blurb: 'Soaring 9th-century Hindu temples. Pair it with Borobudur.', price: '\$\$', tags: ['Hindu temple', 'UNESCO', 'Sunset']),
  Place(id: 'mount_bromo_east_java', name: 'Mount Bromo', city: 'East Java', country: 'Indonesia', cat: Cat.attraction, img: 'Mount_Bromo', rating: 4.8, reviews: 7900, blurb: 'Watch sunrise over a smoking crater rising from a sea of sand.', price: '\$\$', tags: ['Volcano', 'Sunrise', 'Jeep']),
  Place(id: 'kelingking_beach_nusa_penida', name: 'Kelingking Beach', city: 'Nusa Penida', country: 'Indonesia', cat: Cat.gem, img: 'Nusa_Penida', rating: 4.7, reviews: 6500, blurb: 'The T-Rex-shaped headland over a perfect cove. The hike down is steep.', tags: ['Cliffs', 'Viewpoint', 'Island']),
  Place(id: 'ubud_monkey_forest_bali', name: 'Ubud Monkey Forest', city: 'Bali', country: 'Indonesia', cat: Cat.attraction, img: 'Sacred_Monkey_Forest_Sanctuary', rating: 4.5, reviews: 13700, blurb: 'Mossy temples and hundreds of macaques. Hide your sunglasses.', price: '\$', tags: ['Monkeys', 'Temple', 'Jungle']),
  Place(id: 'gudeg_yu_djum_yogyakarta', name: 'Gudeg Yu Djum', city: 'Yogyakarta', country: 'Indonesia', cat: Cat.restaurant, img: 'Gudeg', rating: 4.5, reviews: 3800, blurb: 'Yogyakarta\'s signature jackfruit stew, sweet and slow-cooked.', price: '\$', halal: true, tags: ['Halal', 'Javanese', 'Gudeg']),
  Place(id: 'sate_khas_senayan_jakarta', name: 'Sate Khas Senayan', city: 'Jakarta', country: 'Indonesia', cat: Cat.restaurant, img: 'Satay', rating: 4.4, reviews: 5100, blurb: 'Charcoal-grilled satay and Indonesian classics, a Jakarta institution.', price: '\$\$', halal: true, tags: ['Halal', 'Satay', 'Indonesian']),
  Place(id: 'imperial_city_of_hue_hue', name: 'Imperial City of Huế', city: 'Huế', country: 'Vietnam', cat: Cat.historical, img: 'Imperial_City_of_Huế', rating: 4.6, reviews: 7800, blurb: 'The walled palace of Vietnam\'s last emperors on the Perfume River.', price: '\$', tags: ['UNESCO', 'Citadel', 'Nguyen dynasty']),
  Place(id: 'phong_nha_caves_phong_nha', name: 'Phong Nha Caves', city: 'Phong Nha', country: 'Vietnam', cat: Cat.gem, img: 'Phong_Nha-Kẻ_Bàng_National_Park', rating: 4.8, reviews: 4700, blurb: 'Home to some of the largest caves on earth, including Paradise Cave.', price: '\$\$', tags: ['Caves', 'Jungle', 'Adventure']),
  Place(id: 'sa_pa_sa_pa', name: 'Sa Pa', city: 'Sa Pa', country: 'Vietnam', cat: Cat.gem, img: 'Sa_Pa', rating: 4.6, reviews: 6100, blurb: 'Trek through rice terraces with local Hmong guides.', tags: ['Rice terraces', 'Trekking', 'Hill tribes']),
  Place(id: 'cu_chi_tunnels_ho_chi_minh_city', name: 'Củ Chi Tunnels', city: 'Ho Chi Minh City', country: 'Vietnam', cat: Cat.historical, img: 'Củ_Chi_tunnels', rating: 4.5, reviews: 9400, blurb: 'A vast network of wartime tunnels north of Saigon.', price: '\$', tags: ['History', 'Tunnels', 'Day trip']),
  Place(id: 'ben_thanh_market_ho_chi_minh_city', name: 'Bến Thành Market', city: 'Ho Chi Minh City', country: 'Vietnam', cat: Cat.restaurant, img: 'Bến_Thành_Market', rating: 4.3, reviews: 12800, blurb: 'Saigon\'s central market for phở, broken rice and fresh fruit.', price: '\$', tags: ['Market', 'Street food', 'Saigon']),
  Place(id: 'golden_bridge_da_nang', name: 'Golden Bridge', city: 'Da Nang', country: 'Vietnam', cat: Cat.attraction, img: 'Golden_Bridge_(Vietnam)', rating: 4.6, reviews: 8200, blurb: 'A golden walkway held up by two giant stone hands in the clouds.', price: '\$\$', tags: ['Giant hands', 'Views', 'Ba Na Hills']),
  Place(id: 'sofitel_legend_metropole_hanoi', name: 'Sofitel Legend Metropole', city: 'Hanoi', country: 'Vietnam', cat: Cat.stay, img: 'Sofitel_Legend_Metropole_Hanoi', rating: 4.8, reviews: 4100, blurb: 'Hanoi\'s grand colonial hotel since 1901.', price: '\$\$\$\$', tags: ['Colonial', 'Historic', 'Pool']),
  Place(id: 'haji_lane_singapore', name: 'Haji Lane', city: 'Singapore', country: 'Singapore', cat: Cat.gem, img: 'Haji_Lane', rating: 4.4, reviews: 6900, blurb: 'A narrow lane of murals, boutiques and cafés in Kampong Glam.', tags: ['Murals', 'Boutiques', 'Kampong Glam']),
  Place(id: 'sultan_mosque_singapore', name: 'Sultan Mosque', city: 'Singapore', country: 'Singapore', cat: Cat.historical, img: 'Masjid_Sultan', rating: 4.7, reviews: 7100, blurb: 'The golden-domed heart of Kampong Glam since 1928.', tags: ['Mosque', 'Golden dome', 'Kampong Glam']),
  Place(id: 'jewel_changi_singapore', name: 'Jewel Changi', city: 'Singapore', country: 'Singapore', cat: Cat.attraction, img: 'Jewel_Changi_Airport', rating: 4.8, reviews: 17900, blurb: 'The world\'s tallest indoor waterfall, inside the airport.', tags: ['Rain Vortex', 'Airport', 'Free']),
  Place(id: 'pulau_ubin_singapore', name: 'Pulau Ubin', city: 'Singapore', country: 'Singapore', cat: Cat.gem, img: 'Pulau_Ubin', rating: 4.5, reviews: 3200, blurb: 'Old kampong life on an island 10 minutes by bumboat. Rent a bike.', tags: ['Island', 'Cycling', 'Kampong']),
  Place(id: 'the_fullerton_hotel_singapore', name: 'The Fullerton Hotel', city: 'Singapore', country: 'Singapore', cat: Cat.stay, img: 'The_Fullerton_Hotel_Singapore', rating: 4.7, reviews: 6300, blurb: 'A former general post office turned grand hotel on the river.', price: '\$\$\$', tags: ['Heritage', 'Marina Bay', 'Pool']),
  Place(id: 'zhangjiajie_zhangjiajie', name: 'Zhangjiajie', city: 'Zhangjiajie', country: 'China', cat: Cat.gem, img: 'Zhangjiajie_National_Forest_Park', rating: 4.8, reviews: 8800, blurb: 'Thousands of sandstone pillars rising from the mist.', price: '\$\$', tags: ['Pillars', 'Glass bridge', 'Hiking']),
  Place(id: 'li_river_guilin', name: 'Li River', city: 'Guilin', country: 'China', cat: Cat.attraction, img: 'Li_River', rating: 4.8, reviews: 9100, blurb: 'Cruise between karst peaks from Guilin to Yangshuo.', price: '\$\$', tags: ['Karst', 'Bamboo raft', 'Yangshuo']),
  Place(id: 'west_lake_hangzhou', name: 'West Lake', city: 'Hangzhou', country: 'China', cat: Cat.historical, img: 'West_Lake', rating: 4.7, reviews: 11400, blurb: 'Willows, causeways and pagodas that inspired centuries of poets.', tags: ['Lake', 'Pagodas', 'Tea']),
  Place(id: 'huangshan_huangshan', name: 'Huangshan', city: 'Huangshan', country: 'China', cat: Cat.attraction, img: 'Huangshan', rating: 4.8, reviews: 7200, blurb: 'Granite peaks, twisted pines and a sea of clouds.', price: '\$\$', tags: ['Mountains', 'Sea of clouds', 'Pines']),
  Place(id: 'temple_of_heaven_beijing', name: 'Temple of Heaven', city: 'Beijing', country: 'China', cat: Cat.historical, img: 'Temple_of_Heaven', rating: 4.7, reviews: 13600, blurb: 'Ming dynasty altars in a park full of morning tai chi.', price: '\$', tags: ['Ming', 'Park', 'Tai chi']),
  Place(id: 'summer_palace_beijing', name: 'Summer Palace', city: 'Beijing', country: 'China', cat: Cat.historical, img: 'Summer_Palace', rating: 4.7, reviews: 12100, blurb: 'An imperial lakeside retreat of pavilions and long corridors.', price: '\$', tags: ['Imperial', 'Lake', 'Gardens']),
  Place(id: 'muslim_quarter_xi_an', name: 'Muslim Quarter', city: 'Xi\'an', country: 'China', cat: Cat.restaurant, img: 'Great_Mosque_of_Xi\'an', rating: 4.5, reviews: 9800, blurb: 'Hui street food: roujiamo, biangbiang noodles and yangrou paomo.', price: '\$', halal: true, tags: ['Halal', 'Hui food', 'Night market']),
  Place(id: 'jiuzhaigou_sichuan', name: 'Jiuzhaigou', city: 'Sichuan', country: 'China', cat: Cat.gem, img: 'Jiuzhaigou', rating: 4.9, reviews: 6400, blurb: 'Valleys of multicoloured lakes and terraced waterfalls.', price: '\$\$', tags: ['Lakes', 'Waterfalls', 'UNESCO']),
  Place(id: 'the_peninsula_shanghai_shanghai', name: 'The Peninsula Shanghai', city: 'Shanghai', country: 'China', cat: Cat.stay, img: 'The_Bund', rating: 4.8, reviews: 2900, blurb: 'Art-deco luxury on the Bund with views across to Pudong.', price: '\$\$\$\$', tags: ['The Bund', 'Art deco', 'Views']),
  Place(id: 'bukchon_hanok_village_seoul', name: 'Bukchon Hanok Village', city: 'Seoul', country: 'South Korea', cat: Cat.gem, img: 'Bukchon_Hanok_Village', rating: 4.5, reviews: 9600, blurb: 'Hundreds of traditional hanok houses between two palaces.', tags: ['Hanok', 'Traditional', 'Quiet']),
  Place(id: 'changdeokgung_seoul', name: 'Changdeokgung', city: 'Seoul', country: 'South Korea', cat: Cat.historical, img: 'Changdeokgung', rating: 4.7, reviews: 8700, blurb: 'A Joseon palace with a secret garden you can tour.', price: '\$', tags: ['Palace', 'Secret Garden', 'UNESCO']),
  Place(id: 'myeongdong_seoul', name: 'Myeongdong', city: 'Seoul', country: 'South Korea', cat: Cat.attraction, img: 'Myeong-dong', rating: 4.4, reviews: 13100, blurb: 'Seoul\'s shopping district with street food every evening.', tags: ['Shopping', 'Street food', 'Skincare']),
  Place(id: 'seoul_central_mosque_seoul', name: 'Seoul Central Mosque', city: 'Seoul', country: 'South Korea', cat: Cat.historical, img: 'Seoul_Central_Mosque', rating: 4.6, reviews: 2300, blurb: 'Korea\'s first mosque, surrounded by halal restaurants in Itaewon.', tags: ['Mosque', 'Itaewon', 'Halal street']),
  Place(id: 'eid_halal_korean_food_seoul', name: 'EID Halal Korean Food', city: 'Seoul', country: 'South Korea', cat: Cat.restaurant, img: 'Korean_cuisine', rating: 4.6, reviews: 1900, blurb: 'Halal bulgogi and bibimbap so Muslim travellers can taste real Korean food.', price: '\$\$', halal: true, tags: ['Halal', 'Korean', 'Itaewon']),
  Place(id: 'gamcheon_culture_village_busan', name: 'Gamcheon Culture Village', city: 'Busan', country: 'South Korea', cat: Cat.gem, img: 'Gamcheon_Culture_Village', rating: 4.5, reviews: 7300, blurb: 'A hillside of pastel houses, murals and art installations.', tags: ['Colourful', 'Hillside', 'Art']),
  Place(id: 'haeundae_beach_busan', name: 'Haeundae Beach', city: 'Busan', country: 'South Korea', cat: Cat.attraction, img: 'Haeundae_Beach', rating: 4.5, reviews: 9700, blurb: 'Korea\'s most famous beach, with a skyline behind it.', tags: ['Beach', 'Skyline', 'Summer']),
  Place(id: 'seongsan_ilchulbong_jeju', name: 'Seongsan Ilchulbong', city: 'Jeju', country: 'South Korea', cat: Cat.attraction, img: 'Seongsan_Ilchulbong', rating: 4.7, reviews: 6800, blurb: 'A tuff-cone crater rising from the sea. Climb it for sunrise.', price: '\$', tags: ['Sunrise Peak', 'UNESCO', 'Crater']),
  Place(id: 'signiel_seoul_seoul', name: 'Signiel Seoul', city: 'Seoul', country: 'South Korea', cat: Cat.stay, img: 'Lotte_World_Tower', rating: 4.8, reviews: 1900, blurb: 'One of the world\'s highest hotels, on top of Lotte World Tower.', price: '\$\$\$\$', tags: ['Sky-high', 'Views', 'Luxury']),
  Place(id: 'dead_sea_dead_sea', name: 'Dead Sea', city: 'Dead Sea', country: 'Jordan', cat: Cat.attraction, img: 'Dead_Sea', rating: 4.7, reviews: 10900, blurb: 'Float effortlessly at the lowest point on earth.', price: '\$', tags: ['Floating', 'Mud', 'Lowest point']),
  Place(id: 'jerash_jerash', name: 'Jerash', city: 'Jerash', country: 'Jordan', cat: Cat.historical, img: 'Jerash', rating: 4.8, reviews: 7400, blurb: 'One of the best-preserved Roman cities outside Italy.', price: '\$', tags: ['Roman city', 'Colonnades', 'Hippodrome']),
  Place(id: 'the_monastery_petra', name: 'The Monastery', city: 'Petra', country: 'Jordan', cat: Cat.historical, img: 'Ad_Deir', rating: 4.9, reviews: 6100, blurb: 'Climb 800 rock-cut steps to Petra\'s largest monument.', tags: ['800 steps', 'Petra', 'Views']),
  Place(id: 'dana_biosphere_reserve_dana', name: 'Dana Biosphere Reserve', city: 'Dana', country: 'Jordan', cat: Cat.gem, img: 'Dana_Biosphere_Reserve', rating: 4.7, reviews: 1900, blurb: 'An Ottoman village on the edge of a vast canyon. Hike down to Feynan.', tags: ['Hiking', 'Village', 'Canyon']),
  Place(id: 'amman_citadel_amman', name: 'Amman Citadel', city: 'Amman', country: 'Jordan', cat: Cat.historical, img: 'Amman_Citadel', rating: 4.6, reviews: 6600, blurb: 'Ruins of the Temple of Hercules high above downtown Amman.', price: '\$', tags: ['Temple of Hercules', 'Views', 'History']),
  Place(id: 'rainbow_street_amman', name: 'Rainbow Street', city: 'Amman', country: 'Jordan', cat: Cat.gem, img: 'Rainbow_Street', rating: 4.4, reviews: 4100, blurb: 'Amman\'s evening strip of cafés, falafel and rooftop views.', tags: ['Cafés', 'Evenings', 'Jabal Amman']),
  Place(id: 'sufra_amman', name: 'Sufra', city: 'Amman', country: 'Jordan', cat: Cat.restaurant, img: 'Mansaf', rating: 4.6, reviews: 3700, blurb: 'Traditional Jordanian dishes, including mansaf, in an old Rainbow Street house.', price: '\$\$', halal: true, tags: ['Halal', 'Mansaf', 'Jordanian']),
  Place(id: 'feynan_ecolodge_wadi_feynan', name: 'Feynan Ecolodge', city: 'Wadi Feynan', country: 'Jordan', cat: Cat.stay, img: 'Dana_Biosphere_Reserve', rating: 4.8, reviews: 860, blurb: 'A candle-lit desert lodge run with the local Bedouin community.', price: '\$\$\$', tags: ['Eco-lodge', 'Candlelit', 'Bedouin']),
  Place(id: 'lake_titicaca_puno', name: 'Lake Titicaca', city: 'Puno', country: 'Peru', cat: Cat.attraction, img: 'Lake_Titicaca', rating: 4.6, reviews: 7100, blurb: 'The world\'s highest navigable lake and the floating Uros islands.', tags: ['Floating islands', 'Altitude', 'Lake']),
  Place(id: 'huacachina_ica', name: 'Huacachina', city: 'Ica', country: 'Peru', cat: Cat.gem, img: 'Huacachina', rating: 4.6, reviews: 5300, blurb: 'A palm-fringed oasis surrounded by giant sand dunes. Try sandboarding.', tags: ['Oasis', 'Sandboarding', 'Dunes']),
  Place(id: 'pisac_sacred_valley', name: 'Pisac', city: 'Sacred Valley', country: 'Peru', cat: Cat.historical, img: 'Písac', rating: 4.7, reviews: 4200, blurb: 'Inca terraces above a Sunday market in the Sacred Valley.', price: '\$', tags: ['Inca terraces', 'Market', 'Sacred Valley']),
  Place(id: 'colca_canyon_arequipa', name: 'Colca Canyon', city: 'Arequipa', country: 'Peru', cat: Cat.attraction, img: 'Colca_Canyon', rating: 4.7, reviews: 3600, blurb: 'One of the deepest canyons on earth. Watch condors glide at Cruz del Cóndor.', tags: ['Condors', 'Canyon', 'Hiking']),
  Place(id: 'maido_lima', name: 'Maido', city: 'Lima', country: 'Peru', cat: Cat.restaurant, img: 'Nikkei_cuisine', rating: 4.8, reviews: 2600, blurb: 'Japanese-Peruvian Nikkei cuisine from Mitsuharu Tsumura.', price: '\$\$\$\$', tags: ['Nikkei', 'Fine dining', 'Tasting menu']),
  Place(id: 'belmond_sanctuary_lodge_machu_picchu', name: 'Belmond Sanctuary Lodge', city: 'Machu Picchu', country: 'Peru', cat: Cat.stay, img: 'Machu_Picchu', rating: 4.8, reviews: 940, blurb: 'The only hotel at the gates of Machu Picchu.', price: '\$\$\$\$', tags: ['At the gates', 'Exclusive', 'Inca']),
  Place(id: 'perito_moreno_glacier_el_calafate', name: 'Perito Moreno Glacier', city: 'El Calafate', country: 'Argentina', cat: Cat.attraction, img: 'Perito_Moreno_Glacier', rating: 4.9, reviews: 9200, blurb: 'Watch ice towers crash into the lake from the walkways.', price: '\$\$', tags: ['Glacier', 'Patagonia', 'Ice']),
  Place(id: 'teatro_colon_buenos_aires', name: 'Teatro Colón', city: 'Buenos Aires', country: 'Argentina', cat: Cat.historical, img: 'Teatro_Colón', rating: 4.8, reviews: 6900, blurb: 'One of the world\'s great opera houses. Take the guided tour.', price: '\$\$', tags: ['Opera', 'Acoustics', 'Tour']),
  Place(id: 'don_julio_buenos_aires', name: 'Don Julio', city: 'Buenos Aires', country: 'Argentina', cat: Cat.restaurant, img: 'Asado', rating: 4.7, reviews: 7300, blurb: 'Palermo\'s celebrated parrilla for grass-fed Argentine beef.', price: '\$\$\$', tags: ['Steak', 'Parrilla', 'Palermo']),
  Place(id: 'el_ateneo_grand_splendid_buenos_aires', name: 'El Ateneo Grand Splendid', city: 'Buenos Aires', country: 'Argentina', cat: Cat.gem, img: 'El_Ateneo_Grand_Splendid', rating: 4.8, reviews: 6400, blurb: 'A bookshop in a 1919 theatre. Have coffee on the old stage.', tags: ['Bookshop', 'Theatre', 'Café']),
  Place(id: 'quebrada_de_humahuaca_jujuy', name: 'Quebrada de Humahuaca', city: 'Jujuy', country: 'Argentina', cat: Cat.gem, img: 'Quebrada_de_Humahuaca', rating: 4.8, reviews: 2700, blurb: 'A valley of striped mountains like a painter\'s palette.', tags: ['Colourful hills', 'UNESCO', 'Road trip']),
  Place(id: 'alvear_palace_hotel_buenos_aires', name: 'Alvear Palace Hotel', city: 'Buenos Aires', country: 'Argentina', cat: Cat.stay, img: 'Alvear_Palace_Hotel', rating: 4.8, reviews: 2600, blurb: 'Recoleta\'s French-style grand hotel since 1932.', price: '\$\$\$\$', tags: ['Recoleta', 'Classic', 'Butler service']),
  Place(id: 'bariloche_bariloche', name: 'Bariloche', city: 'Bariloche', country: 'Argentina', cat: Cat.attraction, img: 'San_Carlos_de_Bariloche', rating: 4.7, reviews: 4900, blurb: 'Argentina\'s lake district, with chocolate shops and Alpine views.', tags: ['Lakes', 'Chocolate', 'Mountains']),
  Place(id: 'lencois_maranhenses_barreirinhas', name: 'Lençóis Maranhenses', city: 'Barreirinhas', country: 'Brazil', cat: Cat.gem, img: 'Lençóis_Maranhenses_National_Park', rating: 4.9, reviews: 3900, blurb: 'White dunes filled with blue rainwater lagoons from June to September.', price: '\$\$', tags: ['Dunes', 'Lagoons', 'Rainy season']),
  Place(id: 'sugarloaf_mountain_rio_de_janeiro', name: 'Sugarloaf Mountain', city: 'Rio de Janeiro', country: 'Brazil', cat: Cat.attraction, img: 'Sugarloaf_Mountain', rating: 4.8, reviews: 15900, blurb: 'A cable car to the top of Rio\'s granite peak at sunset.', price: '\$\$', tags: ['Cable car', 'Sunset', 'Views']),
  Place(id: 'copacabana_beach_rio_de_janeiro', name: 'Copacabana Beach', city: 'Rio de Janeiro', country: 'Brazil', cat: Cat.attraction, img: 'Copacabana,_Rio_de_Janeiro', rating: 4.6, reviews: 14100, blurb: 'Four kilometres of sand and the famous wave-pattern promenade.', tags: ['Beach', 'Promenade', 'Football']),
  Place(id: 'selaron_steps_rio_de_janeiro', name: 'Selarón Steps', city: 'Rio de Janeiro', country: 'Brazil', cat: Cat.gem, img: 'Escadaria_Selarón', rating: 4.6, reviews: 9700, blurb: '215 steps covered in tiles from over 60 countries.', tags: ['Mosaic', 'Steps', 'Art']),
  Place(id: 'pelourinho_salvador', name: 'Pelourinho', city: 'Salvador', country: 'Brazil', cat: Cat.historical, img: 'Pelourinho', rating: 4.6, reviews: 5900, blurb: 'Pastel colonial streets alive with drums and capoeira.', tags: ['Colonial', 'UNESCO', 'Music']),
  Place(id: 'confeitaria_colombo_rio_de_janeiro', name: 'Confeitaria Colombo', city: 'Rio de Janeiro', country: 'Brazil', cat: Cat.restaurant, img: 'Confeitaria_Colombo', rating: 4.6, reviews: 7100, blurb: 'A belle-époque café of mirrors and stained glass.', price: '\$\$', tags: ['Belle Époque', 'Pastries', 'Since 1894']),
  Place(id: 'copacabana_palace_rio_de_janeiro', name: 'Copacabana Palace', city: 'Rio de Janeiro', country: 'Brazil', cat: Cat.stay, img: 'Copacabana_Palace', rating: 4.8, reviews: 4300, blurb: 'The glamorous 1923 hotel facing Copacabana beach.', price: '\$\$\$\$', tags: ['Beachfront', 'Art deco', 'Iconic']),
  Place(id: 'fernando_de_noronha_fernando_de_noronha', name: 'Fernando de Noronha', city: 'Fernando de Noronha', country: 'Brazil', cat: Cat.gem, img: 'Fernando_de_Noronha', rating: 4.9, reviews: 2300, blurb: 'A protected island with some of Brazil\'s most beautiful beaches.', price: '\$\$\$', tags: ['Island', 'Dolphins', 'Beaches']),
  Place(id: 'cenote_ik_kil_yucatan', name: 'Cenote Ik Kil', city: 'Yucatán', country: 'Mexico', cat: Cat.gem, img: 'Ik_Kil', rating: 4.6, reviews: 9900, blurb: 'A sinkhole pool with hanging vines, near Chichén Itzá.', price: '\$', tags: ['Cenote', 'Swimming', 'Vines']),
  Place(id: 'frida_kahlo_museum_mexico_city', name: 'Frida Kahlo Museum', city: 'Mexico City', country: 'Mexico', cat: Cat.attraction, img: 'Frida_Kahlo_Museum', rating: 4.6, reviews: 10400, blurb: 'Frida\'s cobalt-blue house in Coyoacán. Book tickets ahead.', price: '\$\$', tags: ['Blue House', 'Art', 'Coyoacán']),
  Place(id: 'palacio_de_bellas_artes_mexico_city', name: 'Palacio de Bellas Artes', city: 'Mexico City', country: 'Mexico', cat: Cat.historical, img: 'Palacio_de_Bellas_Artes', rating: 4.8, reviews: 12600, blurb: 'An art-nouveau palace with murals by Rivera and Orozco.', price: '\$', tags: ['Art nouveau', 'Murals', 'Ballet']),
  Place(id: 'hierve_el_agua_oaxaca', name: 'Hierve el Agua', city: 'Oaxaca', country: 'Mexico', cat: Cat.gem, img: 'Hierve_el_Agua', rating: 4.6, reviews: 4300, blurb: 'Mineral pools on the edge of petrified waterfalls.', price: '\$', tags: ['Petrified waterfall', 'Pools', 'Views']),
  Place(id: 'guanajuato_guanajuato', name: 'Guanajuato', city: 'Guanajuato', country: 'Mexico', cat: Cat.gem, img: 'Guanajuato_City', rating: 4.7, reviews: 5400, blurb: 'A rainbow colonial city with roads that run through tunnels.', tags: ['Colourful', 'Tunnels', 'Colonial']),
  Place(id: 'pujol_mexico_city', name: 'Pujol', city: 'Mexico City', country: 'Mexico', cat: Cat.restaurant, img: 'Pujol_(restaurant)', rating: 4.7, reviews: 3300, blurb: 'Enrique Olvera\'s flagship, famous for its aged mole madre.', price: '\$\$\$\$', tags: ['Fine dining', 'Mole madre', 'Tasting menu']),
  Place(id: 'rosewood_san_miguel_de_allende_san_miguel_de_allende', name: 'Rosewood San Miguel de Allende', city: 'San Miguel de Allende', country: 'Mexico', cat: Cat.stay, img: 'San_Miguel_de_Allende', rating: 4.8, reviews: 1700, blurb: 'Colonial luxury with a rooftop facing the pink Parroquia.', price: '\$\$\$\$', tags: ['Colonial', 'Rooftop', 'Spa']),
  Place(id: 'moraine_lake_banff', name: 'Moraine Lake', city: 'Banff', country: 'Canada', cat: Cat.attraction, img: 'Moraine_Lake', rating: 4.9, reviews: 11800, blurb: 'Ten peaks around an impossibly blue glacial lake.', tags: ['Glacier lake', 'Rockies', 'Sunrise']),
  Place(id: 'old_quebec_quebec_city', name: 'Old Quebec', city: 'Quebec City', country: 'Canada', cat: Cat.historical, img: 'Old_Quebec', rating: 4.8, reviews: 9900, blurb: 'North America\'s only walled city north of Mexico.', tags: ['UNESCO', 'Walled city', 'French']),
  Place(id: 'chateau_frontenac_quebec_city', name: 'Château Frontenac', city: 'Quebec City', country: 'Canada', cat: Cat.stay, img: 'Château_Frontenac', rating: 4.7, reviews: 7100, blurb: 'The castle hotel overlooking the St. Lawrence.', price: '\$\$\$', tags: ['Castle hotel', 'River views', 'Iconic']),
  Place(id: 'stanley_park_vancouver', name: 'Stanley Park', city: 'Vancouver', country: 'Canada', cat: Cat.attraction, img: 'Stanley_Park', rating: 4.8, reviews: 13300, blurb: 'Cycle the 10 km seawall between forest and ocean.', tags: ['Seawall', 'Cycling', 'Totems']),
  Place(id: 'granville_island_market_vancouver', name: 'Granville Island Market', city: 'Vancouver', country: 'Canada', cat: Cat.restaurant, img: 'Granville_Island', rating: 4.6, reviews: 9400, blurb: 'A bustling public market under the bridge, full of fresh seafood.', price: '\$\$', tags: ['Market', 'Seafood', 'Waterfront']),
  Place(id: 'schwartz_s_montreal', name: 'Schwartz\'s', city: 'Montreal', country: 'Canada', cat: Cat.restaurant, img: 'Schwartz\'s', rating: 4.5, reviews: 8400, blurb: 'Montreal smoked meat on rye since 1928.', price: '\$', tags: ['Smoked meat', 'Since 1928', 'Deli']),
  Place(id: 'fairmont_banff_springs_banff', name: 'Fairmont Banff Springs', city: 'Banff', country: 'Canada', cat: Cat.stay, img: 'Banff_Springs_Hotel', rating: 4.7, reviews: 5600, blurb: 'The Castle in the Rockies, overlooking the Bow Valley.', price: '\$\$\$', tags: ['Castle in the Rockies', 'Spa', 'Views']),
  Place(id: 'peggy_s_cove_halifax', name: 'Peggy\'s Cove', city: 'Halifax', country: 'Canada', cat: Cat.gem, img: 'Peggys_Cove', rating: 4.6, reviews: 5400, blurb: 'A tiny fishing village with Canada\'s most photographed lighthouse.', tags: ['Lighthouse', 'Fishing village', 'Coast']),
  Place(id: 'uluru_uluru', name: 'Uluru', city: 'Uluru', country: 'Australia', cat: Cat.attraction, img: 'Uluru', rating: 4.9, reviews: 9300, blurb: 'The sacred red monolith at the heart of Australia.', price: '\$\$', tags: ['Sacred', 'Sunset', 'Outback']),
  Place(id: 'twelve_apostles_great_ocean_road', name: 'Twelve Apostles', city: 'Great Ocean Road', country: 'Australia', cat: Cat.attraction, img: 'The_Twelve_Apostles_(Victoria)', rating: 4.7, reviews: 10800, blurb: 'Limestone sea stacks on the Great Ocean Road.', tags: ['Coast', 'Sea stacks', 'Road trip']),
  Place(id: 'bondi_beach_sydney', name: 'Bondi Beach', city: 'Sydney', country: 'Australia', cat: Cat.attraction, img: 'Bondi_Beach', rating: 4.6, reviews: 14200, blurb: 'Surf, the Icebergs pool and the coastal walk to Coogee.', tags: ['Surf', 'Coastal walk', 'Icebergs']),
  Place(id: 'whitehaven_beach_whitsundays', name: 'Whitehaven Beach', city: 'Whitsundays', country: 'Australia', cat: Cat.gem, img: 'Whitehaven_Beach', rating: 4.9, reviews: 5100, blurb: 'Pure-white silica sand and swirling turquoise water at Hill Inlet.', price: '\$\$', tags: ['Silica sand', 'Sailing', 'Hill Inlet']),
  Place(id: 'hosier_lane_melbourne', name: 'Hosier Lane', city: 'Melbourne', country: 'Australia', cat: Cat.gem, img: 'Hosier_Lane', rating: 4.4, reviews: 5900, blurb: 'Melbourne\'s graffiti laneway, lined with small cafés.', tags: ['Street art', 'Laneways', 'Coffee']),
  Place(id: 'queen_victoria_market_melbourne', name: 'Queen Victoria Market', city: 'Melbourne', country: 'Australia', cat: Cat.restaurant, img: 'Queen_Victoria_Market', rating: 4.5, reviews: 10100, blurb: 'A giant historic market. Get the hot jam doughnuts.', price: '\$', tags: ['Market', 'Night market', 'Doughnuts']),
  Place(id: 'daintree_rainforest_daintree', name: 'Daintree Rainforest', city: 'Daintree', country: 'Australia', cat: Cat.gem, img: 'Daintree_Rainforest', rating: 4.8, reviews: 4600, blurb: 'The world\'s oldest rainforest meeting the Great Barrier Reef.', tags: ['Rainforest', 'Reef', 'Cassowary']),
  Place(id: 'park_hyatt_sydney_sydney', name: 'Park Hyatt Sydney', city: 'Sydney', country: 'Australia', cat: Cat.stay, img: 'Sydney_Harbour_Bridge', rating: 4.8, reviews: 2400, blurb: 'Front-row views of the Opera House across Circular Quay.', price: '\$\$\$\$', tags: ['Harbour', 'Opera House view', 'Rooftop pool']),
  Place(id: 'hobbiton_movie_set_matamata', name: 'Hobbiton Movie Set', city: 'Matamata', country: 'New Zealand', cat: Cat.attraction, img: 'Hobbiton_Movie_Set', rating: 4.8, reviews: 10600, blurb: 'The Shire from The Lord of the Rings, kept exactly as filmed.', price: '\$\$', tags: ['Film set', 'Shire', 'Tour']),
  Place(id: 'waitomo_glowworm_caves_waitomo', name: 'Waitomo Glowworm Caves', city: 'Waitomo', country: 'New Zealand', cat: Cat.gem, img: 'Waitomo_Glowworm_Caves', rating: 4.7, reviews: 7300, blurb: 'Float silently under thousands of glowing glowworms.', price: '\$\$', tags: ['Glowworms', 'Boat', 'Caves']),
  Place(id: 'tongariro_alpine_crossing_tongariro', name: 'Tongariro Alpine Crossing', city: 'Tongariro', country: 'New Zealand', cat: Cat.attraction, img: 'Tongariro_National_Park', rating: 4.9, reviews: 5100, blurb: 'A 19 km day hike past volcanoes and emerald lakes.', tags: ['Hike', 'Volcanoes', 'Emerald lakes']),
  Place(id: 'lake_tekapo_tekapo', name: 'Lake Tekapo', city: 'Tekapo', country: 'New Zealand', cat: Cat.gem, img: 'Lake_Tekapo', rating: 4.8, reviews: 5700, blurb: 'A milky-blue lake and one of the best night skies on earth.', tags: ['Stargazing', 'Lupins', 'Lake']),
  Place(id: 'fergburger_queenstown', name: 'Fergburger', city: 'Queenstown', country: 'New Zealand', cat: Cat.restaurant, img: 'Fergburger', rating: 4.6, reviews: 13200, blurb: 'Queenstown\'s legendary burgers. The queue moves fast.', price: '\$', tags: ['Burgers', 'Late night', 'Queue']),
  Place(id: 'te_puia_rotorua', name: 'Te Puia', city: 'Rotorua', country: 'New Zealand', cat: Cat.attraction, img: 'Whakarewarewa', rating: 4.6, reviews: 4900, blurb: 'Pōhutu geyser and Māori carving and weaving schools.', price: '\$\$', tags: ['Geysers', 'Māori culture', 'Kiwi']),
  Place(id: 'lauterbrunnen_lauterbrunnen', name: 'Lauterbrunnen', city: 'Lauterbrunnen', country: 'Switzerland', cat: Cat.gem, img: 'Lauterbrunnen', rating: 4.9, reviews: 7600, blurb: 'A valley of 72 waterfalls between sheer cliffs.', tags: ['Waterfalls', 'Valley', 'Alps']),
  Place(id: 'oeschinen_lake_kandersteg', name: 'Oeschinen Lake', city: 'Kandersteg', country: 'Switzerland', cat: Cat.gem, img: 'Oeschinen_Lake', rating: 4.9, reviews: 4800, blurb: 'A turquoise lake under towering cliffs above Kandersteg.', price: '\$', tags: ['Alpine lake', 'Hiking', 'Gondola']),
  Place(id: 'glacier_express_zermatt', name: 'Glacier Express', city: 'Zermatt', country: 'Switzerland', cat: Cat.attraction, img: 'Glacier_Express', rating: 4.7, reviews: 5300, blurb: 'The slowest express train in the world, across 291 bridges.', price: '\$\$\$', tags: ['Scenic train', 'Panorama', 'Alps']),
  Place(id: 'chillon_castle_montreux', name: 'Chillon Castle', city: 'Montreux', country: 'Switzerland', cat: Cat.historical, img: 'Chillon_Castle', rating: 4.7, reviews: 7900, blurb: 'A medieval water castle on Lake Geneva.', price: '\$\$', tags: ['Lake Geneva', 'Medieval', 'Byron']),
  Place(id: 'burgenstock_resort_lucerne', name: 'Bürgenstock Resort', city: 'Lucerne', country: 'Switzerland', cat: Cat.stay, img: 'Bürgenstock', rating: 4.8, reviews: 1600, blurb: 'A cliff-top resort with an infinity pool above Lake Lucerne.', price: '\$\$\$\$', tags: ['Lakeview', 'Spa', 'Cliff']),
  Place(id: 'melk_abbey_wachau', name: 'Melk Abbey', city: 'Wachau', country: 'Austria', cat: Cat.historical, img: 'Melk_Abbey', rating: 4.8, reviews: 5900, blurb: 'A golden Baroque abbey above the Danube.', price: '\$', tags: ['Baroque', 'Library', 'Danube']),
  Place(id: 'cafe_central_vienna', name: 'Café Central', city: 'Vienna', country: 'Austria', cat: Cat.restaurant, img: 'Café_Central', rating: 4.5, reviews: 10700, blurb: 'The grand Viennese coffee house where Freud and Trotsky played chess.', price: '\$\$', tags: ['Coffee house', 'Apfelstrudel', 'Historic']),
  Place(id: 'hotel_sacher_vienna', name: 'Hotel Sacher', city: 'Vienna', country: 'Austria', cat: Cat.stay, img: 'Hotel_Sacher', rating: 4.7, reviews: 6200, blurb: 'Opposite the State Opera, home of the original Sachertorte.', price: '\$\$\$\$', tags: ['Sachertorte', 'Opera', 'Classic']),
  Place(id: 'grossglockner_high_alpine_road_grossglockner', name: 'Grossglockner High Alpine Road', city: 'Grossglockner', country: 'Austria', cat: Cat.attraction, img: 'Grossglockner_High_Alpine_Road', rating: 4.8, reviews: 4100, blurb: 'A spectacular alpine road to Austria\'s highest peak.', price: '\$\$', tags: ['Road trip', 'Glacier', 'Alps']),
  Place(id: 'belvedere_vienna', name: 'Belvedere', city: 'Vienna', country: 'Austria', cat: Cat.historical, img: 'Belvedere,_Vienna', rating: 4.7, reviews: 9300, blurb: 'Baroque palaces housing Klimt\'s The Kiss.', price: '\$\$', tags: ['Klimt', 'The Kiss', 'Baroque']),
  Place(id: 'naschmarkt_vienna', name: 'Naschmarkt', city: 'Vienna', country: 'Austria', cat: Cat.restaurant, img: 'Naschmarkt', rating: 4.4, reviews: 8200, blurb: 'Vienna\'s food market with Middle Eastern, Austrian and Asian stalls.', price: '\$', tags: ['Market', 'Food stalls', 'Saturday']),
  Place(id: 'kinderdijk_kinderdijk', name: 'Kinderdijk', city: 'Kinderdijk', country: 'Netherlands', cat: Cat.gem, img: 'Kinderdijk', rating: 4.6, reviews: 5900, blurb: 'Nineteen 18th-century windmills along the polder canals.', price: '\$', tags: ['Windmills', 'UNESCO', 'Cycling']),
  Place(id: 'giethoorn_giethoorn', name: 'Giethoorn', city: 'Giethoorn', country: 'Netherlands', cat: Cat.gem, img: 'Giethoorn', rating: 4.5, reviews: 6200, blurb: 'A village with canals instead of roads. Rent a whisper boat.', tags: ['Canals', 'Village', 'Boat']),
  Place(id: 'van_gogh_museum_amsterdam', name: 'Van Gogh Museum', city: 'Amsterdam', country: 'Netherlands', cat: Cat.attraction, img: 'Van_Gogh_Museum', rating: 4.7, reviews: 17400, blurb: 'The largest collection of Van Gogh\'s paintings.', price: '\$\$', tags: ['Art', 'Sunflowers', 'Book ahead']),
  Place(id: 'zaanse_schans_zaandam', name: 'Zaanse Schans', city: 'Zaandam', country: 'Netherlands', cat: Cat.attraction, img: 'Zaanse_Schans', rating: 4.4, reviews: 9100, blurb: 'Working windmills and green wooden houses near Amsterdam.', tags: ['Windmills', 'Clogs', 'Cheese']),
  Place(id: 'pulitzer_amsterdam_amsterdam', name: 'Pulitzer Amsterdam', city: 'Amsterdam', country: 'Netherlands', cat: Cat.stay, img: 'Prinsengracht', rating: 4.7, reviews: 2100, blurb: 'Twenty-five canal houses joined into one hotel.', price: '\$\$\$\$', tags: ['Canal houses', 'Garden', 'Boat']),
  Place(id: 'benagil_cave_algarve', name: 'Benagil Cave', city: 'Algarve', country: 'Portugal', cat: Cat.gem, img: 'Benagil', rating: 4.8, reviews: 7400, blurb: 'A sea cave with a hole in its dome. Kayak in on a calm morning.', price: '\$', tags: ['Sea cave', 'Kayak', 'Algarve']),
  Place(id: 'livraria_lello_porto', name: 'Livraria Lello', city: 'Porto', country: 'Portugal', cat: Cat.gem, img: 'Livraria_Lello', rating: 4.4, reviews: 11600, blurb: 'A neo-Gothic bookshop with a red twisting staircase.', price: '\$', tags: ['Bookshop', 'Staircase', 'Book ahead']),
  Place(id: 'pasteis_de_belem_lisbon', name: 'Pastéis de Belém', city: 'Lisbon', country: 'Portugal', cat: Cat.restaurant, img: 'Pastel_de_nata', rating: 4.7, reviews: 19500, blurb: 'The original custard tarts, warm with cinnamon since 1837.', price: '\$', tags: ['Custard tarts', 'Since 1837', 'Belém']),
  Place(id: 'jeronimos_monastery_lisbon', name: 'Jerónimos Monastery', city: 'Lisbon', country: 'Portugal', cat: Cat.historical, img: 'Jerónimos_Monastery', rating: 4.7, reviews: 15100, blurb: 'A Manueline masterpiece funded by the spice trade.', price: '\$', tags: ['UNESCO', 'Manueline', 'Belém']),
  Place(id: 'douro_valley_douro', name: 'Douro Valley', city: 'Douro', country: 'Portugal', cat: Cat.attraction, img: 'Douro_Valley', rating: 4.8, reviews: 5800, blurb: 'Terraced hillsides along the river. Take the train to Pinhão.', tags: ['Terraces', 'River cruise', 'Scenery']),
  Place(id: 'pico_do_arieiro_madeira', name: 'Pico do Arieiro', city: 'Madeira', country: 'Portugal', cat: Cat.attraction, img: 'Pico_do_Arieiro', rating: 4.9, reviews: 4900, blurb: 'Madeira\'s third-highest peak and a ridge hike above the clouds.', tags: ['Above the clouds', 'Hike', 'Sunrise']),
  Place(id: 'pestana_palace_lisbon', name: 'Pestana Palace', city: 'Lisbon', country: 'Portugal', cat: Cat.stay, img: 'Pestana_Palace', rating: 4.6, reviews: 3600, blurb: 'A 19th-century palace hotel in tropical gardens.', price: '\$\$\$', tags: ['Palace', 'Gardens', 'Pool']),
  Place(id: 'krka_national_park_sibenik', name: 'Krka National Park', city: 'Šibenik', country: 'Croatia', cat: Cat.attraction, img: 'Krka_National_Park', rating: 4.7, reviews: 9300, blurb: 'Cascading waterfalls and boardwalks through the forest.', price: '\$\$', tags: ['Waterfalls', 'Boardwalks', 'Nature']),
  Place(id: 'hvar_hvar', name: 'Hvar', city: 'Hvar', country: 'Croatia', cat: Cat.gem, img: 'Hvar_(town)', rating: 4.6, reviews: 6800, blurb: 'A sunny island harbour with lavender fields and a fortress view.', tags: ['Island', 'Lavender', 'Fortress']),
  Place(id: 'rovinj_rovinj', name: 'Rovinj', city: 'Rovinj', country: 'Croatia', cat: Cat.gem, img: 'Rovinj', rating: 4.8, reviews: 5600, blurb: 'A pastel Venetian-style town on a peninsula in Istria.', tags: ['Istria', 'Pastel', 'Harbour']),
  Place(id: 'hotel_excelsior_dubrovnik_dubrovnik', name: 'Hotel Excelsior Dubrovnik', city: 'Dubrovnik', country: 'Croatia', cat: Cat.stay, img: 'Dubrovnik', rating: 4.8, reviews: 2100, blurb: 'A cliffside hotel with views back to the old town walls.', price: '\$\$\$\$', tags: ['Sea view', 'Old town view', 'Terrace']),
  Place(id: 'jokulsarlon_vatnajokull', name: 'Jökulsárlón', city: 'Vatnajökull', country: 'Iceland', cat: Cat.attraction, img: 'Jökulsárlón', rating: 4.9, reviews: 9100, blurb: 'Icebergs drifting from a glacier into a lagoon, then onto a black beach.', tags: ['Glacier lagoon', 'Icebergs', 'Diamond Beach']),
  Place(id: 'seljalandsfoss_south_coast', name: 'Seljalandsfoss', city: 'South Coast', country: 'Iceland', cat: Cat.attraction, img: 'Seljalandsfoss', rating: 4.8, reviews: 9900, blurb: 'A waterfall you can walk behind. Bring a waterproof.', tags: ['Waterfall', 'Walk behind', 'South Coast']),
  Place(id: 'ingvellir_golden_circle', name: 'Þingvellir', city: 'Golden Circle', country: 'Iceland', cat: Cat.historical, img: 'Þingvellir', rating: 4.7, reviews: 7600, blurb: 'Where two continents pull apart and the world\'s oldest parliament met.', tags: ['Rift valley', 'UNESCO', 'Snorkelling']),
  Place(id: 'reynisfjara_vik', name: 'Reynisfjara', city: 'Vík', country: 'Iceland', cat: Cat.gem, img: 'Reynisfjara', rating: 4.8, reviews: 8400, blurb: 'Black sand and basalt columns. Stay well back from the waves.', tags: ['Black sand', 'Basalt', 'Waves']),
  Place(id: 'preikestolen_stavanger', name: 'Preikestolen', city: 'Stavanger', country: 'Norway', cat: Cat.attraction, img: 'Preikestolen', rating: 4.9, reviews: 8900, blurb: 'A flat cliff 604 m above Lysefjord. A four-hour round-trip hike.', tags: ['Pulpit Rock', 'Hike', 'Fjord']),
  Place(id: 'reine_lofoten', name: 'Reine', city: 'Lofoten', country: 'Norway', cat: Cat.gem, img: 'Lofoten', rating: 4.9, reviews: 4400, blurb: 'Red cabins under dramatic peaks in the Lofoten Islands.', tags: ['Fishing village', 'Peaks', 'Arctic']),
  Place(id: 'bryggen_bergen', name: 'Bryggen', city: 'Bergen', country: 'Norway', cat: Cat.historical, img: 'Bryggen', rating: 4.6, reviews: 8100, blurb: 'Colourful Hanseatic wharf houses on Bergen\'s harbour.', tags: ['Hanseatic', 'UNESCO', 'Wharf']),
  Place(id: 'oslo_opera_house_oslo', name: 'Oslo Opera House', city: 'Oslo', country: 'Norway', cat: Cat.attraction, img: 'Oslo_Opera_House', rating: 4.7, reviews: 8800, blurb: 'Walk up the sloping marble roof into the fjord views.', tags: ['Architecture', 'Roof walk', 'Free']),
  Place(id: 'juvet_landscape_hotel_valldal', name: 'Juvet Landscape Hotel', city: 'Valldal', country: 'Norway', cat: Cat.stay, img: 'Valldal', rating: 4.8, reviews: 520, blurb: 'Glass-walled cabins on stilts above a river gorge.', price: '\$\$\$', tags: ['Glass cabins', 'Design', 'Nature']),
  Place(id: 'vasa_museum_stockholm', name: 'Vasa Museum', city: 'Stockholm', country: 'Sweden', cat: Cat.historical, img: 'Vasa_Museum', rating: 4.8, reviews: 12800, blurb: 'A 17th-century warship that sank on its maiden voyage, almost entirely intact.', price: '\$\$', tags: ['Warship', '1628', 'Museum']),
  Place(id: 'icehotel_jukkasjarvi', name: 'Icehotel', city: 'Jukkasjärvi', country: 'Sweden', cat: Cat.stay, img: 'Icehotel_(Jukkasjärvi)', rating: 4.6, reviews: 2100, blurb: 'A hotel carved fresh from river ice every winter.', price: '\$\$\$\$', tags: ['Ice', 'Aurora', 'Lapland']),
  Place(id: 'visby_gotland', name: 'Visby', city: 'Gotland', country: 'Sweden', cat: Cat.gem, img: 'Visby', rating: 4.7, reviews: 3600, blurb: 'A medieval walled town on the island of Gotland.', tags: ['Medieval walls', 'Island', 'Roses']),
  Place(id: 'ostermalms_saluhall_stockholm', name: 'Östermalms Saluhall', city: 'Stockholm', country: 'Sweden', cat: Cat.restaurant, img: 'Östermalm', rating: 4.5, reviews: 5300, blurb: 'An 1888 market hall for herring, shrimp sandwiches and meatballs.', price: '\$\$', tags: ['Food hall', 'Seafood', 'Historic']),
  Place(id: 'abisko_national_park_abisko', name: 'Abisko National Park', city: 'Abisko', country: 'Sweden', cat: Cat.attraction, img: 'Abisko_National_Park', rating: 4.8, reviews: 2400, blurb: 'One of the best places on earth to see the Northern Lights.', tags: ['Aurora', 'Arctic', 'Hiking']),
  Place(id: 'cologne_cathedral_cologne', name: 'Cologne Cathedral', city: 'Cologne', country: 'Germany', cat: Cat.historical, img: 'Cologne_Cathedral', rating: 4.8, reviews: 21300, blurb: 'A Gothic giant 632 years in the making. Climb the 533 steps.', tags: ['Gothic', 'UNESCO', 'Tower climb']),
  Place(id: 'rothenburg_ob_der_tauber_rothenburg', name: 'Rothenburg ob der Tauber', city: 'Rothenburg', country: 'Germany', cat: Cat.gem, img: 'Rothenburg_ob_der_Tauber', rating: 4.8, reviews: 8700, blurb: 'A walled medieval town that looks lifted from a fairy tale.', tags: ['Medieval', 'Walls', 'Christmas']),
  Place(id: 'heidelberg_castle_heidelberg', name: 'Heidelberg Castle', city: 'Heidelberg', country: 'Germany', cat: Cat.historical, img: 'Heidelberg_Castle', rating: 4.6, reviews: 10400, blurb: 'Red sandstone ruins above the Neckar and a romantic old town.', price: '\$', tags: ['Castle ruins', 'Old Bridge', 'River']),
  Place(id: 'bastei_bridge_saxon_switzerland', name: 'Bastei Bridge', city: 'Saxon Switzerland', country: 'Germany', cat: Cat.gem, img: 'Bastei', rating: 4.8, reviews: 6600, blurb: 'A stone bridge among sandstone towers above the Elbe.', tags: ['Rock formations', 'Bridge', 'Hike']),
  Place(id: 'east_side_gallery_berlin', name: 'East Side Gallery', city: 'Berlin', country: 'Germany', cat: Cat.attraction, img: 'East_Side_Gallery', rating: 4.5, reviews: 12100, blurb: 'The longest surviving stretch of the Berlin Wall, painted with murals.', tags: ['Berlin Wall', 'Murals', 'Free']),
  Place(id: 'viktualienmarkt_munich', name: 'Viktualienmarkt', city: 'Munich', country: 'Germany', cat: Cat.restaurant, img: 'Viktualienmarkt', rating: 4.5, reviews: 9700, blurb: 'Munich\'s open-air food market for pretzels, cheeses and fruit.', price: '\$\$', tags: ['Market', 'Bavarian', 'Outdoor']),
  Place(id: 'hotel_adlon_kempinski_berlin', name: 'Hotel Adlon Kempinski', city: 'Berlin', country: 'Germany', cat: Cat.stay, img: 'Hotel_Adlon', rating: 4.7, reviews: 5100, blurb: 'The legendary hotel beside the Brandenburg Gate.', price: '\$\$\$\$', tags: ['Brandenburg Gate', 'Historic', 'Luxury']),
  Place(id: 'old_town_square_prague', name: 'Old Town Square', city: 'Prague', country: 'Czechia', cat: Cat.attraction, img: 'Old_Town_Square', rating: 4.8, reviews: 19100, blurb: 'Gothic spires and the hourly show of the Astronomical Clock.', tags: ['Astronomical Clock', 'Square', 'Christmas']),
  Place(id: 'cesky_krumlov_cesky_krumlov', name: 'Český Krumlov', city: 'Český Krumlov', country: 'Czechia', cat: Cat.gem, img: 'Český_Krumlov', rating: 4.8, reviews: 7900, blurb: 'A Renaissance town wrapped in a bend of the Vltava.', tags: ['Castle', 'River', 'UNESCO']),
  Place(id: 'sedlec_ossuary_kutna_hora', name: 'Sedlec Ossuary', city: 'Kutná Hora', country: 'Czechia', cat: Cat.gem, img: 'Sedlec_Ossuary', rating: 4.4, reviews: 6300, blurb: 'A chapel decorated with the bones of 40,000 people.', price: '\$', tags: ['Bone chapel', 'Unusual', 'Day trip']),
  Place(id: 'fisherman_s_bastion_budapest', name: 'Fisherman\'s Bastion', city: 'Budapest', country: 'Hungary', cat: Cat.attraction, img: 'Fisherman\'s_Bastion', rating: 4.8, reviews: 14700, blurb: 'Fairy-tale turrets with the best view of Parliament.', tags: ['Views', 'Castle Hill', 'Sunrise']),
  Place(id: 'great_market_hall_budapest', name: 'Great Market Hall', city: 'Budapest', country: 'Hungary', cat: Cat.restaurant, img: 'Great_Market_Hall_(Budapest)', rating: 4.5, reviews: 10900, blurb: 'Budapest\'s grand market hall for paprika and lángos upstairs.', price: '\$', tags: ['Market', 'Lángos', 'Paprika']),
  Place(id: 'four_seasons_gresham_palace_budapest', name: 'Four Seasons Gresham Palace', city: 'Budapest', country: 'Hungary', cat: Cat.stay, img: 'Gresham_Palace', rating: 4.8, reviews: 3100, blurb: 'An Art Nouveau palace at the foot of the Chain Bridge.', price: '\$\$\$\$', tags: ['Art nouveau', 'Chain Bridge', 'Spa']),
  Place(id: 'tihany_lake_balaton', name: 'Tihany', city: 'Lake Balaton', country: 'Hungary', cat: Cat.gem, img: 'Tihany', rating: 4.7, reviews: 3400, blurb: 'A peninsula of lavender fields and an abbey above Lake Balaton.', tags: ['Lavender', 'Abbey', 'Lake']),
  Place(id: 'wieliczka_salt_mine_krakow', name: 'Wieliczka Salt Mine', city: 'Kraków', country: 'Poland', cat: Cat.attraction, img: 'Wieliczka_Salt_Mine', rating: 4.8, reviews: 13200, blurb: 'Underground chapels carved entirely from salt.', price: '\$\$', tags: ['Underground', 'UNESCO', 'Salt chapel']),
  Place(id: 'main_square_krakow_krakow', name: 'Main Square, Kraków', city: 'Kraków', country: 'Poland', cat: Cat.attraction, img: 'Main_Square,_Kraków', rating: 4.8, reviews: 15800, blurb: 'Europe\'s largest medieval square with the Cloth Hall in the middle.', tags: ['Cloth Hall', 'Square', 'Cafés']),
  Place(id: 'warsaw_old_town_warsaw', name: 'Warsaw Old Town', city: 'Warsaw', country: 'Poland', cat: Cat.historical, img: 'Warsaw_Old_Town', rating: 4.7, reviews: 11300, blurb: 'Rebuilt brick by brick after 1945 from old paintings.', tags: ['Rebuilt', 'UNESCO', 'Square']),
  Place(id: 'malbork_castle_malbork', name: 'Malbork Castle', city: 'Malbork', country: 'Poland', cat: Cat.historical, img: 'Malbork_Castle', rating: 4.8, reviews: 7100, blurb: 'The largest castle in the world by land area.', price: '\$\$', tags: ['Teutonic', 'Largest castle', 'Brick']),
  Place(id: 'zakopane_zakopane', name: 'Zakopane', city: 'Zakopane', country: 'Poland', cat: Cat.gem, img: 'Zakopane', rating: 4.6, reviews: 5800, blurb: 'Wooden villas and hikes in the Tatra Mountains.', tags: ['Tatras', 'Mountains', 'Wooden houses']),
  Place(id: 'przystanek_pierogarnia_krakow', name: 'Przystanek Pierogarnia', city: 'Kraków', country: 'Poland', cat: Cat.restaurant, img: 'Pierogi', rating: 4.6, reviews: 3200, blurb: 'A tiny counter making pierogi fresh in front of you.', price: '\$', tags: ['Pierogi', 'Cheap eats', 'Local']),
  Place(id: 'saint_basil_s_cathedral_moscow', name: 'Saint Basil\'s Cathedral', city: 'Moscow', country: 'Russia', cat: Cat.historical, img: 'Saint_Basil\'s_Cathedral', rating: 4.8, reviews: 18900, blurb: 'Swirling candy-coloured onion domes on Red Square.', price: '\$', tags: ['Onion domes', 'Red Square', 'Iconic']),
  Place(id: 'peterhof_palace_saint_petersburg', name: 'Peterhof Palace', city: 'Saint Petersburg', country: 'Russia', cat: Cat.historical, img: 'Peterhof_Palace', rating: 4.8, reviews: 11800, blurb: 'Golden fountains cascading toward the Gulf of Finland.', price: '\$\$', tags: ['Fountains', 'Gardens', 'Gulf']),
  Place(id: 'kul_sharif_mosque_kazan', name: 'Kul Sharif Mosque', city: 'Kazan', country: 'Russia', cat: Cat.historical, img: 'Qolşärif_Mosque', rating: 4.8, reviews: 6400, blurb: 'A turquoise-domed mosque inside the Kazan Kremlin.', tags: ['Mosque', 'Kazan Kremlin', 'Tatarstan']),
  Place(id: 'lake_baikal_irkutsk', name: 'Lake Baikal', city: 'Irkutsk', country: 'Russia', cat: Cat.gem, img: 'Lake_Baikal', rating: 4.9, reviews: 4700, blurb: 'The deepest, oldest lake on earth, with clear ice in winter.', tags: ['Deepest lake', 'Ice', 'Siberia']),
  Place(id: 'narikala_fortress_tbilisi', name: 'Narikala Fortress', city: 'Tbilisi', country: 'Georgia', cat: Cat.historical, img: 'Narikala', rating: 4.7, reviews: 6900, blurb: 'An ancient fortress above Tbilisi\'s sulfur baths.', tags: ['Fortress', 'Cable car', 'Views']),
  Place(id: 'mestia_svaneti', name: 'Mestia', city: 'Svaneti', country: 'Georgia', cat: Cat.gem, img: 'Mestia', rating: 4.8, reviews: 2600, blurb: 'Medieval Svan towers below the snowy peaks of the Caucasus.', tags: ['Stone towers', 'Caucasus', 'Hiking']),
  Place(id: 'sighnaghi_kakheti', name: 'Sighnaghi', city: 'Kakheti', country: 'Georgia', cat: Cat.gem, img: 'Sighnaghi', rating: 4.7, reviews: 3500, blurb: 'The city of love: a walled hilltop town over the Alazani Valley.', tags: ['Hilltop town', 'Valley views', 'Walls']),
  Place(id: 'barbarestan_tbilisi', name: 'Barbarestan', city: 'Tbilisi', country: 'Georgia', cat: Cat.restaurant, img: 'Khachapuri', rating: 4.8, reviews: 3900, blurb: 'Dishes from a 19th-century duchess\'s cookbook in a cosy cellar.', price: '\$\$', tags: ['Georgian', 'Recipes from 1874', 'Cosy']),
  Place(id: 'rooms_hotel_kazbegi_kazbegi', name: 'Rooms Hotel Kazbegi', city: 'Kazbegi', country: 'Georgia', cat: Cat.stay, img: 'Stepantsminda', rating: 4.8, reviews: 2800, blurb: 'A design hotel with a terrace facing Mount Kazbek.', price: '\$\$\$', tags: ['Mountain view', 'Terrace', 'Design']),
  Place(id: 'heydar_aliyev_center_baku', name: 'Heydar Aliyev Center', city: 'Baku', country: 'Azerbaijan', cat: Cat.attraction, img: 'Heydar_Aliyev_Center', rating: 4.8, reviews: 7600, blurb: 'Zaha Hadid\'s flowing white wave of a building.', price: '\$', tags: ['Zaha Hadid', 'Architecture', 'Museum']),
  Place(id: 'gobustan_gobustan', name: 'Gobustan', city: 'Gobustan', country: 'Azerbaijan', cat: Cat.historical, img: 'Gobustan_National_Park', rating: 4.6, reviews: 3100, blurb: 'Ancient rock carvings and bubbling mud volcanoes.', price: '\$', tags: ['Petroglyphs', 'Mud volcanoes', 'UNESCO']),
  Place(id: 'palace_of_shaki_khans_shaki', name: 'Palace of Shaki Khans', city: 'Shaki', country: 'Azerbaijan', cat: Cat.historical, img: 'Palace_of_Shaki_Khans', rating: 4.8, reviews: 2900, blurb: 'An 18th-century palace of shebeke stained glass.', price: '\$', tags: ['Stained glass', 'Palace', 'Mountains']),
  Place(id: 'yanar_dag_baku', name: 'Yanar Dag', city: 'Baku', country: 'Azerbaijan', cat: Cat.gem, img: 'Yanar_Dag', rating: 4.3, reviews: 3600, blurb: 'A hillside that has been burning for decades. Visit after dark.', price: '\$', tags: ['Burning hill', 'Night', 'Gas']),
  Place(id: 'firuze_baku', name: 'Firuze', city: 'Baku', country: 'Azerbaijan', cat: Cat.restaurant, img: 'Pilaf', rating: 4.6, reviews: 2700, blurb: 'Azerbaijani pilaf, dolma and qutab in a cellar near Fountain Square.', price: '\$\$', halal: true, tags: ['Halal', 'Azerbaijani', 'Old City']),
  Place(id: 'fairmont_baku_flame_towers_baku', name: 'Fairmont Baku Flame Towers', city: 'Baku', country: 'Azerbaijan', cat: Cat.stay, img: 'Flame_Towers', rating: 4.7, reviews: 2300, blurb: 'A hotel inside the Flame Towers, high above the Caspian.', price: '\$\$\$', tags: ['Skyline', 'Caspian views', 'Luxury']),
  Place(id: 'shah_i_zinda_samarkand', name: 'Shah-i-Zinda', city: 'Samarkand', country: 'Uzbekistan', cat: Cat.historical, img: 'Shah-i-Zinda', rating: 4.9, reviews: 4100, blurb: 'An avenue of mausoleums in every shade of blue.', price: '\$', tags: ['Blue tiles', 'Necropolis', 'Timurid']),
  Place(id: 'bibi_khanym_mosque_samarkand', name: 'Bibi-Khanym Mosque', city: 'Samarkand', country: 'Uzbekistan', cat: Cat.historical, img: 'Bibi-Khanym_Mosque', rating: 4.7, reviews: 3300, blurb: 'Timur\'s colossal mosque with turquoise domes.', price: '\$', tags: ['Mosque', 'Timur', 'Domes']),
  Place(id: 'itchan_kala_khiva', name: 'Itchan Kala', city: 'Khiva', country: 'Uzbekistan', cat: Cat.historical, img: 'Itchan_Kala', rating: 4.8, reviews: 3600, blurb: 'A complete walled Silk Road city of mud-brick and minarets.', price: '\$', tags: ['Walled city', 'UNESCO', 'Minarets']),
  Place(id: 'lyab_i_hauz_bukhara', name: 'Lyab-i Hauz', city: 'Bukhara', country: 'Uzbekistan', cat: Cat.gem, img: 'Lyab-i_Hauz', rating: 4.7, reviews: 2800, blurb: 'A shaded pool square where Bukhara gathers for tea in the evening.', tags: ['Pool', 'Tea house', 'Evenings']),
  Place(id: 'central_asian_plov_centre_tashkent', name: 'Central Asian Plov Centre', city: 'Tashkent', country: 'Uzbekistan', cat: Cat.restaurant, img: 'Plov', rating: 4.7, reviews: 5900, blurb: 'Giant cauldrons of plov served until they run out, usually by early afternoon.', price: '\$', halal: true, tags: ['Halal', 'Plov', 'Lunch only']),
  Place(id: 'chorsu_bazaar_tashkent', name: 'Chorsu Bazaar', city: 'Tashkent', country: 'Uzbekistan', cat: Cat.restaurant, img: 'Chorsu_Bazaar', rating: 4.5, reviews: 4800, blurb: 'A great blue-domed bazaar of bread, spices and fresh samsa.', price: '\$', halal: true, tags: ['Halal', 'Market', 'Samsa']),
  Place(id: 'charyn_canyon_almaty', name: 'Charyn Canyon', city: 'Almaty', country: 'Kazakhstan', cat: Cat.gem, img: 'Charyn_Canyon', rating: 4.8, reviews: 3800, blurb: 'The Valley of Castles, a red canyon east of Almaty.', price: '\$', tags: ['Canyon', 'Valley of Castles', 'Day trip']),
  Place(id: 'kolsai_lakes_almaty', name: 'Kolsai Lakes', city: 'Almaty', country: 'Kazakhstan', cat: Cat.gem, img: 'Kolsay_Lakes_National_Park', rating: 4.8, reviews: 2400, blurb: 'Three alpine lakes in the Tian Shan pine forests.', price: '\$', tags: ['Mountain lakes', 'Hiking', 'Pine forest']),
  Place(id: 'medeu_almaty', name: 'Medeu', city: 'Almaty', country: 'Kazakhstan', cat: Cat.attraction, img: 'Medeu', rating: 4.6, reviews: 4100, blurb: 'A high-altitude outdoor ice rink below the Shymbulak ski resort.', price: '\$', tags: ['Ice rink', 'Mountains', 'Shymbulak']),
  Place(id: 'green_bazaar_almaty', name: 'Green Bazaar', city: 'Almaty', country: 'Kazakhstan', cat: Cat.restaurant, img: 'Almaty', rating: 4.5, reviews: 5200, blurb: 'Almaty\'s main market for dried fruit, horse-meat sausage and Korean salads.', price: '\$', halal: true, tags: ['Halal', 'Market', 'Dried fruit']),
  Place(id: 'issyk_kul_cholpon_ata', name: 'Issyk-Kul', city: 'Cholpon-Ata', country: 'Kyrgyzstan', cat: Cat.attraction, img: 'Issyk-Kul', rating: 4.7, reviews: 3700, blurb: 'A vast high-altitude lake that never freezes, ringed by peaks.', tags: ['Lake', 'Mountains', 'Beaches']),
  Place(id: 'song_kul_naryn', name: 'Song-Kul', city: 'Naryn', country: 'Kyrgyzstan', cat: Cat.gem, img: 'Song_Kol', rating: 4.9, reviews: 1300, blurb: 'Stay in a nomad yurt by an alpine lake at 3,000 m.', price: '\$\$', tags: ['Yurts', 'Horses', 'Alpine lake']),
  Place(id: 'ala_archa_national_park_bishkek', name: 'Ala Archa National Park', city: 'Bishkek', country: 'Kyrgyzstan', cat: Cat.attraction, img: 'Ala_Archa_National_Park', rating: 4.7, reviews: 2600, blurb: 'Glacier hikes less than an hour from Bishkek.', price: '\$', tags: ['Hiking', 'Glaciers', 'Day trip']),
  Place(id: 'burana_tower_tokmok', name: 'Burana Tower', city: 'Tokmok', country: 'Kyrgyzstan', cat: Cat.historical, img: 'Burana_Tower', rating: 4.4, reviews: 1900, blurb: 'An 11th-century minaret among ancient stone balbals.', price: '\$', tags: ['Minaret', 'Silk Road', 'Balbals']),
  Place(id: 'faisal_mosque_islamabad', name: 'Faisal Mosque', city: 'Islamabad', country: 'Pakistan', cat: Cat.historical, img: 'Faisal_Mosque', rating: 4.8, reviews: 9800, blurb: 'A tent-like modern mosque at the foot of the Margalla Hills.', tags: ['Mosque', 'Margalla Hills', 'Modern']),
  Place(id: 'lahore_fort_lahore', name: 'Lahore Fort', city: 'Lahore', country: 'Pakistan', cat: Cat.historical, img: 'Lahore_Fort', rating: 4.7, reviews: 8400, blurb: 'Mughal palaces and the mirrored Sheesh Mahal.', price: '\$', tags: ['Mughal', 'UNESCO', 'Sheesh Mahal']),
  Place(id: 'wazir_khan_mosque_lahore', name: 'Wazir Khan Mosque', city: 'Lahore', country: 'Pakistan', cat: Cat.historical, img: 'Wazir_Khan_Mosque', rating: 4.8, reviews: 4900, blurb: 'The most ornately decorated Mughal-era mosque.', tags: ['Tilework', 'Mughal', 'Old city']),
  Place(id: 'fairy_meadows_gilgit_baltistan', name: 'Fairy Meadows', city: 'Gilgit-Baltistan', country: 'Pakistan', cat: Cat.gem, img: 'Fairy_Meadows_National_Park', rating: 4.9, reviews: 3100, blurb: 'An alpine meadow facing the face of Nanga Parbat.', tags: ['Nanga Parbat', 'Meadows', 'Trek']),
  Place(id: 'attabad_lake_hunza', name: 'Attabad Lake', city: 'Hunza', country: 'Pakistan', cat: Cat.gem, img: 'Attabad_Lake', rating: 4.8, reviews: 4200, blurb: 'A turquoise lake formed by a 2010 landslide on the Karakoram Highway.', tags: ['Turquoise lake', 'Boating', 'Karakoram']),
  Place(id: 'baltit_fort_hunza', name: 'Baltit Fort', city: 'Hunza', country: 'Pakistan', cat: Cat.historical, img: 'Baltit_Fort', rating: 4.7, reviews: 2800, blurb: 'A 700-year-old fort above Karimabad and the Hunza Valley.', price: '\$', tags: ['Fort', 'Karimabad', 'Views']),
  Place(id: 'fort_road_food_street_lahore', name: 'Fort Road Food Street', city: 'Lahore', country: 'Pakistan', cat: Cat.restaurant, img: 'Fort_Road_Food_Street', rating: 4.6, reviews: 5200, blurb: 'Rooftop dinners facing the floodlit Badshahi Mosque.', price: '\$\$', halal: true, tags: ['Halal', 'Rooftop', 'Badshahi views']),
  Place(id: 'shangrila_resort_skardu', name: 'Shangrila Resort', city: 'Skardu', country: 'Pakistan', cat: Cat.stay, img: 'Lower_Kachura_Lake', rating: 4.6, reviews: 1900, blurb: 'Red-roofed chalets around Lower Kachura Lake.', price: '\$\$\$', tags: ['Lakeside', 'Mountains', 'Gardens']),
  Place(id: 'phewa_lake_pokhara', name: 'Phewa Lake', city: 'Pokhara', country: 'Nepal', cat: Cat.attraction, img: 'Phewa_Lake', rating: 4.7, reviews: 7100, blurb: 'Paddle across with the Annapurna range reflected in the water.', tags: ['Lake', 'Boating', 'Annapurna views']),
  Place(id: 'bhaktapur_durbar_square_bhaktapur', name: 'Bhaktapur Durbar Square', city: 'Bhaktapur', country: 'Nepal', cat: Cat.historical, img: 'Bhaktapur_Durbar_Square', rating: 4.8, reviews: 5900, blurb: 'Newari temples and potters\' squares in a living medieval city.', price: '\$\$', tags: ['Newari', 'UNESCO', 'Pottery']),
  Place(id: 'chitwan_national_park_chitwan', name: 'Chitwan National Park', city: 'Chitwan', country: 'Nepal', cat: Cat.attraction, img: 'Chitwan_National_Park', rating: 4.7, reviews: 4300, blurb: 'Jungle safaris for one-horned rhinos and tigers.', price: '\$\$', tags: ['Rhinos', 'Jungle safari', 'Tigers']),
  Place(id: 'swayambhunath_kathmandu', name: 'Swayambhunath', city: 'Kathmandu', country: 'Nepal', cat: Cat.historical, img: 'Swayambhunath', rating: 4.7, reviews: 6600, blurb: 'The Monkey Temple stupa overlooking the Kathmandu Valley.', price: '\$', tags: ['Monkey Temple', 'Stupa', 'Views']),
  Place(id: 'poon_hill_ghorepani', name: 'Poon Hill', city: 'Ghorepani', country: 'Nepal', cat: Cat.gem, img: 'Poon_Hill', rating: 4.8, reviews: 2900, blurb: 'A short trek ending in a Himalayan sunrise.', tags: ['Sunrise', 'Trek', 'Annapurna']),
  Place(id: 'dwarika_s_hotel_kathmandu', name: 'Dwarika\'s Hotel', city: 'Kathmandu', country: 'Nepal', cat: Cat.stay, img: 'Dwarika\'s_Hotel', rating: 4.8, reviews: 2300, blurb: 'A heritage hotel built from salvaged Newari woodwork.', price: '\$\$\$', tags: ['Newari heritage', 'Courtyards', 'Spa']),
  Place(id: 'galle_fort_galle', name: 'Galle Fort', city: 'Galle', country: 'Sri Lanka', cat: Cat.historical, img: 'Galle_Fort', rating: 4.7, reviews: 7600, blurb: 'A Dutch-era fort town. Walk the ramparts at sunset.', tags: ['UNESCO', 'Ramparts', 'Sunset']),
  Place(id: 'yala_national_park_yala', name: 'Yala National Park', city: 'Yala', country: 'Sri Lanka', cat: Cat.attraction, img: 'Yala_National_Park', rating: 4.6, reviews: 5100, blurb: 'The world\'s highest density of leopards.', price: '\$\$', tags: ['Leopards', 'Safari', 'Elephants']),
  Place(id: 'mirissa_mirissa', name: 'Mirissa', city: 'Mirissa', country: 'Sri Lanka', cat: Cat.gem, img: 'Mirissa', rating: 4.6, reviews: 4600, blurb: 'A palm beach town and blue whale watching between November and April.', tags: ['Beach', 'Whale watching', 'Surf']),
  Place(id: 'dambulla_cave_temple_dambulla', name: 'Dambulla Cave Temple', city: 'Dambulla', country: 'Sri Lanka', cat: Cat.historical, img: 'Dambulla_cave_temple', rating: 4.7, reviews: 4900, blurb: 'Five caves filled with Buddha statues and murals.', price: '\$', tags: ['Cave temple', 'Buddhas', 'UNESCO']),
  Place(id: 'adam_s_peak_nallathanni', name: 'Adam\'s Peak', city: 'Nallathanni', country: 'Sri Lanka', cat: Cat.attraction, img: 'Adam\'s_Peak', rating: 4.8, reviews: 3800, blurb: 'A night pilgrimage climb to watch sunrise from the summit.', tags: ['Pilgrimage', 'Night climb', 'Sunrise']),
  Place(id: 'ministry_of_crab_colombo', name: 'Ministry of Crab', city: 'Colombo', country: 'Sri Lanka', cat: Cat.restaurant, img: 'Colombo', rating: 4.6, reviews: 5600, blurb: 'Giant lagoon crabs in a 400-year-old Dutch hospital.', price: '\$\$\$', tags: ['Crab', 'Dutch Hospital', 'Seafood']),
  Place(id: 'amangalla_galle', name: 'Amangalla', city: 'Galle', country: 'Sri Lanka', cat: Cat.stay, img: 'Galle', rating: 4.8, reviews: 820, blurb: 'A 17th-century building inside Galle Fort, now a quiet hotel.', price: '\$\$\$\$', tags: ['Colonial', 'Fort', 'Heritage']),
  Place(id: 'rasdhoo_alif_alif_atoll', name: 'Rasdhoo', city: 'Alif Alif Atoll', country: 'Maldives', cat: Cat.gem, img: 'Rasdhoo', rating: 4.6, reviews: 1800, blurb: 'A friendly local island famous for dawn dives with hammerhead sharks.', price: '\$\$', tags: ['Local island', 'Hammerheads', 'Diving']),
  Place(id: 'ithaa_undersea_restaurant_alif_dhaal_atoll', name: 'Ithaa Undersea Restaurant', city: 'Alif Dhaal Atoll', country: 'Maldives', cat: Cat.restaurant, img: 'Ithaa', rating: 4.7, reviews: 1700, blurb: 'Dine five metres below the surface surrounded by reef fish.', price: '\$\$\$\$', tags: ['Underwater', 'Fine dining', 'Unique']),
  Place(id: 'male_friday_mosque_male', name: 'Malé Friday Mosque', city: 'Malé', country: 'Maldives', cat: Cat.historical, img: 'Malé_Friday_Mosque', rating: 4.6, reviews: 1300, blurb: 'A 1658 mosque built from carved coral stone.', tags: ['Coral stone', 'Mosque', '1658']),
  Place(id: 'soneva_fushi_baa_atoll', name: 'Soneva Fushi', city: 'Baa Atoll', country: 'Maldives', cat: Cat.stay, img: 'Baa_Atoll', rating: 4.9, reviews: 1100, blurb: 'A barefoot jungle resort in a UNESCO biosphere reserve.', price: '\$\$\$\$', tags: ['Barefoot luxury', 'Villas', 'Biosphere']),
  Place(id: 'tiger_s_nest_paro', name: 'Tiger\'s Nest', city: 'Paro', country: 'Bhutan', cat: Cat.historical, img: 'Paro_Taktsang', rating: 4.9, reviews: 5600, blurb: 'A monastery clinging to a cliff 900 m above the valley.', price: '\$', tags: ['Cliff monastery', 'Hike', 'Sacred']),
  Place(id: 'punakha_dzong_punakha', name: 'Punakha Dzong', city: 'Punakha', country: 'Bhutan', cat: Cat.historical, img: 'Punakha_Dzong', rating: 4.8, reviews: 2300, blurb: 'A fortress-monastery at the meeting of two rivers.', price: '\$', tags: ['Fortress', 'Rivers', 'Jacarandas']),
  Place(id: 'dochula_pass_thimphu', name: 'Dochula Pass', city: 'Thimphu', country: 'Bhutan', cat: Cat.gem, img: 'Dochula_Pass', rating: 4.7, reviews: 1700, blurb: '108 memorial stupas with views of the Himalaya.', tags: ['108 stupas', 'Himalaya', 'Views']),
  Place(id: 'kuang_si_falls_luang_prabang', name: 'Kuang Si Falls', city: 'Luang Prabang', country: 'Laos', cat: Cat.gem, img: 'Kuang_Si_Falls', rating: 4.8, reviews: 7300, blurb: 'Turquoise tiered pools in the jungle. Swim in the lower pools.', price: '\$', tags: ['Turquoise pools', 'Waterfall', 'Swimming']),
  Place(id: 'luang_prabang_luang_prabang', name: 'Luang Prabang', city: 'Luang Prabang', country: 'Laos', cat: Cat.historical, img: 'Luang_Prabang', rating: 4.8, reviews: 5900, blurb: 'Golden temples and French villas where the Mekong meets the Nam Khan.', tags: ['UNESCO', 'Alms giving', 'Temples']),
  Place(id: 'vang_vieng_vang_vieng', name: 'Vang Vieng', city: 'Vang Vieng', country: 'Laos', cat: Cat.attraction, img: 'Vang_Vieng', rating: 4.5, reviews: 4400, blurb: 'Limestone karsts, lagoons and balloon rides.', tags: ['Karst', 'Hot-air balloon', 'River']),
  Place(id: 'taipei_101_taipei', name: 'Taipei 101', city: 'Taipei', country: 'Taiwan', cat: Cat.attraction, img: 'Taipei_101', rating: 4.7, reviews: 12100, blurb: 'Ride one of the world\'s fastest elevators to the observatory.', price: '\$\$', tags: ['Skyscraper', 'Views', 'Damper']),
  Place(id: 'jiufen_new_taipei', name: 'Jiufen', city: 'New Taipei', country: 'Taiwan', cat: Cat.gem, img: 'Jiufen', rating: 4.5, reviews: 8100, blurb: 'Lantern-lit teahouses on a mountainside above the sea.', tags: ['Teahouses', 'Lanterns', 'Mountain town']),
  Place(id: 'taroko_gorge_hualien', name: 'Taroko Gorge', city: 'Hualien', country: 'Taiwan', cat: Cat.attraction, img: 'Taroko_National_Park', rating: 4.8, reviews: 7300, blurb: 'A marble canyon carved by a turquoise river.', tags: ['Marble gorge', 'Hiking', 'Nature']),
  Place(id: 'shilin_night_market_taipei', name: 'Shilin Night Market', city: 'Taipei', country: 'Taiwan', cat: Cat.restaurant, img: 'Shilin_Night_Market', rating: 4.4, reviews: 12600, blurb: 'Taipei\'s biggest night market. Try the giant fried chicken.', price: '\$', tags: ['Night market', 'Street food', 'Bubble tea']),
  Place(id: 'national_palace_museum_taipei', name: 'National Palace Museum', city: 'Taipei', country: 'Taiwan', cat: Cat.historical, img: 'National_Palace_Museum', rating: 4.7, reviews: 8900, blurb: 'Nearly 700,000 imperial Chinese treasures, including the jade cabbage.', price: '\$', tags: ['Imperial treasures', 'Jade', 'Museum']),
  Place(id: 'banaue_rice_terraces_banaue', name: 'Banaue Rice Terraces', city: 'Banaue', country: 'Philippines', cat: Cat.historical, img: 'Banaue_Rice_Terraces', rating: 4.7, reviews: 3900, blurb: 'Two-thousand-year-old terraces carved into the mountains.', tags: ['Terraces', 'Ifugao', 'Hiking']),
  Place(id: 'siargao_siargao', name: 'Siargao', city: 'Siargao', country: 'Philippines', cat: Cat.gem, img: 'Siargao', rating: 4.8, reviews: 4600, blurb: 'The surfing capital of the Philippines, with palm-lined roads.', tags: ['Surf', 'Island', 'Cloud 9']),
  Place(id: 'intramuros_manila', name: 'Intramuros', city: 'Manila', country: 'Philippines', cat: Cat.historical, img: 'Intramuros', rating: 4.5, reviews: 6700, blurb: 'Manila\'s Spanish walled city, with San Agustín Church.', tags: ['Walled city', 'Spanish colonial', 'Churches']),
  Place(id: 'kawasan_falls_cebu', name: 'Kawasan Falls', city: 'Cebu', country: 'Philippines', cat: Cat.gem, img: 'Kawasan_Falls', rating: 4.7, reviews: 5100, blurb: 'Jump and swim through a turquoise canyon to the falls.', price: '\$', tags: ['Canyoneering', 'Turquoise', 'Waterfall']),
  Place(id: 'boracay_boracay', name: 'Boracay', city: 'Boracay', country: 'Philippines', cat: Cat.attraction, img: 'Boracay', rating: 4.7, reviews: 10200, blurb: 'Powdery White Beach and sunset paraw sailing.', tags: ['White Beach', 'Sunset', 'Sailing']),
  Place(id: 'amanpulo_palawan', name: 'Amanpulo', city: 'Palawan', country: 'Philippines', cat: Cat.stay, img: 'Pamalican', rating: 4.9, reviews: 520, blurb: 'Casitas on a private island ringed by reef.', price: '\$\$\$\$', tags: ['Private island', 'Casitas', 'Reef']),
  Place(id: 'katara_cultural_village_doha', name: 'Katara Cultural Village', city: 'Doha', country: 'Qatar', cat: Cat.attraction, img: 'Katara_Cultural_Village', rating: 4.6, reviews: 6900, blurb: 'An arts village with amphitheatre, pigeon towers and beach.', tags: ['Amphitheatre', 'Mosques', 'Beach']),
  Place(id: 'national_museum_of_qatar_doha', name: 'National Museum of Qatar', city: 'Doha', country: 'Qatar', cat: Cat.historical, img: 'National_Museum_of_Qatar', rating: 4.8, reviews: 7400, blurb: 'Jean Nouvel\'s desert-rose museum telling the story of Qatar.', price: '\$', tags: ['Desert rose', 'Architecture', 'History']),
  Place(id: 'khor_al_adaid_inland_sea', name: 'Khor Al Adaid', city: 'Inland Sea', country: 'Qatar', cat: Cat.gem, img: 'Khor_Al_Adaid', rating: 4.8, reviews: 3200, blurb: 'Dunes rolling straight into the sea at the Saudi border.', price: '\$\$', tags: ['Dunes', 'Sea', '4x4']),
  Place(id: 'al_zubarah_fort_al_zubarah', name: 'Al Zubarah Fort', city: 'Al Zubarah', country: 'Qatar', cat: Cat.historical, img: 'Al_Zubarah', rating: 4.5, reviews: 1800, blurb: 'A UNESCO pearling town with a restored fort.', tags: ['UNESCO', 'Fort', 'Pearling town']),
  Place(id: 'parisa_souq_waqif_doha', name: 'Parisa Souq Waqif', city: 'Doha', country: 'Qatar', cat: Cat.restaurant, img: 'Persian_cuisine', rating: 4.7, reviews: 4300, blurb: 'Persian dishes in a dazzling hall of mirrors.', price: '\$\$\$', halal: true, tags: ['Halal', 'Persian', 'Mirrored interior']),
  Place(id: 'mandarin_oriental_doha_doha', name: 'Mandarin Oriental Doha', city: 'Doha', country: 'Qatar', cat: Cat.stay, img: 'Msheireb_Downtown_Doha', rating: 4.8, reviews: 1900, blurb: 'A modern Qatari design hotel in Msheireb Downtown.', price: '\$\$\$\$', tags: ['Msheireb', 'Rooftop pool', 'Design']),
  Place(id: 'al_fateh_grand_mosque_manama', name: 'Al Fateh Grand Mosque', city: 'Manama', country: 'Bahrain', cat: Cat.historical, img: 'Al_Fateh_Grand_Mosque', rating: 4.8, reviews: 4400, blurb: 'One of the world\'s largest mosques, with free guided tours.', tags: ['Mosque', 'Tours', 'Fibreglass dome']),
  Place(id: 'tree_of_life_sakhir', name: 'Tree of Life', city: 'Sakhir', country: 'Bahrain', cat: Cat.gem, img: 'Tree_of_Life_(Bahrain)', rating: 4.2, reviews: 2900, blurb: 'A 400-year-old tree alone in the desert with no known water source.', tags: ['Desert tree', 'Mystery', '400 years']),
  Place(id: 'bahrain_national_museum_manama', name: 'Bahrain National Museum', city: 'Manama', country: 'Bahrain', cat: Cat.attraction, img: 'Bahrain_National_Museum', rating: 4.6, reviews: 2700, blurb: '5,000 years of Bahraini history on the waterfront.', price: '\$', tags: ['Museum', 'Dilmun', 'Waterfront']),
  Place(id: 'haji_s_cafe_manama', name: 'Haji\'s Café', city: 'Manama', country: 'Bahrain', cat: Cat.restaurant, img: 'Bahraini_cuisine', rating: 4.6, reviews: 2400, blurb: 'A souq institution for balaleet and Bahraini breakfasts.', price: '\$', halal: true, tags: ['Halal', 'Bahraini breakfast', 'Souq']),
  Place(id: 'bab_al_bahrain_manama', name: 'Bab Al Bahrain', city: 'Manama', country: 'Bahrain', cat: Cat.gem, img: 'Bab_Al_Bahrain', rating: 4.4, reviews: 3200, blurb: 'The gateway into Manama Souq\'s lanes of spices and sweets.', tags: ['Souq', 'Gateway', 'Spices']),
  Place(id: 'the_ritz_carlton_bahrain_manama', name: 'The Ritz-Carlton Bahrain', city: 'Manama', country: 'Bahrain', cat: Cat.stay, img: 'Manama', rating: 4.7, reviews: 3800, blurb: 'A resort with its own island beach and lagoon.', price: '\$\$\$\$', tags: ['Private beach', 'Lagoon', 'Family']),
  Place(id: 'souq_al_mubarakiya_kuwait_city', name: 'Souq Al-Mubarakiya', city: 'Kuwait City', country: 'Kuwait', cat: Cat.restaurant, img: 'Souq_Al-Mubarakiya', rating: 4.6, reviews: 5100, blurb: 'Kuwait\'s oldest souq, full of grills, dates and saffron.', price: '\$', halal: true, tags: ['Halal', 'Souq', 'Grills']),
  Place(id: 'sheikh_jaber_al_ahmad_cultural_centre_kuwait_city', name: 'Sheikh Jaber Al-Ahmad Cultural Centre', city: 'Kuwait City', country: 'Kuwait', cat: Cat.attraction, img: 'Sheikh_Jaber_Al-Ahmad_Cultural_Centre', rating: 4.8, reviews: 2900, blurb: 'A striking opera house complex of four jewel-like halls.', price: '\$\$', tags: ['Opera', 'Architecture', 'Concerts']),
  Place(id: 'failaka_island_failaka', name: 'Failaka Island', city: 'Failaka', country: 'Kuwait', cat: Cat.gem, img: 'Failaka_Island', rating: 4.3, reviews: 1600, blurb: 'Greek ruins and quiet beaches a ferry ride from the city.', price: '\$\$', tags: ['Island', 'Ruins', 'Ferry']),
  Place(id: 'liberation_tower_kuwait_city', name: 'Liberation Tower', city: 'Kuwait City', country: 'Kuwait', cat: Cat.attraction, img: 'Liberation_Tower_(Kuwait)', rating: 4.4, reviews: 1900, blurb: 'A 372-metre telecom tower symbolising Kuwait\'s liberation.', tags: ['Skyline', 'Landmark', 'Tower']),
  Place(id: 'jumeirah_messilah_beach_kuwait_city', name: 'Jumeirah Messilah Beach', city: 'Kuwait City', country: 'Kuwait', cat: Cat.stay, img: 'Kuwait_City', rating: 4.6, reviews: 2600, blurb: 'A beach resort with pools and a big spa on the Gulf.', price: '\$\$\$', tags: ['Beach', 'Spa', 'Family']),
  Place(id: 'wadi_shab_tiwi', name: 'Wadi Shab', city: 'Tiwi', country: 'Oman', cat: Cat.gem, img: 'Tiwi,_Oman', rating: 4.8, reviews: 4900, blurb: 'Hike and swim up a turquoise wadi to a waterfall inside a cave.', price: '\$', tags: ['Wadi', 'Swimming', 'Hidden cave']),
  Place(id: 'jebel_akhdar_nizwa', name: 'Jebel Akhdar', city: 'Nizwa', country: 'Oman', cat: Cat.attraction, img: 'Jebel_Akhdar_(Oman)', rating: 4.8, reviews: 2700, blurb: 'The Green Mountain of terraced villages and rose farms.', tags: ['Mountains', 'Rose terraces', 'Villages']),
  Place(id: 'wadi_bani_khalid_sur', name: 'Wadi Bani Khalid', city: 'Sur', country: 'Oman', cat: Cat.gem, img: 'Wadi_Bani_Khalid', rating: 4.8, reviews: 4100, blurb: 'Emerald pools among palms and rocks, the easiest Omani wadi to swim in.', tags: ['Wadi', 'Swimming', 'Palm oasis']),
  Place(id: 'muttrah_souq_muscat', name: 'Muttrah Souq', city: 'Muscat', country: 'Oman', cat: Cat.attraction, img: 'Muttrah_Souq', rating: 4.5, reviews: 5600, blurb: 'Frankincense, silver and lanterns along the corniche.', tags: ['Souq', 'Frankincense', 'Corniche']),
  Place(id: 'royal_opera_house_muscat_muscat', name: 'Royal Opera House Muscat', city: 'Muscat', country: 'Oman', cat: Cat.attraction, img: 'Royal_Opera_House_Muscat', rating: 4.8, reviews: 3900, blurb: 'A white Omani-style opera house hosting world-class shows.', price: '\$\$', tags: ['Opera', 'Architecture', 'Tours']),
  Place(id: 'bahla_fort_bahla', name: 'Bahla Fort', city: 'Bahla', country: 'Oman', cat: Cat.historical, img: 'Bahla_Fort', rating: 4.6, reviews: 2200, blurb: 'A huge UNESCO mud-brick fort in the oasis.', price: '\$', tags: ['UNESCO', 'Mud-brick', 'Oasis']),
  Place(id: 'bait_al_luban_muscat', name: 'Bait Al Luban', city: 'Muscat', country: 'Oman', cat: Cat.restaurant, img: 'Omani_cuisine', rating: 4.7, reviews: 3100, blurb: 'Omani dishes like shuwa in an old building overlooking Muttrah harbour.', price: '\$\$', halal: true, tags: ['Halal', 'Omani', 'Corniche view']),
  Place(id: 'alila_jabal_akhdar_jebel_akhdar', name: 'Alila Jabal Akhdar', city: 'Jebel Akhdar', country: 'Oman', cat: Cat.stay, img: 'Al_Jabal_al_Akhdar', rating: 4.8, reviews: 1300, blurb: 'A stone resort on the edge of a canyon at 2,000 m.', price: '\$\$\$\$', tags: ['Canyon edge', 'Pool', 'Mountains']),
  Place(id: 'jeita_grotto_jeita', name: 'Jeita Grotto', city: 'Jeita', country: 'Lebanon', cat: Cat.gem, img: 'Jeita_Grotto', rating: 4.8, reviews: 6600, blurb: 'Limestone caves with an underground boat ride.', price: '\$\$', tags: ['Caves', 'Boat', 'Stalactites']),
  Place(id: 'byblos_byblos', name: 'Byblos', city: 'Byblos', country: 'Lebanon', cat: Cat.historical, img: 'Byblos', rating: 4.7, reviews: 5800, blurb: 'One of the oldest continuously inhabited cities in the world.', tags: ['Ancient port', 'UNESCO', 'Old souk']),
  Place(id: 'cedars_of_god_bsharri', name: 'Cedars of God', city: 'Bsharri', country: 'Lebanon', cat: Cat.gem, img: 'Cedars_of_God', rating: 4.7, reviews: 3200, blurb: 'An ancient grove of the cedars that appear on Lebanon\'s flag.', tags: ['Ancient cedars', 'Mountains', 'UNESCO']),
  Place(id: 'mohammad_al_amin_mosque_beirut', name: 'Mohammad Al-Amin Mosque', city: 'Beirut', country: 'Lebanon', cat: Cat.historical, img: 'Mohammad_Al-Amin_Mosque', rating: 4.8, reviews: 3600, blurb: 'A blue-domed mosque in the heart of Downtown Beirut.', tags: ['Blue domes', 'Downtown', 'Mosque']),
  Place(id: 'barbar_beirut', name: 'Barbar', city: 'Beirut', country: 'Lebanon', cat: Cat.restaurant, img: 'Shawarma', rating: 4.5, reviews: 7900, blurb: 'A Beirut institution for shawarma and manakish, open around the clock.', price: '\$', halal: true, tags: ['Halal', 'Shawarma', 'Open late']),
  Place(id: 'tawlet_beirut', name: 'Tawlet', city: 'Beirut', country: 'Lebanon', cat: Cat.restaurant, img: 'Lebanese_cuisine', rating: 4.6, reviews: 2700, blurb: 'A daily lunch cooked by women from a different Lebanese village each day.', price: '\$\$', tags: ['Home cooks', 'Lebanese', 'Lunch']),
  Place(id: 'el_jem_amphitheatre_el_jem', name: 'El Jem Amphitheatre', city: 'El Jem', country: 'Tunisia', cat: Cat.historical, img: 'Amphitheatre_of_El_Jem', rating: 4.8, reviews: 4700, blurb: 'A Roman colosseum rising out of a small town.', price: '\$', tags: ['Colosseum', 'UNESCO', 'Roman']),
  Place(id: 'great_mosque_of_kairouan_kairouan', name: 'Great Mosque of Kairouan', city: 'Kairouan', country: 'Tunisia', cat: Cat.historical, img: 'Great_Mosque_of_Kairouan', rating: 4.8, reviews: 3300, blurb: 'One of the oldest mosques in North Africa.', price: '\$', tags: ['Mosque', 'UNESCO', '670 AD']),
  Place(id: 'djerba_djerba', name: 'Djerba', city: 'Djerba', country: 'Tunisia', cat: Cat.gem, img: 'Djerba', rating: 4.6, reviews: 4900, blurb: 'A sunny island of whitewashed villages and street art in Erriadh.', tags: ['Island', 'Street art', 'Beaches']),
  Place(id: 'matmata_matmata', name: 'Matmata', city: 'Matmata', country: 'Tunisia', cat: Cat.gem, img: 'Matmata,_Tunisia', rating: 4.4, reviews: 2600, blurb: 'Underground Berber homes, one of them a famous film set.', tags: ['Troglodyte', 'Desert', 'Film set']),
  Place(id: 'medina_of_tunis_tunis', name: 'Medina of Tunis', city: 'Tunis', country: 'Tunisia', cat: Cat.historical, img: 'Medina_of_Tunis', rating: 4.6, reviews: 4300, blurb: 'A UNESCO medina of souqs, madrasas and the Zaytuna Mosque.', tags: ['Medina', 'UNESCO', 'Souqs']),
  Place(id: 'dar_el_jeld_tunis', name: 'Dar El Jeld', city: 'Tunis', country: 'Tunisia', cat: Cat.restaurant, img: 'Tunisian_cuisine', rating: 4.6, reviews: 1800, blurb: 'Refined Tunisian cooking in an old mansion in the medina.', price: '\$\$\$', halal: true, tags: ['Halal', 'Tunisian', 'Medina palace']),
  Place(id: 'notre_dame_d_afrique_algiers', name: 'Notre-Dame d\'Afrique', city: 'Algiers', country: 'Algeria', cat: Cat.historical, img: 'Notre-Dame_d\'Afrique', rating: 4.6, reviews: 2300, blurb: 'A hilltop basilica overlooking the Bay of Algiers.', tags: ['Basilica', 'Sea views', 'Hilltop']),
  Place(id: 'timgad_batna', name: 'Timgad', city: 'Batna', country: 'Algeria', cat: Cat.historical, img: 'Timgad', rating: 4.8, reviews: 1600, blurb: 'A Roman colony laid out in a perfect grid.', price: '\$', tags: ['Roman city', 'UNESCO', 'Grid']),
  Place(id: 'djemila_setif', name: 'Djémila', city: 'Sétif', country: 'Algeria', cat: Cat.historical, img: 'Djémila', rating: 4.8, reviews: 1300, blurb: 'Roman ruins on a mountain ridge.', price: '\$', tags: ['Roman ruins', 'Mountains', 'UNESCO']),
  Place(id: 'tassili_n_ajjer_djanet', name: 'Tassili n\'Ajjer', city: 'Djanet', country: 'Algeria', cat: Cat.gem, img: 'Tassili_n\'Ajjer', rating: 4.9, reviews: 900, blurb: 'A stone forest of sandstone in the Sahara with prehistoric rock art.', price: '\$\$\$', tags: ['Rock art', 'Sahara', 'Stone forest']),
  Place(id: 'ghardaia_m_zab_valley', name: 'Ghardaïa', city: 'M\'zab Valley', country: 'Algeria', cat: Cat.gem, img: 'Ghardaïa', rating: 4.6, reviews: 1100, blurb: 'Pastel hill towns of the M\'zab Valley.', tags: ['M\'zab', 'Architecture', 'Desert']),
  Place(id: 'maqam_echahid_algiers', name: 'Maqam Echahid', city: 'Algiers', country: 'Algeria', cat: Cat.attraction, img: 'Maqam_Echahid', rating: 4.5, reviews: 2600, blurb: 'Three concrete palm fronds rising above Algiers.', tags: ['Monument', 'Views', 'Landmark']),
  Place(id: 'diani_beach_diani', name: 'Diani Beach', city: 'Diani', country: 'Kenya', cat: Cat.attraction, img: 'Diani_Beach', rating: 4.7, reviews: 4900, blurb: 'White sand and coral reef on the Indian Ocean.', tags: ['Beach', 'Kitesurfing', 'Coral reef']),
  Place(id: 'lamu_old_town_lamu', name: 'Lamu Old Town', city: 'Lamu', country: 'Kenya', cat: Cat.historical, img: 'Lamu_Old_Town', rating: 4.7, reviews: 1900, blurb: 'The oldest living Swahili town, with donkeys instead of cars.', tags: ['Swahili', 'UNESCO', 'Donkeys']),
  Place(id: 'giraffe_centre_nairobi', name: 'Giraffe Centre', city: 'Nairobi', country: 'Kenya', cat: Cat.attraction, img: 'Giraffe_Centre', rating: 4.6, reviews: 5300, blurb: 'Feed endangered Rothschild\'s giraffes from a raised platform.', price: '\$', tags: ['Giraffes', 'Feeding', 'Family']),
  Place(id: 'amboseli_national_park_amboseli', name: 'Amboseli National Park', city: 'Amboseli', country: 'Kenya', cat: Cat.attraction, img: 'Mount_Kilimanjaro', rating: 4.8, reviews: 3900, blurb: 'Big-tusked elephants with Kilimanjaro behind them.', price: '\$\$', tags: ['Elephants', 'Kilimanjaro', 'Safari']),
  Place(id: 'giraffe_manor_nairobi', name: 'Giraffe Manor', city: 'Nairobi', country: 'Kenya', cat: Cat.stay, img: 'Giraffe_Manor', rating: 4.9, reviews: 1200, blurb: 'Giraffes poke their heads through the windows at breakfast.', price: '\$\$\$\$', tags: ['Giraffes at breakfast', 'Manor', 'Iconic']),
  Place(id: 'hell_s_gate_naivasha', name: 'Hell\'s Gate', city: 'Naivasha', country: 'Kenya', cat: Cat.gem, img: 'Hell\'s_Gate_National_Park', rating: 4.6, reviews: 2300, blurb: 'A park you can explore by bicycle, among zebras and gorges.', price: '\$', tags: ['Cycling safari', 'Gorge', 'Cliffs']),
  Place(id: 'mount_kilimanjaro_moshi', name: 'Mount Kilimanjaro', city: 'Moshi', country: 'Tanzania', cat: Cat.attraction, img: 'Mount_Kilimanjaro', rating: 4.9, reviews: 5700, blurb: 'Africa\'s highest peak, climbable without technical gear.', price: '\$\$\$\$', tags: ['Summit', 'Trek', 'Africa\'s highest']),
  Place(id: 'ngorongoro_crater_ngorongoro', name: 'Ngorongoro Crater', city: 'Ngorongoro', country: 'Tanzania', cat: Cat.attraction, img: 'Ngorongoro_Conservation_Area', rating: 4.9, reviews: 4600, blurb: 'A collapsed volcano full of wildlife.', price: '\$\$\$', tags: ['Crater', 'Big Five', 'Safari']),
  Place(id: 'nungwi_zanzibar', name: 'Nungwi', city: 'Zanzibar', country: 'Tanzania', cat: Cat.gem, img: 'Nungwi', rating: 4.7, reviews: 3900, blurb: 'Zanzibar\'s northern beach with sunset dhow cruises.', tags: ['Beach', 'Dhows', 'Sunset']),
  Place(id: 'forodhani_gardens_zanzibar', name: 'Forodhani Gardens', city: 'Zanzibar', country: 'Tanzania', cat: Cat.restaurant, img: 'Forodhani_Gardens', rating: 4.4, reviews: 3800, blurb: 'An evening seafront food market famous for Zanzibar pizza.', price: '\$', halal: true, tags: ['Halal', 'Night market', 'Zanzibar pizza']),
  Place(id: 'emerson_spice_zanzibar', name: 'Emerson Spice', city: 'Zanzibar', country: 'Tanzania', cat: Cat.stay, img: 'Stone_Town', rating: 4.6, reviews: 900, blurb: 'A restored merchant\'s house with a rooftop tea house.', price: '\$\$\$', tags: ['Rooftop', 'Stone Town', 'Boutique']),
  Place(id: 'cape_point_cape_town', name: 'Cape Point', city: 'Cape Town', country: 'South Africa', cat: Cat.attraction, img: 'Cape_Point', rating: 4.8, reviews: 7400, blurb: 'Cliffs and a lighthouse at the tip of the Cape Peninsula.', price: '\$\$', tags: ['Cape of Good Hope', 'Lighthouse', 'Views']),
  Place(id: 'boulders_beach_simon_s_town', name: 'Boulders Beach', city: 'Simon\'s Town', country: 'South Africa', cat: Cat.gem, img: 'Boulders_Beach', rating: 4.6, reviews: 8900, blurb: 'Swim among African penguins in a sheltered cove.', price: '\$', tags: ['Penguins', 'Beach', 'Family']),
  Place(id: 'robben_island_cape_town', name: 'Robben Island', city: 'Cape Town', country: 'South Africa', cat: Cat.historical, img: 'Robben_Island', rating: 4.6, reviews: 6100, blurb: 'Where Nelson Mandela spent 18 years, now a museum.', price: '\$\$', tags: ['Mandela', 'UNESCO', 'Ferry']),
  Place(id: 'blyde_river_canyon_mpumalanga', name: 'Blyde River Canyon', city: 'Mpumalanga', country: 'South Africa', cat: Cat.gem, img: 'Blyde_River_Canyon', rating: 4.8, reviews: 3600, blurb: 'One of the largest canyons on earth, along the Panorama Route.', tags: ['Canyon', 'Panorama Route', 'Views']),
  Place(id: 'belmond_mount_nelson_cape_town', name: 'Belmond Mount Nelson', city: 'Cape Town', country: 'South Africa', cat: Cat.stay, img: 'Belmond_Mount_Nelson_Hotel', rating: 4.7, reviews: 2900, blurb: 'The pink lady of Cape Town, in gardens below Table Mountain.', price: '\$\$\$\$', tags: ['Pink hotel', 'Gardens', 'Afternoon tea']),
  Place(id: 'v_a_waterfront_cape_town', name: 'V&A Waterfront', city: 'Cape Town', country: 'South Africa', cat: Cat.attraction, img: 'V&A_Waterfront', rating: 4.7, reviews: 13200, blurb: 'A working harbour of shops, food markets and mountain views.', tags: ['Harbour', 'Shopping', 'Food market']),
  Place(id: 'sossusvlei_namib_desert', name: 'Sossusvlei', city: 'Namib Desert', country: 'Namibia', cat: Cat.attraction, img: 'Dune_45', rating: 4.9, reviews: 3700, blurb: 'Some of the world\'s tallest red dunes. Climb Dune 45 at sunrise.', price: '\$\$', tags: ['Red dunes', 'Sunrise', 'Big Daddy']),
  Place(id: 'deadvlei_namib_desert', name: 'Deadvlei', city: 'Namib Desert', country: 'Namibia', cat: Cat.gem, img: 'Deadvlei', rating: 4.9, reviews: 3100, blurb: 'Black dead trees on a white clay pan under red dunes.', price: '\$\$', tags: ['Dead trees', 'Clay pan', 'Photography']),
  Place(id: 'etosha_national_park_etosha', name: 'Etosha National Park', city: 'Etosha', country: 'Namibia', cat: Cat.attraction, img: 'Etosha_National_Park', rating: 4.8, reviews: 2800, blurb: 'Floodlit waterholes where elephants and rhinos drink at night.', price: '\$\$', tags: ['Waterholes', 'Safari', 'Salt pan']),
  Place(id: 'volcanoes_national_park_musanze', name: 'Volcanoes National Park', city: 'Musanze', country: 'Rwanda', cat: Cat.attraction, img: 'Volcanoes_National_Park', rating: 4.9, reviews: 1700, blurb: 'Trek to sit with mountain gorillas in the bamboo forest.', price: '\$\$\$\$', tags: ['Gorillas', 'Volcanoes', 'Trekking']),
  Place(id: 'lake_kivu_gisenyi', name: 'Lake Kivu', city: 'Gisenyi', country: 'Rwanda', cat: Cat.gem, img: 'Lake_Kivu', rating: 4.6, reviews: 1100, blurb: 'A calm lake for kayaking between green islands.', tags: ['Lake', 'Kayaking', 'Islands']),
  Place(id: 'lalibela_lalibela', name: 'Lalibela', city: 'Lalibela', country: 'Ethiopia', cat: Cat.historical, img: 'Church_of_Saint_George,_Lalibela', rating: 4.9, reviews: 2300, blurb: 'Eleven churches carved down into the rock in the 12th century.', price: '\$\$', tags: ['Rock-hewn churches', 'UNESCO', 'Pilgrimage']),
  Place(id: 'simien_mountains_gondar', name: 'Simien Mountains', city: 'Gondar', country: 'Ethiopia', cat: Cat.attraction, img: 'Simien_Mountains', rating: 4.8, reviews: 1500, blurb: 'Dramatic escarpments and herds of gelada monkeys.', price: '\$\$', tags: ['Gelada monkeys', 'Trekking', 'Escarpments']),
  Place(id: 'le_morne_brabant_le_morne', name: 'Le Morne Brabant', city: 'Le Morne', country: 'Mauritius', cat: Cat.gem, img: 'Le_Morne_Brabant', rating: 4.8, reviews: 2900, blurb: 'A basalt mountain above a lagoon. Hike it for the underwater-waterfall view.', tags: ['Mountain', 'Lagoon', 'UNESCO']),
  Place(id: 'chamarel_chamarel', name: 'Chamarel', city: 'Chamarel', country: 'Mauritius', cat: Cat.gem, img: 'Chamarel', rating: 4.5, reviews: 3700, blurb: 'Dunes of seven-coloured earth and a tall waterfall.', price: '\$', tags: ['Seven-coloured earth', 'Waterfall', 'Rum']),
  Place(id: 'anse_source_d_argent_la_digue', name: 'Anse Source d\'Argent', city: 'La Digue', country: 'Seychelles', cat: Cat.attraction, img: 'Anse_Source_d\'Argent', rating: 4.9, reviews: 3900, blurb: 'Pink granite boulders and shallow water. Rent a bike on La Digue.', price: '\$', tags: ['Granite boulders', 'Beach', 'Bicycles']),
  Place(id: 'vallee_de_mai_praslin', name: 'Vallée de Mai', city: 'Praslin', country: 'Seychelles', cat: Cat.gem, img: 'Vallée_de_Mai', rating: 4.7, reviews: 2600, blurb: 'A palm forest of giant coco de mer nuts.', price: '\$\$', tags: ['Coco de mer', 'UNESCO', 'Forest']),
  Place(id: 'goree_island_dakar', name: 'Gorée Island', city: 'Dakar', country: 'Senegal', cat: Cat.historical, img: 'Gorée', rating: 4.6, reviews: 2600, blurb: 'A colourful island and memorial to the Atlantic slave trade.', price: '\$', tags: ['UNESCO', 'History', 'Ferry']),
  Place(id: 'lake_retba_dakar', name: 'Lake Retba', city: 'Dakar', country: 'Senegal', cat: Cat.gem, img: 'Lake_Retba', rating: 4.3, reviews: 1700, blurb: 'A pink salt lake where workers harvest salt by hand.', tags: ['Pink lake', 'Salt', 'Day trip']),
  Place(id: 'torres_del_paine_patagonia', name: 'Torres del Paine', city: 'Patagonia', country: 'Chile', cat: Cat.attraction, img: 'Torres_del_Paine_National_Park', rating: 4.9, reviews: 7200, blurb: 'Granite towers and the famous W Trek.', price: '\$\$', tags: ['Granite towers', 'W Trek', 'Patagonia']),
  Place(id: 'valle_de_la_luna_san_pedro_de_atacama', name: 'Valle de la Luna', city: 'San Pedro de Atacama', country: 'Chile', cat: Cat.gem, img: 'Valle_de_la_Luna_(Chile)', rating: 4.8, reviews: 4300, blurb: 'A moonscape of salt and sand in the driest desert on earth.', price: '\$', tags: ['Desert', 'Sunset', 'Moonscape']),
  Place(id: 'moai_of_easter_island_rapa_nui', name: 'Moai of Easter Island', city: 'Rapa Nui', country: 'Chile', cat: Cat.historical, img: 'Moai', rating: 4.9, reviews: 3700, blurb: 'Nearly a thousand stone giants on the world\'s most remote inhabited island.', price: '\$\$\$', tags: ['Moai', 'UNESCO', 'Remote']),
  Place(id: 'valparaiso_valparaiso', name: 'Valparaíso', city: 'Valparaíso', country: 'Chile', cat: Cat.gem, img: 'Valparaíso', rating: 4.6, reviews: 5100, blurb: 'Hills of murals and old funiculars above the Pacific.', tags: ['Street art', 'Funiculars', 'Hills']),
  Place(id: 'walled_city_of_cartagena_cartagena', name: 'Walled City of Cartagena', city: 'Cartagena', country: 'Colombia', cat: Cat.historical, img: 'Cartagena,_Colombia', rating: 4.8, reviews: 9100, blurb: 'Bougainvillea, balconies and Caribbean sunsets on the walls.', tags: ['Colonial', 'Balconies', 'Caribbean']),
  Place(id: 'cocora_valley_salento', name: 'Cocora Valley', city: 'Salento', country: 'Colombia', cat: Cat.gem, img: 'Cocora_valley', rating: 4.8, reviews: 4900, blurb: 'The world\'s tallest palm trees in misty green hills.', price: '\$', tags: ['Wax palms', 'Hiking', 'Coffee region']),
  Place(id: 'el_penon_de_guatape_guatape', name: 'El Peñón de Guatapé', city: 'Guatapé', country: 'Colombia', cat: Cat.attraction, img: 'El_Peñón_de_Guatapé', rating: 4.8, reviews: 7300, blurb: 'Climb 740 steps for views over a maze of lakes.', price: '\$', tags: ['740 steps', 'Views', 'Lakes']),
  Place(id: 'gold_museum_bogota', name: 'Gold Museum', city: 'Bogotá', country: 'Colombia', cat: Cat.attraction, img: 'Gold_Museum,_Bogotá', rating: 4.8, reviews: 6400, blurb: 'Over 55,000 pieces of pre-Columbian gold.', price: '\$', tags: ['Pre-Columbian gold', 'Museum', 'El Dorado']),
  Place(id: 'salar_de_uyuni_uyuni', name: 'Salar de Uyuni', city: 'Uyuni', country: 'Bolivia', cat: Cat.attraction, img: 'Salar_de_Uyuni', rating: 4.9, reviews: 6900, blurb: 'The world\'s largest salt flat becomes a mirror in the rainy season.', price: '\$\$', tags: ['Salt flat', 'Mirror', 'Photography']),
  Place(id: 'galapagos_islands_galapagos', name: 'Galápagos Islands', city: 'Galápagos', country: 'Ecuador', cat: Cat.attraction, img: 'Galápagos_Islands', rating: 4.9, reviews: 5900, blurb: 'Giant tortoises, sea lions and fearless wildlife.', price: '\$\$\$\$', tags: ['Wildlife', 'Darwin', 'Snorkelling']),
  Place(id: 'historic_centre_of_quito_quito', name: 'Historic Centre of Quito', city: 'Quito', country: 'Ecuador', cat: Cat.historical, img: 'Historic_Center_of_Quito', rating: 4.7, reviews: 4100, blurb: 'One of the best-preserved colonial centres in the Americas.', tags: ['UNESCO', 'Colonial', 'Churches']),
  Place(id: 'colonia_del_sacramento_colonia', name: 'Colonia del Sacramento', city: 'Colonia', country: 'Uruguay', cat: Cat.gem, img: 'Colonia_del_Sacramento', rating: 4.7, reviews: 4600, blurb: 'A cobbled colonial town on the River Plate, a ferry from Buenos Aires.', tags: ['Cobblestones', 'River', 'Day trip']),
  Place(id: 'arenal_volcano_la_fortuna', name: 'Arenal Volcano', city: 'La Fortuna', country: 'Costa Rica', cat: Cat.attraction, img: 'Arenal_Volcano', rating: 4.8, reviews: 5400, blurb: 'A perfect cone volcano with hot springs at its feet.', price: '\$', tags: ['Volcano', 'Hot springs', 'Hiking']),
  Place(id: 'monteverde_cloud_forest_monteverde', name: 'Monteverde Cloud Forest', city: 'Monteverde', country: 'Costa Rica', cat: Cat.gem, img: 'Monteverde_Cloud_Forest_Reserve', rating: 4.7, reviews: 4800, blurb: 'Hanging bridges through a misty cloud forest.', price: '\$\$', tags: ['Cloud forest', 'Hanging bridges', 'Quetzals']),
  Place(id: 'old_havana_havana', name: 'Old Havana', city: 'Havana', country: 'Cuba', cat: Cat.historical, img: 'Old_Havana', rating: 4.6, reviews: 6600, blurb: 'Colonial plazas and classic cars on cobbled streets.', tags: ['Colonial', 'Classic cars', 'UNESCO']),
  Place(id: 'vinales_valley_vinales', name: 'Viñales Valley', city: 'Viñales', country: 'Cuba', cat: Cat.gem, img: 'Viñales_Valley', rating: 4.8, reviews: 3700, blurb: 'Tobacco farms among limestone mogotes.', tags: ['Tobacco farms', 'Mogotes', 'Horseback']),
  Place(id: 'kotor_old_town_kotor', name: 'Kotor Old Town', city: 'Kotor', country: 'Montenegro', cat: Cat.historical, img: 'Kotor', rating: 4.8, reviews: 7300, blurb: 'A walled town at the end of a fjord-like bay. Climb the walls.', tags: ['Walls', 'Bay', 'UNESCO']),
  Place(id: 'aman_sveti_stefan_budva', name: 'Aman Sveti Stefan', city: 'Budva', country: 'Montenegro', cat: Cat.stay, img: 'Sveti_Stefan', rating: 4.8, reviews: 1100, blurb: 'A 15th-century island village turned into one hotel.', price: '\$\$\$\$', tags: ['Island village', 'Beach', 'Luxury']),
  Place(id: 'lake_bled_bled', name: 'Lake Bled', city: 'Bled', country: 'Slovenia', cat: Cat.attraction, img: 'Lake_Bled', rating: 4.8, reviews: 12100, blurb: 'An island church in an alpine lake. Row out by pletna boat.', tags: ['Island church', 'Lake', 'Castle']),
  Place(id: 'skocjan_caves_divaca', name: 'Škocjan Caves', city: 'Divača', country: 'Slovenia', cat: Cat.gem, img: 'Škocjan_Caves', rating: 4.8, reviews: 4100, blurb: 'An underground river canyon crossed by a dizzying bridge.', price: '\$\$', tags: ['Underground canyon', 'UNESCO', 'Bridge']),
  Place(id: 'valletta_valletta', name: 'Valletta', city: 'Valletta', country: 'Malta', cat: Cat.historical, img: 'Valletta', rating: 4.8, reviews: 9300, blurb: 'A baroque fortress-capital on a peninsula.', tags: ['Baroque', 'UNESCO', 'Harbour']),
  Place(id: 'blue_lagoon_comino', name: 'Blue Lagoon', city: 'Comino', country: 'Malta', cat: Cat.gem, img: 'Comino', rating: 4.6, reviews: 6100, blurb: 'Crystal-clear water off the island of Comino. Go early.', price: '\$', tags: ['Lagoon', 'Swimming', 'Boat']),
  Place(id: 'kourion_limassol', name: 'Kourion', city: 'Limassol', country: 'Cyprus', cat: Cat.historical, img: 'Kourion', rating: 4.7, reviews: 3100, blurb: 'A Greco-Roman city on a cliff above the sea.', price: '\$', tags: ['Greco-Roman', 'Theatre', 'Sea views']),
  Place(id: 'ring_of_kerry_killarney', name: 'Ring of Kerry', city: 'Killarney', country: 'Ireland', cat: Cat.attraction, img: 'Ring_of_Kerry', rating: 4.8, reviews: 6300, blurb: 'A scenic loop of mountains, lakes and Atlantic coast.', tags: ['Road trip', 'Coast', 'Mountains']),
  Place(id: 'trinity_college_library_dublin', name: 'Trinity College Library', city: 'Dublin', country: 'Ireland', cat: Cat.historical, img: 'Library_of_Trinity_College_Dublin', rating: 4.6, reviews: 9100, blurb: 'The Long Room and the 9th-century Book of Kells.', price: '\$\$', tags: ['Book of Kells', 'Long Room', 'Library']),
  Place(id: 'dingle_dingle', name: 'Dingle', city: 'Dingle', country: 'Ireland', cat: Cat.gem, img: 'Dingle', rating: 4.7, reviews: 3600, blurb: 'A harbour town of coloured shopfronts on a wild peninsula.', tags: ['Harbour', 'Peninsula', 'Music']),
  Place(id: 'ashford_castle_cong', name: 'Ashford Castle', city: 'Cong', country: 'Ireland', cat: Cat.stay, img: 'Ashford_Castle', rating: 4.9, reviews: 2100, blurb: 'A 13th-century castle hotel on Lough Corrib.', price: '\$\$\$\$', tags: ['Castle', 'Lake', 'Falconry']),
  Place(id: 'bran_castle_brasov', name: 'Bran Castle', city: 'Brașov', country: 'Romania', cat: Cat.historical, img: 'Bran_Castle', rating: 4.4, reviews: 9700, blurb: 'Dracula\'s castle on a crag in Transylvania.', price: '\$\$', tags: ['Dracula', 'Castle', 'Transylvania']),
  Place(id: 'transfagarasan_fagaras', name: 'Transfăgărășan', city: 'Făgăraș', country: 'Romania', cat: Cat.attraction, img: 'Transfăgărășan', rating: 4.8, reviews: 3700, blurb: 'One of the world\'s most spectacular mountain roads.', tags: ['Road trip', 'Mountains', 'Hairpins']),
  Place(id: 'rila_monastery_rila', name: 'Rila Monastery', city: 'Rila', country: 'Bulgaria', cat: Cat.historical, img: 'Rila_Monastery', rating: 4.8, reviews: 5100, blurb: 'A striped monastery covered in frescoes in the Rila mountains.', tags: ['Monastery', 'Frescoes', 'Mountains']),
  Place(id: 'gjirokaster_gjirokaster', name: 'Gjirokastër', city: 'Gjirokastër', country: 'Albania', cat: Cat.historical, img: 'Gjirokastër', rating: 4.7, reviews: 2600, blurb: 'The city of stone, with Ottoman houses below a castle.', tags: ['Stone city', 'UNESCO', 'Castle']),
  Place(id: 'blue_eye_sarande', name: 'Blue Eye', city: 'Sarandë', country: 'Albania', cat: Cat.gem, img: 'Syri_i_Kaltër', rating: 4.6, reviews: 3300, blurb: 'A deep turquoise spring bubbling up from 50 metres down.', tags: ['Spring', 'Turquoise', 'Nature']),
  Place(id: 'bascarsija_sarajevo', name: 'Baščaršija', city: 'Sarajevo', country: 'Bosnia and Herzegovina', cat: Cat.gem, img: 'Baščaršija', rating: 4.7, reviews: 6300, blurb: 'Sarajevo\'s Ottoman bazaar of copper workshops and coffee houses.', tags: ['Ottoman bazaar', 'Coffee', 'Copper']),
  Place(id: 'gazi_husrev_beg_mosque_sarajevo', name: 'Gazi Husrev-beg Mosque', city: 'Sarajevo', country: 'Bosnia and Herzegovina', cat: Cat.historical, img: 'Gazi_Husrev-beg_Mosque', rating: 4.8, reviews: 3400, blurb: 'The most important Ottoman mosque in the Balkans.', tags: ['Ottoman', 'Mosque', '1531']),
  Place(id: 'kravica_waterfall_ljubuski', name: 'Kravica Waterfall', city: 'Ljubuški', country: 'Bosnia and Herzegovina', cat: Cat.gem, img: 'Kravica_(waterfall)', rating: 4.7, reviews: 3100, blurb: 'A wide horseshoe of falls you can swim beneath in summer.', price: '\$', tags: ['Waterfall', 'Swimming', 'Day trip']),
  Place(id: 'ohrid_ohrid', name: 'Ohrid', city: 'Ohrid', country: 'North Macedonia', cat: Cat.historical, img: 'Ohrid', rating: 4.8, reviews: 4100, blurb: 'A lake town of Byzantine churches and clear water.', tags: ['Lake', 'UNESCO', 'Churches']),
  Place(id: 'grand_place_brussels', name: 'Grand-Place', city: 'Brussels', country: 'Belgium', cat: Cat.attraction, img: 'Grand-Place', rating: 4.8, reviews: 16900, blurb: 'Gilded guildhalls around Europe\'s most beautiful square.', tags: ['Guildhalls', 'UNESCO', 'Flower carpet']),
  Place(id: 'bruges_bruges', name: 'Bruges', city: 'Bruges', country: 'Belgium', cat: Cat.gem, img: 'Historic_Centre_of_Brugge', rating: 4.8, reviews: 13200, blurb: 'Canals and medieval lanes. Climb the Belfry.', tags: ['Canals', 'Medieval', 'Belfry']),
  Place(id: 'atomium_brussels', name: 'Atomium', city: 'Brussels', country: 'Belgium', cat: Cat.attraction, img: 'Atomium', rating: 4.5, reviews: 9400, blurb: 'A giant steel model of an iron crystal from Expo \'58.', price: '\$\$', tags: ['1958 Expo', 'Views', 'Landmark']),
  Place(id: 'maison_dandoy_brussels', name: 'Maison Dandoy', city: 'Brussels', country: 'Belgium', cat: Cat.restaurant, img: 'Belgian_waffle', rating: 4.6, reviews: 6200, blurb: 'Brussels and Liège waffles from a biscuit house founded in 1829.', price: '\$', tags: ['Waffles', 'Speculoos', 'Since 1829']),
  Place(id: 'gravensteen_ghent', name: 'Gravensteen', city: 'Ghent', country: 'Belgium', cat: Cat.historical, img: 'Gravensteen', rating: 4.6, reviews: 5300, blurb: 'A moated 12th-century castle in the middle of Ghent.', price: '\$', tags: ['Castle', 'Medieval', 'Canals']),
  Place(id: 'nyhavn_copenhagen', name: 'Nyhavn', city: 'Copenhagen', country: 'Denmark', cat: Cat.attraction, img: 'Nyhavn', rating: 4.7, reviews: 14900, blurb: 'Copenhagen\'s colourful canal harbour.', tags: ['Harbour', 'Colourful houses', 'Boats']),
  Place(id: 'tivoli_gardens_copenhagen', name: 'Tivoli Gardens', city: 'Copenhagen', country: 'Denmark', cat: Cat.attraction, img: 'Tivoli_Gardens', rating: 4.7, reviews: 13300, blurb: 'A fairy-tale amusement park from 1843 in the city centre.', price: '\$\$', tags: ['Amusement park', 'Lights', '1843']),
  Place(id: 'kronborg_castle_helsingr', name: 'Kronborg Castle', city: 'Helsingør', country: 'Denmark', cat: Cat.historical, img: 'Kronborg', rating: 4.6, reviews: 6100, blurb: 'Shakespeare\'s Elsinore, guarding the Øresund strait.', price: '\$\$', tags: ['Hamlet', 'UNESCO', 'Castle']),
  Place(id: 'torvehallerne_copenhagen', name: 'Torvehallerne', city: 'Copenhagen', country: 'Denmark', cat: Cat.restaurant, img: 'Copenhagen', rating: 4.5, reviews: 6300, blurb: 'Glass market halls for smørrebrød and Nordic produce.', price: '\$\$', tags: ['Food hall', 'Smørrebrød', 'Coffee']),
  Place(id: 'hotel_d_angleterre_copenhagen', name: 'Hotel d\'Angleterre', city: 'Copenhagen', country: 'Denmark', cat: Cat.stay, img: 'Hotel_d\'Angleterre', rating: 4.7, reviews: 2300, blurb: 'Copenhagen\'s grand hotel since 1755.', price: '\$\$\$\$', tags: ['Historic', 'Kongens Nytorv', 'Spa']),
  Place(id: 'suomenlinna_helsinki', name: 'Suomenlinna', city: 'Helsinki', country: 'Finland', cat: Cat.historical, img: 'Suomenlinna', rating: 4.7, reviews: 7900, blurb: 'A sea fortress spread over six islands, a ferry from the market square.', tags: ['Sea fortress', 'UNESCO', 'Ferry']),
  Place(id: 'santa_claus_village_rovaniemi', name: 'Santa Claus Village', city: 'Rovaniemi', country: 'Finland', cat: Cat.attraction, img: 'Santa_Claus_Village', rating: 4.5, reviews: 9100, blurb: 'Cross the Arctic Circle and meet Santa in Lapland.', tags: ['Arctic Circle', 'Christmas', 'Family']),
  Place(id: 'kakslauttanen_arctic_resort_saariselka', name: 'Kakslauttanen Arctic Resort', city: 'Saariselkä', country: 'Finland', cat: Cat.stay, img: 'Saariselkä', rating: 4.6, reviews: 1900, blurb: 'Sleep in a glass igloo under the Northern Lights.', price: '\$\$\$\$', tags: ['Glass igloos', 'Aurora', 'Lapland']),
  Place(id: 'temppeliaukio_church_helsinki', name: 'Temppeliaukio Church', city: 'Helsinki', country: 'Finland', cat: Cat.gem, img: 'Temppeliaukio_Church', rating: 4.5, reviews: 6800, blurb: 'A church carved directly into solid rock.', price: '\$', tags: ['Rock church', 'Acoustics', 'Design']),
  Place(id: 'nasir_al_mulk_mosque_shiraz', name: 'Nasir al-Mulk Mosque', city: 'Shiraz', country: 'Iran', cat: Cat.historical, img: 'Nasir_al-Mulk_Mosque', rating: 4.9, reviews: 3400, blurb: 'Morning light floods the Pink Mosque through stained glass.', price: '\$', tags: ['Pink Mosque', 'Stained glass', 'Morning light']),
  Place(id: 'naqsh_e_jahan_square_isfahan', name: 'Naqsh-e Jahan Square', city: 'Isfahan', country: 'Iran', cat: Cat.historical, img: 'Naqsh-e_Jahan_Square', rating: 4.9, reviews: 4100, blurb: 'One of the world\'s largest squares, framed by blue mosques.', tags: ['UNESCO', 'Mosques', 'Bazaar']),
  Place(id: 'gorkhi_terelj_ulaanbaatar', name: 'Gorkhi-Terelj', city: 'Ulaanbaatar', country: 'Mongolia', cat: Cat.gem, img: 'Gorkhi-Terelj_National_Park', rating: 4.7, reviews: 1600, blurb: 'Ger camps and horse riding an hour from the capital.', price: '\$', tags: ['Ger camps', 'Horses', 'Steppe']),
  Place(id: 'mamanuca_islands_nadi', name: 'Mamanuca Islands', city: 'Nadi', country: 'Fiji', cat: Cat.attraction, img: 'Fiji', rating: 4.8, reviews: 2800, blurb: 'Postcard islands with reef snorkelling off every beach.', price: '\$\$', tags: ['Islands', 'Reef', 'Island hopping']),
  Place(id: 'gyumon_tokyo', name: 'Gyumon', city: 'Tokyo', country: 'Japan', cat: Cat.restaurant, img: 'Yakiniku', rating: 4.6, reviews: 1900, blurb: 'Halal-certified wagyu yakiniku grilled at your table in Shibuya.', price: '\$\$\$', halal: true, tags: ['Halal', 'Wagyu', 'Yakiniku']),
  Place(id: 'halal_ramen_honolu_tokyo', name: 'Halal Ramen Honolu', city: 'Tokyo', country: 'Japan', cat: Cat.restaurant, img: 'Ramen', rating: 4.5, reviews: 1400, blurb: 'A small Ebisu ramen shop serving halal chicken and beef ramen.', price: '\$\$', halal: true, tags: ['Halal', 'Ramen', 'Ebisu']),
  Place(id: 'matsusakagyu_yakiniku_m_osaka', name: 'Matsusakagyu Yakiniku M', city: 'Osaka', country: 'Japan', cat: Cat.restaurant, img: 'Matsusaka_beef', rating: 4.6, reviews: 2300, blurb: 'Premium Matsusaka wagyu with a halal-certified menu near Hozenji.', price: '\$\$\$', halal: true, tags: ['Halal', 'Wagyu', 'Dotonbori']),
  Place(id: 'tokyo_camii_tokyo', name: 'Tokyo Camii', city: 'Tokyo', country: 'Japan', cat: Cat.historical, img: 'Tokyo_Camii', rating: 4.8, reviews: 4600, blurb: 'Japan\'s largest mosque, built in Ottoman style with a Turkish culture centre and halal market.', tags: ['Mosque', 'Ottoman style', 'Turkish culture centre']),
  Place(id: 'kobe_mosque_kobe', name: 'Kobe Mosque', city: 'Kobe', country: 'Japan', cat: Cat.historical, img: 'Kobe_Mosque', rating: 4.6, reviews: 1300, blurb: 'Japan\'s first mosque, built in 1935 and survived both war and earthquake.', tags: ['Mosque', '1935', 'Historic']),
  Place(id: 'mount_fuji_fujiyoshida', name: 'Mount Fuji', city: 'Fujiyoshida', country: 'Japan', cat: Cat.attraction, img: 'Mount_Fuji', rating: 4.9, reviews: 24800, blurb: 'Japan\'s sacred volcano. Climb in July and August or admire it from the Five Lakes.', tags: ['Iconic', 'Climbing season', 'Lakes']),
  Place(id: 'chureito_pagoda_fujiyoshida', name: 'Chureito Pagoda', city: 'Fujiyoshida', country: 'Japan', cat: Cat.gem, img: 'Arakurayama_Sengen_Park', rating: 4.7, reviews: 6300, blurb: 'A red pagoda framing Mount Fuji, the classic view of Japan.', tags: ['Pagoda', 'Fuji view', 'Cherry blossom']),
  Place(id: 'shinjuku_gyoen_tokyo', name: 'Shinjuku Gyoen', city: 'Tokyo', country: 'Japan', cat: Cat.attraction, img: 'Shinjuku_Gyo-en', rating: 4.7, reviews: 12100, blurb: 'A vast garden of Japanese, English and French styles in central Tokyo.', price: '\$', tags: ['Garden', 'Cherry blossom', 'Calm']),
  Place(id: 'nikko_tosho_gu_nikko', name: 'Nikkō Tōshō-gū', city: 'Nikko', country: 'Japan', cat: Cat.historical, img: 'Nikkō_Tōshō-gū', rating: 4.8, reviews: 8100, blurb: 'A lavishly carved shrine in cedar forests, a day trip from Tokyo.', price: '\$', tags: ['UNESCO', 'Shrine', 'Carvings']),
  Place(id: 'great_buddha_of_kamakura_kamakura', name: 'Great Buddha of Kamakura', city: 'Kamakura', country: 'Japan', cat: Cat.historical, img: 'Kōtoku-in', rating: 4.6, reviews: 9800, blurb: 'A 13-metre bronze Buddha sitting in the open air since 1252.', price: '\$', tags: ['Buddha', 'Bronze', 'Day trip']),
  Place(id: 'nijo_castle_kyoto', name: 'Nijō Castle', city: 'Kyoto', country: 'Japan', cat: Cat.historical, img: 'Nijō_Castle', rating: 4.6, reviews: 10500, blurb: 'The shogun\'s palace with floors that squeak like birds to warn of intruders.', price: '\$', tags: ['Shogun', 'Nightingale floors', 'Gardens']),
  Place(id: 'universal_studios_japan_osaka', name: 'Universal Studios Japan', city: 'Osaka', country: 'Japan', cat: Cat.attraction, img: 'Universal_Studios_Japan', rating: 4.6, reviews: 17300, blurb: 'Super Nintendo World and Harry Potter in one park.', price: '\$\$\$', tags: ['Theme park', 'Super Nintendo World', 'Family']),
  Place(id: 'okinawa_churaumi_aquarium_okinawa', name: 'Okinawa Churaumi Aquarium', city: 'Okinawa', country: 'Japan', cat: Cat.attraction, img: 'Okinawa_Churaumi_Aquarium', rating: 4.7, reviews: 8900, blurb: 'Whale sharks glide past one of the world\'s largest acrylic panels.', price: '\$\$', tags: ['Whale sharks', 'Aquarium', 'Family']),
  Place(id: 'jigokudani_monkey_park_nagano', name: 'Jigokudani Monkey Park', city: 'Nagano', country: 'Japan', cat: Cat.gem, img: 'Jigokudani_Monkey_Park', rating: 4.6, reviews: 5100, blurb: 'Wild snow monkeys bathing in hot springs. Best in winter.', price: '\$', tags: ['Snow monkeys', 'Hot springs', 'Winter']),
  Place(id: 'mosque_of_rome_rome', name: 'Mosque of Rome', city: 'Rome', country: 'Italy', cat: Cat.historical, img: 'Mosque_of_Rome', rating: 4.7, reviews: 1800, blurb: 'One of the largest mosques in Europe, with a stunning Portoghesi-designed prayer hall.', tags: ['Mosque', 'Architecture', 'Europe\'s largest']),
  Place(id: 'giolitti_rome', name: 'Giolitti', city: 'Rome', country: 'Italy', cat: Cat.restaurant, img: 'Gelato', rating: 4.5, reviews: 15200, blurb: 'Rome\'s classic gelateria near the Pantheon since 1900.', price: '\$', tags: ['Gelato', 'Since 1900', 'Pantheon']),
  Place(id: 'l_antica_pizzeria_sorbillo_naples', name: 'L\'Antica Pizzeria Sorbillo', city: 'Naples', country: 'Italy', cat: Cat.restaurant, img: 'Pizza', rating: 4.5, reviews: 12700, blurb: 'A Neapolitan pizza dynasty. Order the margherita.', price: '\$', tags: ['Pizza', 'Margherita', 'Via dei Tribunali']),
  Place(id: 'positano_amalfi_coast', name: 'Positano', city: 'Amalfi Coast', country: 'Italy', cat: Cat.gem, img: 'Positano', rating: 4.8, reviews: 14600, blurb: 'Pastel houses tumbling down the cliffs to the sea.', tags: ['Cliffside village', 'Beach', 'Amalfi Coast']),
  Place(id: 'blue_grotto_capri', name: 'Blue Grotto', city: 'Capri', country: 'Italy', cat: Cat.attraction, img: 'Blue_Grotto_(Capri)', rating: 4.5, reviews: 9800, blurb: 'Lie back in a rowing boat to slip into a sea cave of glowing blue light.', price: '\$\$', tags: ['Sea cave', 'Boat', 'Glowing water']),
  Place(id: 'doge_s_palace_venice', name: 'Doge\'s Palace', city: 'Venice', country: 'Italy', cat: Cat.historical, img: 'Doge\'s_Palace', rating: 4.8, reviews: 13900, blurb: 'The Gothic seat of Venetian power, linked to the prison by the Bridge of Sighs.', price: '\$\$', tags: ['Gothic', 'Bridge of Sighs', 'Art']),
  Place(id: 'piazza_del_campo_siena', name: 'Piazza del Campo', city: 'Siena', country: 'Italy', cat: Cat.historical, img: 'Piazza_del_Campo', rating: 4.8, reviews: 10100, blurb: 'A shell-shaped medieval square, home of the Palio horse race.', tags: ['Square', 'Palio', 'Medieval']),
  Place(id: 'san_gimignano_tuscany', name: 'San Gimignano', city: 'Tuscany', country: 'Italy', cat: Cat.gem, img: 'San_Gimignano', rating: 4.7, reviews: 8200, blurb: 'Medieval towers rising over the Tuscan hills.', tags: ['Towers', 'Hilltop', 'Tuscany']),
  Place(id: 'alberobello_puglia', name: 'Alberobello', city: 'Puglia', country: 'Italy', cat: Cat.gem, img: 'Alberobello', rating: 4.7, reviews: 7300, blurb: 'A town of white cone-roofed trulli houses.', tags: ['Trulli', 'UNESCO', 'Village']),
  Place(id: 'sirmione_lake_garda', name: 'Sirmione', city: 'Lake Garda', country: 'Italy', cat: Cat.attraction, img: 'Sirmione', rating: 4.7, reviews: 6600, blurb: 'A castle town on a slim peninsula into Lake Garda.', tags: ['Lake', 'Castle', 'Thermal baths']),
  Place(id: 'le_sirenuse_amalfi_coast', name: 'Le Sirenuse', city: 'Amalfi Coast', country: 'Italy', cat: Cat.stay, img: 'Positano', rating: 4.9, reviews: 1100, blurb: 'A family palazzo hotel with Positano\'s most famous views.', price: '\$\$\$\$', tags: ['Sea view', 'Iconic', 'Terrace']),
  Place(id: 'grand_mosque_of_paris_paris', name: 'Grand Mosque of Paris', city: 'Paris', country: 'France', cat: Cat.historical, img: 'Grand_Mosque_of_Paris', rating: 4.6, reviews: 7900, blurb: 'A 1926 mosque with Andalusian gardens, a hammam and a tea room.', price: '\$', tags: ['Mosque', 'Moorish gardens', 'Hammam']),
  Place(id: 'cafe_maure_de_la_grande_mosquee_paris', name: 'Café Maure de la Grande Mosquée', city: 'Paris', country: 'France', cat: Cat.restaurant, img: 'Grand_Mosque_of_Paris', rating: 4.4, reviews: 5600, blurb: 'Mint tea and pastries under fig trees, plus couscous and tagines in the restaurant.', price: '\$', halal: true, tags: ['Halal', 'Mint tea', 'Couscous']),
  Place(id: 'arc_de_triomphe_paris', name: 'Arc de Triomphe', city: 'Paris', country: 'France', cat: Cat.attraction, img: 'Arc_de_Triomphe', rating: 4.7, reviews: 26800, blurb: 'Climb to the top for the star of avenues spreading across Paris.', price: '\$\$', tags: ['Monument', 'Views', 'Champs-Élysées']),
  Place(id: 'disneyland_paris_marne_la_vallee', name: 'Disneyland Paris', city: 'Marne-la-Vallée', country: 'France', cat: Cat.attraction, img: 'Disneyland_Park_(Paris)', rating: 4.5, reviews: 24300, blurb: 'Europe\'s Disney park, with Sleeping Beauty\'s castle.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Castle']),
  Place(id: 'chateau_de_chambord_loire_valley', name: 'Château de Chambord', city: 'Loire Valley', country: 'France', cat: Cat.historical, img: 'Château_de_Chambord', rating: 4.8, reviews: 9300, blurb: 'A Renaissance fantasy of towers and a double-helix staircase.', price: '\$\$', tags: ['Castle', 'Renaissance', 'Loire']),
  Place(id: 'cite_de_carcassonne_carcassonne', name: 'Cité de Carcassonne', city: 'Carcassonne', country: 'France', cat: Cat.historical, img: 'Cité_de_Carcassonne', rating: 4.6, reviews: 10300, blurb: 'A medieval citadel of 52 towers and double walls.', tags: ['Walled city', 'Medieval', 'UNESCO']),
  Place(id: 'verdon_gorge_provence', name: 'Verdon Gorge', city: 'Provence', country: 'France', cat: Cat.gem, img: 'Verdon_Gorge', rating: 4.8, reviews: 5700, blurb: 'Europe\'s grandest canyon with a turquoise river to paddle.', tags: ['Gorge', 'Kayak', 'Turquoise']),
  Place(id: 'etretat_normandy', name: 'Étretat', city: 'Normandy', country: 'France', cat: Cat.gem, img: 'Étretat', rating: 4.8, reviews: 7600, blurb: 'White chalk arches rising from the Channel.', tags: ['Cliffs', 'Arches', 'Coast']),
  Place(id: 'rocamadour_occitanie', name: 'Rocamadour', city: 'Occitanie', country: 'France', cat: Cat.gem, img: 'Rocamadour', rating: 4.7, reviews: 4300, blurb: 'A village stacked up a sheer cliff face.', tags: ['Cliff village', 'Pilgrimage', 'Views']),
  Place(id: 'laduree_paris', name: 'Ladurée', city: 'Paris', country: 'France', cat: Cat.restaurant, img: 'Macaron', rating: 4.4, reviews: 13100, blurb: 'The pastel macarons that became a Paris icon.', price: '\$\$', tags: ['Macarons', 'Champs-Élysées', 'Pastries']),
  Place(id: 'angelina_paris', name: 'Angelina', city: 'Paris', country: 'France', cat: Cat.restaurant, img: 'Mont_Blanc_(dessert)', rating: 4.5, reviews: 11400, blurb: 'Thick hot chocolate and Mont-Blanc pastries since 1903.', price: '\$\$', tags: ['Hot chocolate', 'Mont-Blanc', 'Tea room']),
  Place(id: 'restaurante_arrayanes_granada', name: 'Restaurante Arrayanes', city: 'Granada', country: 'Spain', cat: Cat.restaurant, img: 'Albaicín', rating: 4.6, reviews: 2600, blurb: 'An alcohol-free Moroccan restaurant in the Albaicín, steps from the Alhambra views.', price: '\$\$', halal: true, tags: ['Halal', 'Moroccan', 'Alcohol-free']),
  Place(id: 'albaicin_granada', name: 'Albaicín', city: 'Granada', country: 'Spain', cat: Cat.gem, img: 'Albaicín', rating: 4.8, reviews: 9600, blurb: 'The old Moorish quarter. Watch sunset over the Alhambra from Mirador San Nicolás.', tags: ['Moorish quarter', 'UNESCO', 'Sunset']),
  Place(id: 'medina_azahara_cordoba', name: 'Medina Azahara', city: 'Córdoba', country: 'Spain', cat: Cat.historical, img: 'Medina_Azahara', rating: 4.7, reviews: 4400, blurb: 'The ruined palace city of the Umayyad caliphs of Córdoba.', price: '\$', tags: ['Umayyad palace city', 'UNESCO', 'Al-Andalus']),
  Place(id: 'royal_palace_of_madrid_madrid', name: 'Royal Palace of Madrid', city: 'Madrid', country: 'Spain', cat: Cat.historical, img: 'Royal_Palace_of_Madrid', rating: 4.7, reviews: 17900, blurb: 'Western Europe\'s largest royal palace by floor area.', price: '\$\$', tags: ['Palace', 'Armoury', 'Baroque']),
  Place(id: 'retiro_park_madrid', name: 'Retiro Park', city: 'Madrid', country: 'Spain', cat: Cat.attraction, img: 'Buen_Retiro_Park', rating: 4.8, reviews: 19800, blurb: 'Row on the lake and see the glass Crystal Palace.', tags: ['Park', 'Crystal Palace', 'Rowing']),
  Place(id: 'toledo_toledo', name: 'Toledo', city: 'Toledo', country: 'Spain', cat: Cat.historical, img: 'Toledo,_Spain', rating: 4.8, reviews: 10700, blurb: 'A hilltop city shaped by Christian, Muslim and Jewish heritage.', tags: ['Three cultures', 'Old city', 'UNESCO']),
  Place(id: 'aqueduct_of_segovia_segovia', name: 'Aqueduct of Segovia', city: 'Segovia', country: 'Spain', cat: Cat.historical, img: 'Aqueduct_of_Segovia', rating: 4.8, reviews: 9300, blurb: 'A Roman aqueduct of 167 arches, built without mortar.', tags: ['Roman', 'Aqueduct', 'Day trip']),
  Place(id: 'caminito_del_rey_malaga', name: 'Caminito del Rey', city: 'Málaga', country: 'Spain', cat: Cat.attraction, img: 'Caminito_del_Rey', rating: 4.8, reviews: 8100, blurb: 'A walkway pinned to the walls of a narrow gorge.', price: '\$', tags: ['Cliff walkway', 'Gorge', 'Adventure']),
  Place(id: 'chocolateria_san_gines_madrid', name: 'Chocolatería San Ginés', city: 'Madrid', country: 'Spain', cat: Cat.restaurant, img: 'Churro', rating: 4.5, reviews: 18200, blurb: 'Churros with thick hot chocolate since 1894.', price: '\$', tags: ['Churros', 'Since 1894', 'Open late']),
  Place(id: 'parador_de_granada_granada', name: 'Parador de Granada', city: 'Granada', country: 'Spain', cat: Cat.stay, img: 'Generalife', rating: 4.7, reviews: 3100, blurb: 'A former convent inside the Alhambra walls.', price: '\$\$\$', tags: ['Inside the Alhambra', 'Convent', 'Gardens']),
  Place(id: 'london_central_mosque_london', name: 'London Central Mosque', city: 'London', country: 'United Kingdom', cat: Cat.historical, img: 'London_Central_Mosque', rating: 4.7, reviews: 4100, blurb: 'A golden-domed mosque on the edge of Regent\'s Park.', tags: ['Mosque', 'Regent\'s Park', 'Golden dome']),
  Place(id: 'maroush_london', name: 'Maroush', city: 'London', country: 'United Kingdom', cat: Cat.restaurant, img: 'Lebanese_cuisine', rating: 4.4, reviews: 5400, blurb: 'A Lebanese institution on Edgware Road, open late.', price: '\$\$', halal: true, tags: ['Halal', 'Lebanese', 'Edgware Road']),
  Place(id: 'gokyuzu_london', name: 'Gökyüzü', city: 'London', country: 'United Kingdom', cat: Cat.restaurant, img: 'Turkish_cuisine', rating: 4.5, reviews: 6700, blurb: 'Huge Turkish grills and fresh bread in Harringay.', price: '\$\$', halal: true, tags: ['Halal', 'Turkish', 'Grills']),
  Place(id: 'buckingham_palace_london', name: 'Buckingham Palace', city: 'London', country: 'United Kingdom', cat: Cat.historical, img: 'Buckingham_Palace', rating: 4.6, reviews: 28400, blurb: 'Watch the Changing of the Guard; the State Rooms open in summer.', price: '\$\$', tags: ['Royal', 'Changing of the Guard', 'Summer opening']),
  Place(id: 'westminster_abbey_london', name: 'Westminster Abbey', city: 'London', country: 'United Kingdom', cat: Cat.historical, img: 'Westminster_Abbey', rating: 4.7, reviews: 17700, blurb: 'A thousand years of coronations and royal weddings.', price: '\$\$', tags: ['Coronations', 'Gothic', 'History']),
  Place(id: 'london_eye_london', name: 'London Eye', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'London_Eye', rating: 4.5, reviews: 24900, blurb: 'A slow 30-minute rotation over the Thames.', price: '\$\$', tags: ['Views', 'Thames', 'Iconic']),
  Place(id: 'kew_gardens_london', name: 'Kew Gardens', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'Kew_Gardens', rating: 4.8, reviews: 13200, blurb: 'Victorian glasshouses and a treetop walkway.', price: '\$\$', tags: ['Gardens', 'Glasshouses', 'UNESCO']),
  Place(id: 'windsor_castle_windsor', name: 'Windsor Castle', city: 'Windsor', country: 'United Kingdom', cat: Cat.historical, img: 'Windsor_Castle', rating: 4.7, reviews: 16400, blurb: 'The oldest occupied castle in the world.', price: '\$\$', tags: ['Royal residence', 'Castle', 'Day trip']),
  Place(id: 'radcliffe_camera_oxford', name: 'Radcliffe Camera', city: 'Oxford', country: 'United Kingdom', cat: Cat.historical, img: 'Radcliffe_Camera', rating: 4.7, reviews: 8100, blurb: 'The domed library at the heart of Oxford.', tags: ['University', 'Libraries', 'Architecture']),
  Place(id: 'glencoe_highlands', name: 'Glencoe', city: 'Highlands', country: 'United Kingdom', cat: Cat.gem, img: 'Buachaille_Etive_Mòr', rating: 4.9, reviews: 6800, blurb: 'Brooding mountains in Scotland\'s most dramatic glen.', tags: ['Highlands', 'Mountains', 'Road trip']),
  Place(id: 'durdle_door_dorset', name: 'Durdle Door', city: 'Dorset', country: 'United Kingdom', cat: Cat.gem, img: 'Durdle_Door', rating: 4.8, reviews: 8900, blurb: 'A limestone arch on the Jurassic Coast.', tags: ['Arch', 'Jurassic Coast', 'Beach']),
  Place(id: 'harrods_london', name: 'Harrods', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'Harrods', rating: 4.5, reviews: 16200, blurb: 'The legendary department store with grand food halls.', tags: ['Shopping', 'Food halls', 'Knightsbridge']),
  Place(id: 'al_ameer_dearborn', name: 'Al-Ameer', city: 'Dearborn', country: 'United States', cat: Cat.restaurant, img: 'Lebanese_cuisine', rating: 4.6, reviews: 4800, blurb: 'An award-winning Lebanese restaurant in Dearborn, famous for its shawarma and fattoush.', price: '\$\$', halal: true, tags: ['Halal', 'Lebanese', 'Award-winning']),
  Place(id: 'islamic_center_of_america_dearborn', name: 'Islamic Center of America', city: 'Dearborn', country: 'United States', cat: Cat.historical, img: 'Islamic_Center_of_America', rating: 4.7, reviews: 1900, blurb: 'One of the largest mosques in North America.', tags: ['Mosque', 'Largest in North America', 'Architecture']),
  Place(id: 'sabri_nihari_chicago', name: 'Sabri Nihari', city: 'Chicago', country: 'United States', cat: Cat.restaurant, img: 'Nihari', rating: 4.5, reviews: 3600, blurb: 'Slow-cooked nihari and grills on Chicago\'s Devon Avenue.', price: '\$', halal: true, tags: ['Halal', 'Pakistani', 'Devon Avenue']),
  Place(id: 'empire_state_building_new_york_city', name: 'Empire State Building', city: 'New York City', country: 'United States', cat: Cat.attraction, img: 'Empire_State_Building', rating: 4.7, reviews: 31200, blurb: 'The art-deco icon. Go at sunset.', price: '\$\$', tags: ['Observation deck', 'Art deco', 'Night']),
  Place(id: 'walt_disney_world_orlando', name: 'Walt Disney World', city: 'Orlando', country: 'United States', cat: Cat.attraction, img: 'Magic_Kingdom', rating: 4.7, reviews: 38100, blurb: 'Four theme parks and nightly fireworks over Cinderella Castle.', price: '\$\$\$', tags: ['Theme parks', 'Family', 'Fireworks']),
  Place(id: 'hollywood_sign_los_angeles', name: 'Hollywood Sign', city: 'Los Angeles', country: 'United States', cat: Cat.attraction, img: 'Hollywood_Sign', rating: 4.5, reviews: 19700, blurb: 'Hike Griffith Park for close-up views of the sign.', tags: ['Hike', 'Iconic', 'Views']),
  Place(id: 'national_air_and_space_museum_washington_d_c', name: 'National Air and Space Museum', city: 'Washington, D.C.', country: 'United States', cat: Cat.attraction, img: 'National_Air_and_Space_Museum', rating: 4.8, reviews: 16200, blurb: 'The Wright Flyer and Apollo 11, free to visit.', tags: ['Free', 'Space', 'Smithsonian']),
  Place(id: 'monument_valley_arizona', name: 'Monument Valley', city: 'Arizona', country: 'United States', cat: Cat.gem, img: 'Monument_Valley', rating: 4.9, reviews: 7800, blurb: 'Red sandstone buttes on Navajo land.', price: '\$', tags: ['Buttes', 'Navajo', 'Road trip']),
  Place(id: 'arches_national_park_moab', name: 'Arches National Park', city: 'Moab', country: 'United States', cat: Cat.gem, img: 'Arches_National_Park', rating: 4.9, reviews: 8900, blurb: 'Over 2,000 natural stone arches. Hike to Delicate Arch at sunset.', price: '\$', tags: ['Arches', 'Hiking', 'Sunset']),
  Place(id: 'hoover_dam_nevada', name: 'Hoover Dam', city: 'Nevada', country: 'United States', cat: Cat.attraction, img: 'Hoover_Dam', rating: 4.6, reviews: 11900, blurb: 'A colossal concrete dam on the Colorado River.', price: '\$', tags: ['Engineering', 'Colorado River', 'Tour']),
  Place(id: 'space_center_houston_houston', name: 'Space Center Houston', city: 'Houston', country: 'United States', cat: Cat.attraction, img: 'Space_Center_Houston', rating: 4.6, reviews: 10400, blurb: 'NASA\'s mission control and a Saturn V rocket.', price: '\$\$', tags: ['NASA', 'Rockets', 'Family']),
  Place(id: 'alcatraz_island_san_francisco', name: 'Alcatraz Island', city: 'San Francisco', country: 'United States', cat: Cat.historical, img: 'Alcatraz_Island', rating: 4.7, reviews: 17300, blurb: 'The infamous island prison in the bay.', price: '\$\$', tags: ['Prison', 'Island', 'Audio tour']),
  Place(id: 'big_sur_california', name: 'Big Sur', city: 'California', country: 'United States', cat: Cat.gem, img: 'Big_Sur', rating: 4.9, reviews: 9300, blurb: 'Cliffs and redwoods along the Pacific Coast Highway.', tags: ['Coast', 'Road trip', 'Bixby Bridge']),
  Place(id: 'hasir_berlin', name: 'Hasir', city: 'Berlin', country: 'Germany', cat: Cat.restaurant, img: 'Döner_kebab', rating: 4.4, reviews: 5100, blurb: 'A Kreuzberg Turkish grill house since 1971, often credited with popularising the döner.', price: '\$\$', halal: true, tags: ['Halal', 'Turkish', 'Kreuzberg']),
  Place(id: 'sehitlik_mosque_berlin', name: 'Şehitlik Mosque', city: 'Berlin', country: 'Germany', cat: Cat.historical, img: 'Şehitlik_Mosque', rating: 4.6, reviews: 1300, blurb: 'Berlin\'s largest mosque, in classic Ottoman style.', tags: ['Mosque', 'Ottoman style', 'Tours']),
  Place(id: 'imam_cagdas_gaziantep', name: 'İmam Çağdaş', city: 'Gaziantep', country: 'Turkey', cat: Cat.restaurant, img: 'Baklava', rating: 4.7, reviews: 6900, blurb: 'Gaziantep\'s legend for pistachio baklava and kebab since 1887.', price: '\$', halal: true, tags: ['Halal', 'Kebab', 'Baklava']),
  Place(id: 'develi_istanbul', name: 'Develi', city: 'Istanbul', country: 'Turkey', cat: Cat.restaurant, img: 'Lahmacun', rating: 4.5, reviews: 5800, blurb: 'South-eastern Turkish kebabs and lahmacun since 1912.', price: '\$\$', halal: true, tags: ['Halal', 'Southeastern', 'Since 1912']),
  Place(id: 'nusr_et_steakhouse_istanbul', name: 'Nusr-Et Steakhouse', city: 'Istanbul', country: 'Turkey', cat: Cat.restaurant, img: 'Steak', rating: 4.3, reviews: 9700, blurb: 'The steakhouse made famous by Salt Bae\'s flourish.', price: '\$\$\$\$', halal: true, tags: ['Halal', 'Steak', 'Show']),
  Place(id: 'zeugma_mosaic_museum_gaziantep', name: 'Zeugma Mosaic Museum', city: 'Gaziantep', country: 'Turkey', cat: Cat.attraction, img: 'Zeugma_Mosaic_Museum', rating: 4.8, reviews: 5400, blurb: 'One of the world\'s largest mosaic museums, home of the Gypsy Girl.', price: '\$', tags: ['Mosaics', 'Gypsy Girl', 'Roman']),
  Place(id: 'mevlana_museum_konya', name: 'Mevlana Museum', city: 'Konya', country: 'Turkey', cat: Cat.historical, img: 'Mevlana_Museum', rating: 4.8, reviews: 7900, blurb: 'The resting place of Rumi under a turquoise dome.', price: '\$', tags: ['Rumi', 'Turquoise dome', 'Sufi']),
  Place(id: 'eyup_sultan_mosque_istanbul', name: 'Eyüp Sultan Mosque', city: 'Istanbul', country: 'Turkey', cat: Cat.historical, img: 'Eyüp_Sultan_Mosque', rating: 4.8, reviews: 6200, blurb: 'A beloved mosque near the Golden Horn. Ride the cable car up to Pierre Loti hill for tea.', tags: ['Mosque', 'Golden Horn', 'Pierre Loti']),
  Place(id: 'dolmabahce_palace_istanbul', name: 'Dolmabahçe Palace', city: 'Istanbul', country: 'Turkey', cat: Cat.historical, img: 'Dolmabahçe_Palace', rating: 4.7, reviews: 14300, blurb: 'A dazzling 19th-century Ottoman palace on the Bosphorus.', price: '\$\$', tags: ['Palace', 'Bosphorus', 'Crystal staircase']),
  Place(id: 'galata_tower_istanbul', name: 'Galata Tower', city: 'Istanbul', country: 'Turkey', cat: Cat.attraction, img: 'Galata_Tower', rating: 4.5, reviews: 16700, blurb: 'A medieval stone tower with 360° views over the old city.', price: '\$\$', tags: ['Views', 'Medieval', 'Beyoğlu']),
  Place(id: 'bosphorus_cruise_istanbul', name: 'Bosphorus Cruise', city: 'Istanbul', country: 'Turkey', cat: Cat.attraction, img: 'Bosporus', rating: 4.7, reviews: 15800, blurb: 'Sail between Europe and Asia past palaces and wooden mansions.', price: '\$', tags: ['Boat', 'Two continents', 'Sunset']),
  Place(id: 'princes_islands_istanbul', name: 'Princes\' Islands', city: 'Istanbul', country: 'Turkey', cat: Cat.gem, img: 'Princes\'_Islands', rating: 4.5, reviews: 7100, blurb: 'Car-free islands of wooden mansions and pine forests, a ferry ride away.', price: '\$', tags: ['Islands', 'Cycling', 'Car-free']),
  Place(id: 'sumela_monastery_trabzon', name: 'Sumela Monastery', city: 'Trabzon', country: 'Turkey', cat: Cat.historical, img: 'Sumela_Monastery', rating: 4.7, reviews: 5600, blurb: 'A monastery carved into a cliff above misty forest.', price: '\$', tags: ['Cliff monastery', 'Forest', 'Black Sea']),
  Place(id: 'uzungol_trabzon', name: 'Uzungöl', city: 'Trabzon', country: 'Turkey', cat: Cat.gem, img: 'Uzungöl', rating: 4.6, reviews: 6100, blurb: 'A mountain lake village beloved by Gulf travellers for its cool green summers.', tags: ['Lake', 'Mountains', 'Black Sea']),
  Place(id: 'derinkuyu_underground_city_cappadocia', name: 'Derinkuyu Underground City', city: 'Cappadocia', country: 'Turkey', cat: Cat.historical, img: 'Derinkuyu_underground_city', rating: 4.6, reviews: 8400, blurb: 'Eighteen levels of tunnels that once sheltered thousands of people.', price: '\$', tags: ['Underground', 'Ancient', 'Tunnels']),
  Place(id: 'oludeniz_fethiye', name: 'Ölüdeniz', city: 'Fethiye', country: 'Turkey', cat: Cat.gem, img: 'Ölüdeniz', rating: 4.8, reviews: 9300, blurb: 'A turquoise lagoon and one of the world\'s best paragliding spots.', tags: ['Lagoon', 'Paragliding', 'Beach']),
  Place(id: 'six_senses_kocatas_mansions_istanbul', name: 'Six Senses Kocataş Mansions', city: 'Istanbul', country: 'Turkey', cat: Cat.stay, img: 'Bosporus', rating: 4.8, reviews: 900, blurb: 'Two restored Ottoman mansions on the Bosphorus shore.', price: '\$\$\$\$', tags: ['Bosphorus', 'Mansion', 'Spa']),
  Place(id: 'kadoura_alexandria', name: 'Kadoura', city: 'Alexandria', country: 'Egypt', cat: Cat.restaurant, img: 'Alexandria', rating: 4.5, reviews: 3800, blurb: 'Pick your fish from the ice and it is grilled or fried to order.', price: '\$\$', halal: true, tags: ['Halal', 'Seafood', 'Pick your fish']),
  Place(id: 'mohamed_ahmed_alexandria', name: 'Mohamed Ahmed', city: 'Alexandria', country: 'Egypt', cat: Cat.restaurant, img: 'Ful_medames', rating: 4.6, reviews: 4400, blurb: 'Alexandria\'s favourite breakfast of ful and falafel since 1957.', price: '\$', halal: true, tags: ['Halal', 'Ful', 'Breakfast']),
  Place(id: 'sofra_luxor', name: 'Sofra', city: 'Luxor', country: 'Egypt', cat: Cat.restaurant, img: 'Egyptian_cuisine', rating: 4.7, reviews: 3900, blurb: 'Home-style Egyptian dishes on a quiet Luxor rooftop.', price: '\$', halal: true, tags: ['Halal', 'Egyptian', 'Rooftop']),
  Place(id: 'naguib_mahfouz_cafe_cairo', name: 'Naguib Mahfouz Café', city: 'Cairo', country: 'Egypt', cat: Cat.restaurant, img: 'Khan_el-Khalili', rating: 4.3, reviews: 3100, blurb: 'A calm, ornate café-restaurant in the middle of Khan el-Khalili.', price: '\$\$', halal: true, tags: ['Halal', 'Khan el-Khalili', 'Tea']),
  Place(id: 'mosque_of_ibn_tulun_cairo', name: 'Mosque of Ibn Tulun', city: 'Cairo', country: 'Egypt', cat: Cat.historical, img: 'Mosque_of_Ibn_Tulun', rating: 4.8, reviews: 4100, blurb: 'Cairo\'s oldest intact mosque, with a spiral minaret you can climb.', tags: ['Mosque', '879 AD', 'Spiral minaret']),
  Place(id: 'mosque_madrasa_of_sultan_hassan_cairo', name: 'Mosque-Madrasa of Sultan Hassan', city: 'Cairo', country: 'Egypt', cat: Cat.historical, img: 'Mosque-Madrasa_of_Sultan_Hassan', rating: 4.8, reviews: 3700, blurb: 'A colossal Mamluk mosque and madrasa below the Citadel.', price: '\$', tags: ['Mamluk', 'Mosque', 'Architecture']),
  Place(id: 'al_muizz_street_cairo', name: 'Al-Muizz Street', city: 'Cairo', country: 'Egypt', cat: Cat.gem, img: 'Muizz_Street', rating: 4.7, reviews: 4900, blurb: 'The heart of Islamic Cairo, lined with medieval mosques. Walk it in the evening.', tags: ['Islamic Cairo', 'Evening walk', 'Architecture']),
  Place(id: 'pyramid_of_djoser_saqqara', name: 'Pyramid of Djoser', city: 'Saqqara', country: 'Egypt', cat: Cat.historical, img: 'Pyramid_of_Djoser', rating: 4.7, reviews: 5800, blurb: 'The world\'s oldest stone pyramid.', price: '\$', tags: ['Step pyramid', 'Oldest', 'Saqqara']),
  Place(id: 'luxor_temple_luxor', name: 'Luxor Temple', city: 'Luxor', country: 'Egypt', cat: Cat.historical, img: 'Luxor_Temple', rating: 4.8, reviews: 11400, blurb: 'Best visited after dark when the columns are lit.', price: '\$', tags: ['Temple', 'Night visit', 'Avenue of Sphinxes']),
  Place(id: 'temple_of_hatshepsut_luxor', name: 'Temple of Hatshepsut', city: 'Luxor', country: 'Egypt', cat: Cat.historical, img: 'Mortuary_Temple_of_Hatshepsut', rating: 4.7, reviews: 8600, blurb: 'A terraced temple carved below cliffs for a female pharaoh.', price: '\$', tags: ['Temple', 'Queen', 'Cliffs']),
  Place(id: 'ras_mohammed_sharm_el_sheikh', name: 'Ras Mohammed', city: 'Sharm El Sheikh', country: 'Egypt', cat: Cat.attraction, img: 'Ras_Muhammad_National_Park', rating: 4.8, reviews: 4700, blurb: 'World-class coral reefs at the tip of Sinai.', price: '\$\$', tags: ['Reefs', 'Diving', 'Red Sea']),
  Place(id: 'cafe_clock_fes', name: 'Café Clock', city: 'Fes', country: 'Morocco', cat: Cat.restaurant, img: 'Fes_el_Bali', rating: 4.5, reviews: 3900, blurb: 'A cultural café in the medina, famous for its camel burger.', price: '\$\$', halal: true, tags: ['Halal', 'Camel burger', 'Rooftop']),
  Place(id: 'cafe_hafa_tangier', name: 'Café Hafa', city: 'Tangier', country: 'Morocco', cat: Cat.restaurant, img: 'Tangier', rating: 4.5, reviews: 4700, blurb: 'Terraces of mint tea above the Strait of Gibraltar since 1921.', price: '\$', halal: true, tags: ['Halal', 'Mint tea', 'Sea views']),
  Place(id: 'koutoubia_mosque_marrakech', name: 'Koutoubia Mosque', city: 'Marrakech', country: 'Morocco', cat: Cat.historical, img: 'Koutoubia_Mosque', rating: 4.7, reviews: 9600, blurb: 'Marrakech\'s 12th-century minaret, visible across the city.', tags: ['Mosque', 'Minaret', 'Landmark']),
  Place(id: 'le_jardin_secret_marrakech', name: 'Le Jardin Secret', city: 'Marrakech', country: 'Morocco', cat: Cat.gem, img: 'Marrakesh', rating: 4.7, reviews: 6300, blurb: 'A restored palace garden hidden in the medina.', price: '\$', tags: ['Garden', 'Riad', 'Calm']),
  Place(id: 'bou_inania_madrasa_fes', name: 'Bou Inania Madrasa', city: 'Fes', country: 'Morocco', cat: Cat.historical, img: 'Bou_Inania_Madrasa', rating: 4.8, reviews: 3900, blurb: 'A 14th-century madrasa of carved cedar and zellige.', price: '\$', tags: ['Madrasa', 'Marinid', 'Carving']),
  Place(id: 'hassan_tower_rabat', name: 'Hassan Tower', city: 'Rabat', country: 'Morocco', cat: Cat.historical, img: 'Hassan_Tower', rating: 4.6, reviews: 5400, blurb: 'An unfinished 12th-century minaret beside the royal mausoleum.', tags: ['Minaret', 'Mausoleum', 'History']),
  Place(id: 'kasbah_of_the_udayas_rabat', name: 'Kasbah of the Udayas', city: 'Rabat', country: 'Morocco', cat: Cat.gem, img: 'Kasbah_of_the_Udayas', rating: 4.7, reviews: 4600, blurb: 'Blue-and-white lanes inside a fortress above the Atlantic.', tags: ['Blue and white', 'Kasbah', 'Ocean']),
  Place(id: 'volubilis_meknes', name: 'Volubilis', city: 'Meknes', country: 'Morocco', cat: Cat.historical, img: 'Volubilis', rating: 4.7, reviews: 4100, blurb: 'Roman ruins with mosaics still in place, near Meknes.', price: '\$', tags: ['Roman', 'Mosaics', 'UNESCO']),
  Place(id: 'ouzoud_falls_azilal', name: 'Ouzoud Falls', city: 'Azilal', country: 'Morocco', cat: Cat.gem, img: 'Ouzoud_Falls', rating: 4.7, reviews: 5200, blurb: 'Morocco\'s tallest falls, with Barbary macaques on the trail.', tags: ['Waterfall', 'Monkeys', 'Day trip']),
  Place(id: 'todgha_gorge_tinghir', name: 'Todgha Gorge', city: 'Tinghir', country: 'Morocco', cat: Cat.gem, img: 'Todgha_Gorge', rating: 4.6, reviews: 3100, blurb: 'Towering canyon walls just metres apart.', tags: ['Canyon', 'Climbing', 'Road trip']),
  Place(id: 'caves_of_hercules_tangier', name: 'Caves of Hercules', city: 'Tangier', country: 'Morocco', cat: Cat.attraction, img: 'Caves_of_Hercules', rating: 4.3, reviews: 4800, blurb: 'A sea cave whose opening is shaped like Africa.', price: '\$', tags: ['Sea cave', 'Africa-shaped', 'Coast']),
  Place(id: 'al_mallah_dubai', name: 'Al Mallah', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.restaurant, img: 'Shawarma', rating: 4.5, reviews: 7300, blurb: 'A Satwa shawarma and fresh-juice stop since 1979.', price: '\$', halal: true, tags: ['Halal', 'Shawarma', 'Since 1979']),
  Place(id: 'arabian_tea_house_dubai', name: 'Arabian Tea House', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.restaurant, img: 'Al_Bastakiya', rating: 4.5, reviews: 6200, blurb: 'Emirati breakfasts in a shaded courtyard in Al Fahidi.', price: '\$\$', halal: true, tags: ['Halal', 'Emirati breakfast', 'Courtyard']),
  Place(id: 'al_hadheerah_dubai', name: 'Al Hadheerah', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.restaurant, img: 'Arabian_Desert', rating: 4.7, reviews: 3900, blurb: 'An open-air desert fort restaurant with a live heritage show.', price: '\$\$\$\$', halal: true, tags: ['Halal', 'Desert dinner', 'Live show']),
  Place(id: 'mezlai_abu_dhabi', name: 'Mezlai', city: 'Abu Dhabi', country: 'United Arab Emirates', cat: Cat.restaurant, img: 'Emirates_Palace', rating: 4.6, reviews: 1500, blurb: 'Refined Emirati cuisine inside Emirates Palace.', price: '\$\$\$', halal: true, tags: ['Halal', 'Emirati', 'Fine dining']),
  Place(id: 'jumeirah_mosque_dubai', name: 'Jumeirah Mosque', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.historical, img: 'Jumeirah_Mosque', rating: 4.6, reviews: 5300, blurb: 'A Fatimid-style mosque that welcomes visitors on guided tours.', tags: ['Mosque', 'Open doors', 'Tours']),
  Place(id: 'dubai_frame_dubai', name: 'Dubai Frame', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Dubai_Frame', rating: 4.5, reviews: 9100, blurb: 'A giant golden frame with old Dubai on one side and new Dubai on the other.', price: '\$\$', tags: ['Glass floor', 'Old and new Dubai', 'Views']),
  Place(id: 'dubai_miracle_garden_dubai', name: 'Dubai Miracle Garden', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Dubai_Miracle_Garden', rating: 4.5, reviews: 11800, blurb: 'Over 50 million flowers in giant shapes. Open from November to May.', price: '\$\$', tags: ['Flowers', 'Family', 'Winter']),
  Place(id: 'ain_dubai_dubai', name: 'Ain Dubai', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Ain_Dubai', rating: 4.4, reviews: 4100, blurb: 'The world\'s tallest observation wheel.', price: '\$\$', tags: ['Observation wheel', 'Bluewaters', 'Views']),
  Place(id: 'liwa_oasis_liwa', name: 'Liwa Oasis', city: 'Liwa', country: 'United Arab Emirates', cat: Cat.gem, img: 'Liwa_Oasis', rating: 4.8, reviews: 2900, blurb: 'Some of the highest dunes on earth on the edge of the Empty Quarter.', tags: ['Dunes', 'Moreeb Hill', 'Desert']),
  Place(id: 'saadiyat_beach_abu_dhabi', name: 'Saadiyat Beach', city: 'Abu Dhabi', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Saadiyat_Island', rating: 4.7, reviews: 4200, blurb: 'Soft white sand where hawksbill turtles nest.', tags: ['Beach', 'Turtles', 'Calm']),
  Place(id: 'qasr_al_sarab_liwa', name: 'Qasr Al Sarab', city: 'Liwa', country: 'United Arab Emirates', cat: Cat.stay, img: 'Liwa_Oasis', rating: 4.9, reviews: 1900, blurb: 'A desert fortress resort deep in the Liwa dunes.', price: '\$\$\$\$', tags: ['Desert resort', 'Dunes', 'Pools']),
  Place(id: 'al_maha_desert_resort_dubai', name: 'Al Maha Desert Resort', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.stay, img: 'Dubai_Desert_Conservation_Reserve', rating: 4.8, reviews: 1500, blurb: 'Bedouin-style suites with private pools among wild oryx.', price: '\$\$\$\$', tags: ['Desert', 'Oryx', 'Private pools']),
  Place(id: 'suhail_alula', name: 'Suhail', city: 'AlUla', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'AlUla', rating: 4.6, reviews: 1700, blurb: 'Arabian dishes on a terrace in AlUla Old Town.', price: '\$\$', halal: true, tags: ['Halal', 'Arabian', 'Old Town']),
  Place(id: 'lusin_riyadh', name: 'Lusin', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'Khorovats', rating: 4.6, reviews: 3100, blurb: 'Refined Armenian cuisine in an elegant Riyadh dining room.', price: '\$\$\$', halal: true, tags: ['Halal', 'Armenian', 'Elegant']),
  Place(id: 'al_tazaj_jeddah', name: 'Al Tazaj', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'Grilled_chicken', rating: 4.4, reviews: 9800, blurb: 'The Saudi favourite for charcoal-grilled chicken with garlic sauce.', price: '\$', halal: true, tags: ['Halal', 'Grilled chicken', 'Saudi chain']),
  Place(id: 'jabal_al_nour_makkah', name: 'Jabal al-Nour', city: 'Makkah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Jabal_al-Nour', rating: 4.9, reviews: 8100, blurb: 'The mountain of the Cave of Hira, where the first revelation came to the Prophet ﷺ.', tags: ['Cave of Hira', 'Climb', 'Sacred']),
  Place(id: 'mount_uhud_madinah', name: 'Mount Uhud', city: 'Madinah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Mount_Uhud', rating: 4.9, reviews: 7400, blurb: 'The site of the Battle of Uhud and the resting place of its martyrs.', tags: ['History', 'Martyrs', 'Sacred']),
  Place(id: 'masjid_al_qiblatayn_madinah', name: 'Masjid al-Qiblatayn', city: 'Madinah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Masjid_al-Qiblatayn', rating: 4.9, reviews: 6900, blurb: 'The mosque where the qibla changed from Jerusalem to Makkah.', tags: ['Mosque', 'Two qiblas', 'History']),
  Place(id: 'king_fahd_s_fountain_jeddah', name: 'King Fahd\'s Fountain', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.attraction, img: 'King_Fahd\'s_Fountain', rating: 4.6, reviews: 6100, blurb: 'One of the tallest fountains in the world, best seen lit at night.', tags: ['Fountain', 'Night', 'Corniche']),
  Place(id: 'wadi_hanifa_riyadh', name: 'Wadi Hanifa', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.gem, img: 'Wadi_Hanifa', rating: 4.5, reviews: 3300, blurb: 'A green valley park of walks and picnic spots through western Riyadh.', tags: ['Valley', 'Walks', 'Picnics']),
  Place(id: 'habala_abha', name: 'Habala', city: 'Abha', country: 'Saudi Arabia', cat: Cat.gem, img: 'Habala', rating: 4.6, reviews: 2700, blurb: 'A cliffside village reached by cable car in the Asir mountains.', price: '\$', tags: ['Cable car', 'Hanging village', 'Cliffs']),
  Place(id: 'shubra_palace_taif', name: 'Shubra Palace', city: 'Taif', country: 'Saudi Arabia', cat: Cat.historical, img: 'Shubra_Palace', rating: 4.5, reviews: 1600, blurb: 'A Hejazi palace of carved wooden balconies, now a museum.', price: '\$', tags: ['Palace', 'Hejazi', 'Museum']),
  Place(id: 'umluj_umluj', name: 'Umluj', city: 'Umluj', country: 'Saudi Arabia', cat: Cat.gem, img: 'Umluj', rating: 4.7, reviews: 2200, blurb: 'The Maldives of Saudi Arabia: turquoise Red Sea islands.', tags: ['Islands', 'Red Sea', 'Beaches']),
  Place(id: 'the_oberoi_madinah_madinah', name: 'The Oberoi Madinah', city: 'Madinah', country: 'Saudi Arabia', cat: Cat.stay, img: 'Al-Masjid_an-Nabawi', rating: 4.8, reviews: 3100, blurb: 'Steps from Al-Masjid an-Nabawi, many rooms facing the mosque.', price: '\$\$\$\$', tags: ['Haram view', 'Luxury', 'Pilgrims']),
  Place(id: 'restoran_rebung_kuala_lumpur', name: 'Restoran Rebung', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.restaurant, img: 'Malaysian_cuisine', rating: 4.5, reviews: 4300, blurb: 'A Malay buffet of kampung dishes by celebrity chef Ismail Ahmad.', price: '\$\$', halal: true, tags: ['Halal', 'Malay buffet', 'Chef Ismail']),
  Place(id: 'hameediyah_penang', name: 'Hameediyah', city: 'Penang', country: 'Malaysia', cat: Cat.restaurant, img: 'Nasi_kandar', rating: 4.5, reviews: 6100, blurb: 'Malaysia\'s oldest nasi kandar restaurant, serving since 1907.', price: '\$', halal: true, tags: ['Halal', 'Since 1907', 'Nasi kandar']),
  Place(id: 'kapitan_keling_mosque_penang', name: 'Kapitan Keling Mosque', city: 'Penang', country: 'Malaysia', cat: Cat.historical, img: 'Kapitan_Keling_Mosque', rating: 4.6, reviews: 3100, blurb: 'A 19th-century mosque in George Town\'s heritage zone.', tags: ['Mosque', 'George Town', 'Heritage']),
  Place(id: 'crystal_mosque_kuala_terengganu', name: 'Crystal Mosque', city: 'Kuala Terengganu', country: 'Malaysia', cat: Cat.historical, img: 'Crystal_Mosque', rating: 4.7, reviews: 3600, blurb: 'A mosque of steel and glass glowing on a river island.', tags: ['Mosque', 'Glass', 'River']),
  Place(id: 'penang_hill_penang', name: 'Penang Hill', city: 'Penang', country: 'Malaysia', cat: Cat.attraction, img: 'Penang_Hill', rating: 4.5, reviews: 7100, blurb: 'A funicular up to cool air and island views.', price: '\$', tags: ['Funicular', 'Views', 'Rainforest']),
  Place(id: 'perhentian_islands_terengganu', name: 'Perhentian Islands', city: 'Terengganu', country: 'Malaysia', cat: Cat.gem, img: 'Perhentian_Islands', rating: 4.8, reviews: 4600, blurb: 'Clear water, turtles and white sand off the east coast.', tags: ['Islands', 'Snorkelling', 'Turtles']),
  Place(id: 'the_datai_langkawi_langkawi', name: 'The Datai Langkawi', city: 'Langkawi', country: 'Malaysia', cat: Cat.stay, img: 'Langkawi', rating: 4.9, reviews: 1700, blurb: 'Villas in ancient rainforest above a private bay.', price: '\$\$\$\$', tags: ['Rainforest', 'Beach', 'Villas']),
  Place(id: 'bakmi_gm_jakarta', name: 'Bakmi GM', city: 'Jakarta', country: 'Indonesia', cat: Cat.restaurant, img: 'Bakmi', rating: 4.4, reviews: 6800, blurb: 'Jakarta\'s favourite chicken noodles since 1959.', price: '\$', halal: true, tags: ['Halal', 'Noodles', 'Since 1959']),
  Place(id: 'ayam_taliwang_irama_lombok', name: 'Ayam Taliwang Irama', city: 'Lombok', country: 'Indonesia', cat: Cat.restaurant, img: 'Ayam_taliwang', rating: 4.5, reviews: 2100, blurb: 'Lombok\'s famous spicy grilled chicken.', price: '\$', halal: true, tags: ['Halal', 'Spicy grilled chicken', 'Lombok']),
  Place(id: 'sederhana_jakarta', name: 'Sederhana', city: 'Jakarta', country: 'Indonesia', cat: Cat.restaurant, img: 'Padang_cuisine', rating: 4.4, reviews: 5900, blurb: 'Padang dishes like rendang laid out across your table.', price: '\$', halal: true, tags: ['Halal', 'Padang', 'Rendang']),
  Place(id: 'baiturrahman_grand_mosque_banda_aceh', name: 'Baiturrahman Grand Mosque', city: 'Banda Aceh', country: 'Indonesia', cat: Cat.historical, img: 'Baiturrahman_Grand_Mosque', rating: 4.9, reviews: 3900, blurb: 'Black domes and white walls; the mosque survived the 2004 tsunami.', tags: ['Mosque', 'Black domes', 'Tsunami survivor']),
  Place(id: 'tanah_lot_bali', name: 'Tanah Lot', city: 'Bali', country: 'Indonesia', cat: Cat.historical, img: 'Tanah_Lot', rating: 4.6, reviews: 14100, blurb: 'A temple on a rock in the sea, glowing at sunset.', price: '\$', tags: ['Sea temple', 'Sunset', 'Rock']),
  Place(id: 'kawah_ijen_east_java', name: 'Kawah Ijen', city: 'East Java', country: 'Indonesia', cat: Cat.attraction, img: 'Ijen', rating: 4.8, reviews: 4700, blurb: 'A night hike to blue flames and a turquoise acid lake.', price: '\$', tags: ['Blue fire', 'Crater lake', 'Night hike']),
  Place(id: 'lake_toba_sumatra', name: 'Lake Toba', city: 'Sumatra', country: 'Indonesia', cat: Cat.gem, img: 'Lake_Toba', rating: 4.7, reviews: 3900, blurb: 'A super-volcano lake with an island the size of Singapore.', tags: ['Volcanic lake', 'Island', 'Batak culture']),
  Place(id: 'gili_islands_lombok', name: 'Gili Islands', city: 'Lombok', country: 'Indonesia', cat: Cat.gem, img: 'Gili_Islands', rating: 4.7, reviews: 7300, blurb: 'Three car-free islands where you can snorkel with turtles.', tags: ['Car-free', 'Turtles', 'Snorkelling']),
  Place(id: 'hjh_maimunah_singapore', name: 'Hjh Maimunah', city: 'Singapore', country: 'Singapore', cat: Cat.restaurant, img: 'Nasi_Padang', rating: 4.5, reviews: 3800, blurb: 'Malay and Indonesian nasi padang near Kampong Glam.', price: '\$', halal: true, tags: ['Halal', 'Malay', 'Kampong Glam']),
  Place(id: 'home_cuisine_islamic_restaurant_bangkok', name: 'Home Cuisine Islamic Restaurant', city: 'Bangkok', country: 'Thailand', cat: Cat.restaurant, img: 'Massaman_curry', rating: 4.6, reviews: 2400, blurb: 'Thai-Muslim dishes like massaman curry and biryani in Bang Rak.', price: '\$', halal: true, tags: ['Halal', 'Thai-Muslim', 'Bang Rak']),
  Place(id: 'khao_soi_islam_chiang_mai', name: 'Khao Soi Islam', city: 'Chiang Mai', country: 'Thailand', cat: Cat.restaurant, img: 'Khao_soi', rating: 4.5, reviews: 2100, blurb: 'Halal khao soi curry noodles near the night bazaar.', price: '\$', halal: true, tags: ['Halal', 'Khao soi', 'Old favourite']),
  Place(id: 'abdul_s_roti_shop_phuket', name: 'Abdul\'s Roti Shop', city: 'Phuket', country: 'Thailand', cat: Cat.restaurant, img: 'Roti_canai', rating: 4.6, reviews: 1800, blurb: 'A Phuket Town favourite for roti with curry.', price: '\$', halal: true, tags: ['Halal', 'Roti', 'Breakfast']),
  Place(id: 'phang_nga_bay_phang_nga', name: 'Phang Nga Bay', city: 'Phang Nga', country: 'Thailand', cat: Cat.attraction, img: 'Phang_Nga_Bay', rating: 4.8, reviews: 9900, blurb: 'Limestone towers rising from emerald water.', price: '\$\$', tags: ['Karst islands', 'Kayak', 'James Bond Island']),
  Place(id: 'similan_islands_phang_nga', name: 'Similan Islands', city: 'Phang Nga', country: 'Thailand', cat: Cat.gem, img: 'Similan_Islands', rating: 4.8, reviews: 3600, blurb: 'Some of the best diving in Thailand, open from October to May.', price: '\$\$', tags: ['Diving', 'Granite boulders', 'Marine park']),
  Place(id: 'sukhothai_sukhothai', name: 'Sukhothai', city: 'Sukhothai', country: 'Thailand', cat: Cat.historical, img: 'Sukhothai_Historical_Park', rating: 4.7, reviews: 4800, blurb: 'The first Thai capital, among lotus ponds.', price: '\$', tags: ['UNESCO', 'Ancient capital', 'Lotus ponds']),
  Place(id: 'erawan_falls_kanchanaburi', name: 'Erawan Falls', city: 'Kanchanaburi', country: 'Thailand', cat: Cat.gem, img: 'Erawan_National_Park', rating: 4.7, reviews: 6100, blurb: 'Seven tiers of emerald pools to swim in.', price: '\$', tags: ['Waterfall', 'Seven tiers', 'Swimming']),
  Place(id: 'makan_halal_korean_restaurant_seoul', name: 'Makan Halal Korean Restaurant', city: 'Seoul', country: 'South Korea', cat: Cat.restaurant, img: 'Bibimbap', rating: 4.5, reviews: 1600, blurb: 'Korean barbecue and dakgalbi with halal meat, near the Seoul Central Mosque.', price: '\$\$', halal: true, tags: ['Halal', 'Korean BBQ', 'Itaewon']),
  Place(id: 'hongbinlou_beijing', name: 'Hongbinlou', city: 'Beijing', country: 'China', cat: Cat.restaurant, img: 'Peking_duck', rating: 4.4, reviews: 3200, blurb: 'A historic halal restaurant serving roast duck and lamb since 1853.', price: '\$\$', halal: true, tags: ['Halal', 'Since 1853', 'Roast duck']),
  Place(id: 'niujie_mosque_beijing', name: 'Niujie Mosque', city: 'Beijing', country: 'China', cat: Cat.historical, img: 'Niujie_Mosque', rating: 4.6, reviews: 1900, blurb: 'Beijing\'s oldest mosque, built in Chinese temple style.', tags: ['Mosque', 'Chinese style', '996 AD']),
  Place(id: 'great_mosque_of_xi_an_xi_an', name: 'Great Mosque of Xi\'an', city: 'Xi\'an', country: 'China', cat: Cat.historical, img: 'Great_Mosque_of_Xi\'an', rating: 4.6, reviews: 3400, blurb: 'A tranquil mosque of courtyards and pagodas in the Muslim Quarter.', price: '\$', tags: ['Mosque', 'Chinese style', 'Muslim Quarter']),
  Place(id: 'tunday_kababi_lucknow', name: 'Tunday Kababi', city: 'Lucknow', country: 'India', cat: Cat.restaurant, img: 'Galouti_kebab', rating: 4.6, reviews: 7300, blurb: 'The melt-in-the-mouth galouti kebab, since 1905.', price: '\$', halal: true, tags: ['Halal', 'Galouti kebab', 'Since 1905']),
  Place(id: 'noor_mohammadi_hotel_mumbai', name: 'Noor Mohammadi Hotel', city: 'Mumbai', country: 'India', cat: Cat.restaurant, img: 'Nihari', rating: 4.4, reviews: 4100, blurb: 'A Bhendi Bazaar classic for nalli nihari and biryani.', price: '\$', halal: true, tags: ['Halal', 'Mughlai', 'Bhendi Bazaar']),
  Place(id: 'arsalan_kolkata', name: 'Arsalan', city: 'Kolkata', country: 'India', cat: Cat.restaurant, img: 'Biryani', rating: 4.5, reviews: 6800, blurb: 'Kolkata biryani with the famous potato.', price: '\$', halal: true, tags: ['Halal', 'Kolkata biryani', 'Potato']),
  Place(id: 'bara_imambara_lucknow', name: 'Bara Imambara', city: 'Lucknow', country: 'India', cat: Cat.historical, img: 'Lucknow', rating: 4.7, reviews: 6300, blurb: 'A Nawabi complex with a vast vaulted hall and a maze.', price: '\$', tags: ['Nawabi', 'Labyrinth', 'Architecture']),
  Place(id: 'humayun_s_tomb_delhi', name: 'Humayun\'s Tomb', city: 'Delhi', country: 'India', cat: Cat.historical, img: 'Humayun\'s_Tomb', rating: 4.8, reviews: 13600, blurb: 'The garden tomb that inspired the Taj Mahal.', price: '\$', tags: ['Mughal', 'UNESCO', 'Gardens']),
  Place(id: 'qutub_minar_delhi', name: 'Qutub Minar', city: 'Delhi', country: 'India', cat: Cat.historical, img: 'Qutb_Minar', rating: 4.6, reviews: 14200, blurb: 'A 73-metre minaret from 1193 with carved calligraphy.', price: '\$', tags: ['Minaret', 'UNESCO', '12th century']),
  Place(id: 'fatehpur_sikri_agra', name: 'Fatehpur Sikri', city: 'Agra', country: 'India', cat: Cat.historical, img: 'Fatehpur_Sikri', rating: 4.7, reviews: 7900, blurb: 'Akbar\'s red sandstone capital, near Agra.', price: '\$', tags: ['Mughal city', 'UNESCO', 'Day trip']),
  Place(id: 'mehrangarh_fort_jodhpur', name: 'Mehrangarh Fort', city: 'Jodhpur', country: 'India', cat: Cat.historical, img: 'Mehrangarh', rating: 4.8, reviews: 9200, blurb: 'A towering fort above the blue houses of Jodhpur.', price: '\$', tags: ['Fort', 'Blue city', 'Views']),
  Place(id: 'dal_lake_srinagar', name: 'Dal Lake', city: 'Srinagar', country: 'India', cat: Cat.attraction, img: 'Dal_Lake', rating: 4.6, reviews: 6400, blurb: 'Glide across the lake by shikara boat at sunrise.', tags: ['Shikara', 'Houseboats', 'Mountains']),
  Place(id: 'gulmarg_kashmir', name: 'Gulmarg', city: 'Kashmir', country: 'India', cat: Cat.gem, img: 'Gulmarg', rating: 4.7, reviews: 4100, blurb: 'Flower meadows in summer and one of Asia\'s highest gondolas.', tags: ['Meadows', 'Gondola', 'Snow']),
  Place(id: 'munnar_kerala', name: 'Munnar', city: 'Kerala', country: 'India', cat: Cat.gem, img: 'Munnar', rating: 4.7, reviews: 5600, blurb: 'Rolling tea estates in the misty Western Ghats.', tags: ['Tea hills', 'Mist', 'Hiking']),
  Place(id: 'hotel_de_pilawoos_colombo', name: 'Hotel De Pilawoos', city: 'Colombo', country: 'Sri Lanka', cat: Cat.restaurant, img: 'Kottu', rating: 4.4, reviews: 3300, blurb: 'Colombo\'s famous late-night kottu roti.', price: '\$', halal: true, tags: ['Halal', 'Kottu', 'Late night']),
  Place(id: 'jasmin_1_sydney', name: 'Jasmin 1', city: 'Sydney', country: 'Australia', cat: Cat.restaurant, img: 'Lebanese_cuisine', rating: 4.4, reviews: 3600, blurb: 'Generous Lebanese plates in Sydney\'s Lakemba.', price: '\$', halal: true, tags: ['Halal', 'Lebanese', 'Lakemba']),
  Place(id: 'tiba_s_melbourne', name: 'Tiba\'s', city: 'Melbourne', country: 'Australia', cat: Cat.restaurant, img: 'Falafel', rating: 4.5, reviews: 2900, blurb: 'An alcohol-free Lebanese family restaurant in Brunswick.', price: '\$', halal: true, tags: ['Halal', 'Lebanese', 'Alcohol-free']),
  Place(id: 'auburn_gallipoli_mosque_sydney', name: 'Auburn Gallipoli Mosque', city: 'Sydney', country: 'Australia', cat: Cat.historical, img: 'Auburn_Gallipoli_Mosque', rating: 4.7, reviews: 1200, blurb: 'A large Ottoman-style mosque in western Sydney.', tags: ['Mosque', 'Ottoman style', 'Open days']),
  Place(id: 'lahore_tikka_house_toronto', name: 'Lahore Tikka House', city: 'Toronto', country: 'Canada', cat: Cat.restaurant, img: 'Tikka_(food)', rating: 4.3, reviews: 5200, blurb: 'A colourful Pakistani grill house in Toronto\'s Gerrard India Bazaar.', price: '\$', halal: true, tags: ['Halal', 'Pakistani', 'Little India']),
  Place(id: 'bo_kaap_kombuis_cape_town', name: 'Bo-Kaap Kombuis', city: 'Cape Town', country: 'South Africa', cat: Cat.restaurant, img: 'Bo-Kaap', rating: 4.6, reviews: 2700, blurb: 'Cape Malay curries with views over Bo-Kaap and Table Mountain.', price: '\$\$', halal: true, tags: ['Halal', 'Cape Malay', 'Mountain views']),
  Place(id: 'al_quds_restaurant_amman', name: 'Al Quds Restaurant', city: 'Amman', country: 'Jordan', cat: Cat.restaurant, img: 'Falafel', rating: 4.5, reviews: 3100, blurb: 'A downtown Amman classic for mansaf and Arabic sweets since 1966.', price: '\$', halal: true, tags: ['Halal', 'Since 1966', 'Downtown']),
  Place(id: 'reem_al_bawadi_shawarma_amman', name: 'Reem Al-Bawadi Shawarma', city: 'Amman', country: 'Jordan', cat: Cat.restaurant, img: 'Shawarma', rating: 4.6, reviews: 4800, blurb: 'Amman\'s legendary shawarma stand at the Second Circle, with a queue at every hour.', price: '\$', halal: true, tags: ['Halal', 'Shawarma', 'Second Circle']),
  Place(id: 'damasca_one_doha', name: 'Damasca One', city: 'Doha', country: 'Qatar', cat: Cat.restaurant, img: 'Syrian_cuisine', rating: 4.5, reviews: 3200, blurb: 'Syrian grills and mezze in a lively Souq Waqif setting.', price: '\$\$', halal: true, tags: ['Halal', 'Syrian', 'Souq Waqif']),
  Place(id: 'freej_swaileh_kuwait_city', name: 'Freej Swaileh', city: 'Kuwait City', country: 'Kuwait', cat: Cat.restaurant, img: 'Machboos', rating: 4.5, reviews: 2900, blurb: 'Traditional Kuwaiti machboos and harees.', price: '\$\$', halal: true, tags: ['Halal', 'Kuwaiti', 'Machboos']),
  Place(id: 'burns_road_food_street_karachi', name: 'Burns Road Food Street', city: 'Karachi', country: 'Pakistan', cat: Cat.restaurant, img: 'Nihari', rating: 4.5, reviews: 4200, blurb: 'Karachi\'s historic food street for nihari, rabri and bun kebab.', price: '\$', halal: true, tags: ['Halal', 'Street food', 'Nihari']),
  Place(id: 'cevabdzinica_hodzic_sarajevo', name: 'Ćevabdžinica Hodžić', city: 'Sarajevo', country: 'Bosnia and Herzegovina', cat: Cat.restaurant, img: 'Ćevapi', rating: 4.6, reviews: 3700, blurb: 'Ćevapi in fresh somun bread in the old bazaar.', price: '\$', halal: true, tags: ['Halal', 'Ćevapi', 'Baščaršija']),
  Place(id: 'tatarskaya_usadba_kazan', name: 'Tatarskaya Usadba', city: 'Kazan', country: 'Russia', cat: Cat.restaurant, img: 'Tatar_cuisine', rating: 4.5, reviews: 2300, blurb: 'Tatar dishes like echpochmak and chak-chak in a wooden manor.', price: '\$\$', halal: true, tags: ['Halal', 'Tatar', 'Echpochmak']),
  Place(id: 'moscow_cathedral_mosque_moscow', name: 'Moscow Cathedral Mosque', city: 'Moscow', country: 'Russia', cat: Cat.historical, img: 'Moscow_Cathedral_Mosque', rating: 4.7, reviews: 2600, blurb: 'One of Europe\'s largest mosques, with gilded domes.', tags: ['Mosque', 'Gold domes', 'Large']),
  Place(id: 'mykonos_town_mykonos', name: 'Mykonos Town', city: 'Mykonos', country: 'Greece', cat: Cat.gem, img: 'Mykonos', rating: 4.6, reviews: 13200, blurb: 'Whitewashed lanes, windmills and Little Venice at sunset.', tags: ['Windmills', 'Little Venice', 'Whitewashed']),
  Place(id: 'medieval_city_of_rhodes_rhodes', name: 'Medieval City of Rhodes', city: 'Rhodes', country: 'Greece', cat: Cat.historical, img: 'Rhodes', rating: 4.8, reviews: 8600, blurb: 'The best-preserved medieval town in Europe.', tags: ['Knights', 'UNESCO', 'Walls']),
  Place(id: 'temple_of_poseidon_sounion', name: 'Temple of Poseidon', city: 'Sounion', country: 'Greece', cat: Cat.historical, img: 'Cape_Sounion', rating: 4.8, reviews: 7400, blurb: 'A marble temple on a cape. Arrive for sunset.', price: '\$', tags: ['Temple', 'Sunset', 'Coast']),
  Place(id: 'elafonisi_crete', name: 'Elafonisi', city: 'Crete', country: 'Greece', cat: Cat.gem, img: 'Elafonisi', rating: 4.8, reviews: 6200, blurb: 'Shallow lagoons and pink-tinted sand.', tags: ['Pink sand', 'Lagoon', 'Family']),
  Place(id: 'samaria_gorge_crete', name: 'Samaria Gorge', city: 'Crete', country: 'Greece', cat: Cat.attraction, img: 'Samaria_Gorge', rating: 4.8, reviews: 5800, blurb: 'A 16 km hike down one of Europe\'s longest gorges to the sea.', price: '\$', tags: ['Hike', 'Gorge', 'National park']),
  Place(id: 'al_wahbah_crater_taif', name: 'Al Wahbah Crater', city: 'Taif', country: 'Saudi Arabia', cat: Cat.gem, img: 'Al_Wahbah_crater', rating: 4.7, reviews: 1900, blurb: 'A 250-metre-deep volcanic crater with a white salt floor. Hike down at sunrise.', tags: ['Crater', 'Hiking', 'Salt flat']),
  Place(id: 'al_soudah_abha', name: 'Al Soudah', city: 'Abha', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Asir_National_Park', rating: 4.7, reviews: 3400, blurb: 'The Kingdom\'s highest peaks wrapped in cloud, with cable cars and cool summer air.', tags: ['Mountains', 'Hiking', 'Family']),
  Place(id: 'obhur_jeddah', name: 'Obhur', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Jeddah', rating: 4.5, reviews: 4800, blurb: 'Jeddah\'s Red Sea creek of beach clubs, boat trips and coral snorkelling.', tags: ['Beach', 'Family', 'Snorkelling']),
  Place(id: 'wadi_disah_tabuk', name: 'Wadi Disah', city: 'Tabuk', country: 'Saudi Arabia', cat: Cat.gem, img: 'Tabuk_Province', rating: 4.8, reviews: 1700, blurb: 'A palm-filled canyon of towering sandstone pillars in the north-west.', tags: ['Canyon', 'Hiking', 'Palms']),
  Place(id: 'dumat_al_jandal_al_jawf', name: 'Dumat al-Jandal', city: 'Al-Jawf', country: 'Saudi Arabia', cat: Cat.historical, img: 'Dumat_al-Jandal', rating: 4.6, reviews: 900, blurb: 'An ancient oasis town with a stone-built old quarter.', tags: ['Ancient oasis', 'Old town', 'History']),
  Place(id: 'marid_castle_al_jawf', name: 'Marid Castle', city: 'Al-Jawf', country: 'Saudi Arabia', cat: Cat.historical, img: 'Marid_Castle', rating: 4.5, reviews: 800, blurb: 'A stone fortress dating back nearly two thousand years.', tags: ['Fort', 'Free', 'History']),
  Place(id: 'ithra_dhahran', name: 'Ithra', city: 'Dhahran', country: 'Saudi Arabia', cat: Cat.attraction, img: 'King_Abdulaziz_Center_for_World_Culture', rating: 4.8, reviews: 6200, blurb: 'The King Abdulaziz Center for World Culture: museums, a library and a children\'s museum.', price: '\$', tags: ['Museum', 'Family', 'Architecture']),
  Place(id: 'al_rahma_mosque_jeddah', name: 'Al Rahma Mosque', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Al-Rahmah_Mosque', rating: 4.8, reviews: 6900, blurb: 'The floating mosque on the Jeddah Corniche, magical at sunset.', tags: ['Floating mosque', 'Free', 'Corniche']),
  Place(id: 'kudu_riyadh', name: 'Kudu', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'Kudu_(restaurant)', rating: 4.3, reviews: 7200, blurb: 'Saudi Arabia\'s home-grown fast-food favourite since 1988.', price: '\$', halal: true, tags: ['Halal', 'Saudi chain', 'Sandwiches']),
  Place(id: 'herfy_riyadh', name: 'Herfy', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'Hamburger', rating: 4.2, reviews: 6800, blurb: 'The Saudi burger chain everyone grew up with.', price: '\$', halal: true, tags: ['Halal', 'Burgers', 'Saudi chain']),
  Place(id: 'shebara_resort_red_sea', name: 'Shebara Resort', city: 'Red Sea', country: 'Saudi Arabia', cat: Cat.stay, img: 'Red_Sea_Project', rating: 4.9, reviews: 600, blurb: 'Mirrored overwater villas on a Red Sea island.', price: '\$\$\$\$', tags: ['Overwater villas', 'Red Sea', 'Beach']),
  Place(id: 'dubai_aquarium_underwater_zoo_dubai', name: 'Dubai Aquarium & Underwater Zoo', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Dubai_Aquarium_and_Underwater_Zoo', rating: 4.6, reviews: 12100, blurb: 'A giant tank of sharks and rays inside Dubai Mall.', price: '\$\$', tags: ['Aquarium', 'Family', 'Sharks']),
  Place(id: 'ferrari_world_abu_dhabi', name: 'Ferrari World', city: 'Abu Dhabi', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Ferrari_World', rating: 4.6, reviews: 10900, blurb: 'An indoor theme park with one of the world\'s fastest roller coasters.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Roller coaster']),
  Place(id: 'jumeirah_beach_dubai', name: 'Jumeirah Beach', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Jumeirah_Beach', rating: 4.6, reviews: 9800, blurb: 'Soft sand with the Burj Al Arab on the horizon. Free and family-friendly.', tags: ['Beach', 'Free', 'Family']),
  Place(id: 'global_village_dubai', name: 'Global Village', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Global_Village_(Dubai)', rating: 4.6, reviews: 13700, blurb: 'Pavilions from 90 cultures, food stalls and shows, open from October to April.', price: '\$', tags: ['Family', 'Night', 'Food']),
  Place(id: 'al_ain_oasis_al_ain', name: 'Al Ain Oasis', city: 'Al Ain', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Al_Ain_Oasis', rating: 4.6, reviews: 3900, blurb: 'Shaded paths through 147,000 date palms and ancient falaj channels.', tags: ['UNESCO', 'Free', 'Palm groves']),
  Place(id: 'jebel_hafeet_al_ain', name: 'Jebel Hafeet', city: 'Al Ain', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Jebel_Hafeet', rating: 4.7, reviews: 4400, blurb: 'A winding mountain road to sunset views over the desert.', tags: ['Mountain road', 'Hiking', 'Sunset']),
  Place(id: 'sharjah_museum_of_islamic_civilization_sharjah', name: 'Sharjah Museum of Islamic Civilization', city: 'Sharjah', country: 'United Arab Emirates', cat: Cat.historical, img: 'Sharjah_Museum_of_Islamic_Civilization', rating: 4.7, reviews: 3100, blurb: 'Islamic science, art and faith under a golden mosaic dome.', price: '\$', tags: ['Museum', 'Islamic art', 'Golden dome']),
  Place(id: 'operation_falafel_dubai', name: 'Operation Falafel', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.restaurant, img: 'Falafel', rating: 4.4, reviews: 5200, blurb: 'Arabic street food done well: falafel, manakish and shawarma.', price: '\$', halal: true, tags: ['Halal', 'Falafel', 'Arabic street food']),
  Place(id: 'kaputas_beach_kas', name: 'Kaputaş Beach', city: 'Kaş', country: 'Turkey', cat: Cat.attraction, img: 'Kaputaş_Beach', rating: 4.8, reviews: 6400, blurb: 'A turquoise cove at the foot of the cliffs on the Kaş–Kalkan road.', tags: ['Beach', 'Turquoise', 'Free']),
  Place(id: 'lycian_way_fethiye', name: 'Lycian Way', city: 'Fethiye', country: 'Turkey', cat: Cat.attraction, img: 'Lycian_Way', rating: 4.8, reviews: 3100, blurb: 'A 540 km coastal trail past ruins and hidden beaches. Walk a day section.', tags: ['Hiking', 'Trail', 'Coast']),
  Place(id: 'miniaturk_istanbul', name: 'Miniatürk', city: 'Istanbul', country: 'Turkey', cat: Cat.attraction, img: 'Miniatürk', rating: 4.4, reviews: 5700, blurb: 'Turkey\'s landmarks in miniature, a hit with children.', price: '\$', tags: ['Family', 'Miniatures', 'Park']),
  Place(id: 'gulhane_park_istanbul', name: 'Gülhane Park', city: 'Istanbul', country: 'Turkey', cat: Cat.attraction, img: 'Gülhane_Park', rating: 4.6, reviews: 9800, blurb: 'A leafy park beside Topkapı, full of tulips in April.', tags: ['Free', 'Family', 'Tulips']),
  Place(id: 'rustem_pasha_mosque_istanbul', name: 'Rüstem Pasha Mosque', city: 'Istanbul', country: 'Turkey', cat: Cat.historical, img: 'Rüstem_Pasha_Mosque', rating: 4.8, reviews: 4600, blurb: 'A small mosque covered entirely in Iznik tiles above the spice bazaar.', tags: ['Iznik tiles', 'Mosque', 'Free']),
  Place(id: 'selimiye_mosque_edirne', name: 'Selimiye Mosque', city: 'Edirne', country: 'Turkey', cat: Cat.historical, img: 'Edirne', rating: 4.9, reviews: 5300, blurb: 'Mimar Sinan\'s own favourite masterpiece and a UNESCO site.', tags: ['Sinan', 'UNESCO', 'Mosque']),
  Place(id: 'karadeniz_doner_asm_usta_istanbul', name: 'Karadeniz Döner Asım Usta', city: 'Istanbul', country: 'Turkey', cat: Cat.restaurant, img: 'Döner_kebab', rating: 4.6, reviews: 6100, blurb: 'A Beşiktaş legend for döner in fresh bread. Arrive before it sells out.', price: '\$', halal: true, tags: ['Halal', 'Döner', 'Beşiktaş']),
  Place(id: 'tokyo_disneyland_urayasu', name: 'Tokyo Disneyland', city: 'Urayasu', country: 'Japan', cat: Cat.attraction, img: 'Tokyo_Disneyland', rating: 4.7, reviews: 27300, blurb: 'Japan\'s Disney park, famous for its parades and spotless service.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Parades']),
  Place(id: 'tokyo_skytree_tokyo', name: 'Tokyo Skytree', city: 'Tokyo', country: 'Japan', cat: Cat.attraction, img: 'Tokyo_Skytree', rating: 4.6, reviews: 18800, blurb: 'The world\'s tallest tower, with decks at 350 and 450 metres.', price: '\$\$', tags: ['Views', 'Family', 'Tallest tower']),
  Place(id: 'ueno_park_tokyo', name: 'Ueno Park', city: 'Tokyo', country: 'Japan', cat: Cat.attraction, img: 'Ueno_Park', rating: 4.5, reviews: 12300, blurb: 'Museums, a zoo and cherry blossoms in one big park.', tags: ['Free', 'Family', 'Museums']),
  Place(id: 'kumano_kodo_tanabe', name: 'Kumano Kodō', city: 'Tanabe', country: 'Japan', cat: Cat.attraction, img: 'Kumano_Kodō', rating: 4.9, reviews: 2600, blurb: 'Ancient pilgrimage trails through cedar forests to sacred shrines.', tags: ['Hiking', 'UNESCO', 'Pilgrimage trail']),
  Place(id: 'miyako_island_okinawa', name: 'Miyako Island', city: 'Okinawa', country: 'Japan', cat: Cat.attraction, img: 'Miyakojima,_Okinawa', rating: 4.8, reviews: 3800, blurb: 'Some of Japan\'s whitest beaches and clearest water.', tags: ['Beach', 'Snorkelling', 'Bridges']),
  Place(id: 'jardin_du_luxembourg_paris', name: 'Jardin du Luxembourg', city: 'Paris', country: 'France', cat: Cat.attraction, img: 'Jardin_du_Luxembourg', rating: 4.8, reviews: 17200, blurb: 'Classic Paris gardens with toy sailboats on the pond.', tags: ['Free', 'Family', 'Gardens']),
  Place(id: 'calanques_national_park_marseille', name: 'Calanques National Park', city: 'Marseille', country: 'France', cat: Cat.attraction, img: 'Calanques_National_Park', rating: 4.8, reviews: 7400, blurb: 'Limestone coves with turquoise water. Hike in and swim.', tags: ['Hiking', 'Beach', 'Coves']),
  Place(id: 'cite_des_sciences_paris', name: 'Cité des Sciences', city: 'Paris', country: 'France', cat: Cat.attraction, img: 'Cité_des_Sciences_et_de_l\'Industrie', rating: 4.5, reviews: 8100, blurb: 'Europe\'s biggest science museum, with a children\'s city.', price: '\$\$', tags: ['Family', 'Science', 'Museum']),
  Place(id: 'palais_garnier_paris', name: 'Palais Garnier', city: 'Paris', country: 'France', cat: Cat.historical, img: 'Palais_Garnier', rating: 4.8, reviews: 13900, blurb: 'The gilded opera house that inspired The Phantom of the Opera.', price: '\$\$', tags: ['Opera house', 'Gilded', 'Tours']),
  Place(id: 'villa_borghese_rome', name: 'Villa Borghese', city: 'Rome', country: 'Italy', cat: Cat.attraction, img: 'Villa_Borghese_gardens', rating: 4.7, reviews: 13400, blurb: 'Rome\'s green heart, with rowing boats, bikes and the Borghese Gallery.', tags: ['Free', 'Family', 'Park']),
  Place(id: 'path_of_the_gods_amalfi_coast', name: 'Path of the Gods', city: 'Amalfi Coast', country: 'Italy', cat: Cat.attraction, img: 'Amalfi_Coast', rating: 4.9, reviews: 6100, blurb: 'A cliff trail high above Positano with endless sea views.', tags: ['Hiking', 'Sea views', 'Trail']),
  Place(id: 'gardaland_lake_garda', name: 'Gardaland', city: 'Lake Garda', country: 'Italy', cat: Cat.attraction, img: 'Gardaland', rating: 4.5, reviews: 8800, blurb: 'Italy\'s favourite theme park on the shores of Lake Garda.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Rides']),
  Place(id: 'spanish_steps_rome', name: 'Spanish Steps', city: 'Rome', country: 'Italy', cat: Cat.historical, img: 'Spanish_Steps', rating: 4.5, reviews: 19600, blurb: '135 steps rising from Piazza di Spagna.', tags: ['Free', 'Iconic', 'Piazza']),
  Place(id: 'playa_de_las_catedrales_galicia', name: 'Playa de las Catedrales', city: 'Galicia', country: 'Spain', cat: Cat.attraction, img: 'Ribadeo', rating: 4.8, reviews: 5200, blurb: 'Cathedral-like rock arches you can walk under at low tide.', tags: ['Beach', 'Arches', 'Low tide']),
  Place(id: 'portaventura_salou', name: 'PortAventura', city: 'Salou', country: 'Spain', cat: Cat.attraction, img: 'PortAventura_Park', rating: 4.6, reviews: 13800, blurb: 'One of Europe\'s biggest theme parks, near Barcelona.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Roller coasters']),
  Place(id: 'teide_national_park_tenerife', name: 'Teide National Park', city: 'Tenerife', country: 'Spain', cat: Cat.attraction, img: 'Teide_National_Park', rating: 4.9, reviews: 10700, blurb: 'Spain\'s highest peak above a lunar landscape. Take the cable car.', tags: ['Volcano', 'Hiking', 'UNESCO']),
  Place(id: 'montserrat_barcelona', name: 'Montserrat', city: 'Barcelona', country: 'Spain', cat: Cat.attraction, img: 'Montserrat_(mountain)', rating: 4.8, reviews: 9800, blurb: 'A saw-toothed mountain with a monastery and dramatic trails.', price: '\$', tags: ['Hiking', 'Monastery', 'Mountains']),
  Place(id: 'hyde_park_london', name: 'Hyde Park', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'Hyde_Park,_London', rating: 4.7, reviews: 21100, blurb: 'Row on the Serpentine and walk to Kensington Palace.', tags: ['Free', 'Family', 'Park']),
  Place(id: 'ben_nevis_fort_william', name: 'Ben Nevis', city: 'Fort William', country: 'United Kingdom', cat: Cat.attraction, img: 'Ben_Nevis', rating: 4.8, reviews: 4600, blurb: 'Britain\'s highest mountain, a full-day hike.', tags: ['Hiking', 'Highest peak', 'Highlands']),
  Place(id: 'warner_bros_studio_tour_watford', name: 'Warner Bros. Studio Tour', city: 'Watford', country: 'United Kingdom', cat: Cat.attraction, img: 'Warner_Bros._Studios,_Leavesden', rating: 4.8, reviews: 16300, blurb: 'Walk through the real Harry Potter sets.', price: '\$\$\$', tags: ['Family', 'Harry Potter', 'Film sets']),
  Place(id: 'seven_sisters_sussex', name: 'Seven Sisters', city: 'Sussex', country: 'United Kingdom', cat: Cat.attraction, img: 'Seven_Sisters,_Sussex', rating: 4.8, reviews: 5900, blurb: 'White chalk cliffs above the Channel, with a walk along the top.', tags: ['Hiking', 'Chalk cliffs', 'Beach']),
  Place(id: 'science_museum_london', name: 'Science Museum', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'Science_Museum,_London', rating: 4.7, reviews: 15400, blurb: 'Free, hands-on and loved by children.', tags: ['Free', 'Family', 'Science']),
  Place(id: 'national_museum_of_natural_history_washington_d_c', name: 'National Museum of Natural History', city: 'Washington, D.C.', country: 'United States', cat: Cat.attraction, img: 'National_Museum_of_Natural_History', rating: 4.8, reviews: 14800, blurb: 'Dinosaurs and the Hope Diamond, free to visit.', tags: ['Free', 'Family', 'Dinosaurs']),
  Place(id: 'disneyland_anaheim', name: 'Disneyland', city: 'Anaheim', country: 'United States', cat: Cat.attraction, img: 'Disneyland', rating: 4.7, reviews: 33100, blurb: 'Walt Disney\'s original park, opened in 1955.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Original']),
  Place(id: 'miami_beach_miami', name: 'Miami Beach', city: 'Miami', country: 'United States', cat: Cat.attraction, img: 'Miami_Beach,_Florida', rating: 4.5, reviews: 14600, blurb: 'Wide sand and pastel art-deco hotels along Ocean Drive.', tags: ['Beach', 'Art deco', 'Free']),
  Place(id: 'angels_landing_springdale', name: 'Angels Landing', city: 'Springdale', country: 'United States', cat: Cat.attraction, img: 'Angels_Landing', rating: 4.9, reviews: 5400, blurb: 'A thrilling chain-assisted climb above Zion Canyon. Permit required.', tags: ['Hiking', 'Chains', 'Views']),
  Place(id: 'griffith_observatory_los_angeles', name: 'Griffith Observatory', city: 'Los Angeles', country: 'United States', cat: Cat.attraction, img: 'Griffith_Observatory', rating: 4.8, reviews: 18200, blurb: 'Free telescopes and the best view of the Hollywood Sign.', tags: ['Free', 'Family', 'City views']),
  Place(id: 'giftun_island_hurghada', name: 'Giftun Island', city: 'Hurghada', country: 'Egypt', cat: Cat.attraction, img: 'Giftun_Islands', rating: 4.6, reviews: 4300, blurb: 'White beaches and reefs a short boat ride from Hurghada.', price: '\$\$', tags: ['Beach', 'Snorkelling', 'Boat trip']),
  Place(id: 'mount_sinai_saint_catherine', name: 'Mount Sinai', city: 'Saint Catherine', country: 'Egypt', cat: Cat.attraction, img: 'Mount_Sinai', rating: 4.8, reviews: 6100, blurb: 'A night climb to watch sunrise over the Sinai mountains.', tags: ['Hiking', 'Sunrise', 'Sacred']),
  Place(id: 'al_azhar_park_cairo', name: 'Al-Azhar Park', city: 'Cairo', country: 'Egypt', cat: Cat.attraction, img: 'Cairo_Citadel', rating: 4.6, reviews: 7800, blurb: 'Green gardens with views over the minarets of Islamic Cairo.', price: '\$', tags: ['Family', 'Gardens', 'Views']),
  Place(id: 'zooba_cairo', name: 'Zooba', city: 'Cairo', country: 'Egypt', cat: Cat.restaurant, img: 'Koshary', rating: 4.4, reviews: 4100, blurb: 'Modern Egyptian street food: koshary, taameya and hawawshi.', price: '\$', halal: true, tags: ['Halal', 'Egyptian street food', 'Modern']),
  Place(id: 'legzira_beach_sidi_ifni', name: 'Legzira Beach', city: 'Sidi Ifni', country: 'Morocco', cat: Cat.attraction, img: 'Sidi_Ifni', rating: 4.7, reviews: 2900, blurb: 'Red rock arches on a wild Atlantic beach.', tags: ['Beach', 'Rock arch', 'Sunset']),
  Place(id: 'toubkal_imlil', name: 'Toubkal', city: 'Imlil', country: 'Morocco', cat: Cat.attraction, img: 'Toubkal', rating: 4.8, reviews: 2800, blurb: 'North Africa\'s highest peak, a two-day trek from Imlil.', tags: ['Hiking', 'Atlas', 'Summit']),
  Place(id: 'agadir_beach_agadir', name: 'Agadir Beach', city: 'Agadir', country: 'Morocco', cat: Cat.attraction, img: 'Agadir', rating: 4.5, reviews: 5600, blurb: 'A long sandy bay with a family-friendly promenade.', tags: ['Beach', 'Family', 'Promenade']),
  Place(id: 'wadi_mujib_dead_sea', name: 'Wadi Mujib', city: 'Dead Sea', country: 'Jordan', cat: Cat.attraction, img: 'Wadi_Mujib', rating: 4.8, reviews: 4100, blurb: 'Wade and climb up a narrow canyon river to a waterfall.', price: '\$', tags: ['Hiking', 'Canyon', 'Water trail']),
  Place(id: 'maya_bay_krabi', name: 'Maya Bay', city: 'Krabi', country: 'Thailand', cat: Cat.attraction, img: 'Maya_Bay', rating: 4.6, reviews: 9300, blurb: 'The famous cliff-ringed bay, now protected with limited visits.', price: '\$\$', tags: ['Beach', 'Cliffs', 'Protected']),
  Place(id: 'doi_inthanon_chiang_mai', name: 'Doi Inthanon', city: 'Chiang Mai', country: 'Thailand', cat: Cat.attraction, img: 'Doi_Inthanon', rating: 4.7, reviews: 5400, blurb: 'Thailand\'s highest mountain, with cloud forest trails.', price: '\$', tags: ['Hiking', 'Highest peak', 'Waterfalls']),
  Place(id: 'safari_world_bangkok', name: 'Safari World', city: 'Bangkok', country: 'Thailand', cat: Cat.attraction, img: 'Safari_World', rating: 4.4, reviews: 8800, blurb: 'A drive-through safari and marine park on Bangkok\'s edge.', price: '\$\$', tags: ['Family', 'Safari', 'Animals']),
  Place(id: 'lumphini_park_bangkok', name: 'Lumphini Park', city: 'Bangkok', country: 'Thailand', cat: Cat.attraction, img: 'Lumphini_Park', rating: 4.6, reviews: 9100, blurb: 'Bangkok\'s green lung, with paddle boats and monitor lizards.', tags: ['Free', 'Family', 'Lake']),
  Place(id: 'sunway_lagoon_kuala_lumpur', name: 'Sunway Lagoon', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.attraction, img: 'Sunway_Lagoon', rating: 4.4, reviews: 8100, blurb: 'A water and theme park in a former tin mine.', price: '\$\$', tags: ['Theme park', 'Family', 'Water park']),
  Place(id: 'klcc_park_kuala_lumpur', name: 'KLCC Park', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.attraction, img: 'KLCC_Park', rating: 4.6, reviews: 9700, blurb: 'A free park below the Petronas Towers with a children\'s pool.', tags: ['Free', 'Family', 'Fountains']),
  Place(id: 'pantai_cenang_langkawi', name: 'Pantai Cenang', city: 'Langkawi', country: 'Malaysia', cat: Cat.attraction, img: 'Langkawi', rating: 4.5, reviews: 5300, blurb: 'Langkawi\'s liveliest beach, with sunset views and water sports.', tags: ['Beach', 'Sunset', 'Family']),
  Place(id: 'nasi_lemak_wanjo_kuala_lumpur', name: 'Nasi Lemak Wanjo', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.restaurant, img: 'Nasi_lemak', rating: 4.5, reviews: 4900, blurb: 'A Kampung Baru institution for nasi lemak since the 1960s.', price: '\$', halal: true, tags: ['Halal', 'Nasi lemak', 'Kampung Baru']),
  Place(id: 'nusa_dua_beach_bali', name: 'Nusa Dua Beach', city: 'Bali', country: 'Indonesia', cat: Cat.attraction, img: 'Nusa_Dua', rating: 4.6, reviews: 6700, blurb: 'Calm, clear water ideal for families.', tags: ['Beach', 'Family', 'Calm water']),
  Place(id: 'mount_rinjani_lombok', name: 'Mount Rinjani', city: 'Lombok', country: 'Indonesia', cat: Cat.attraction, img: 'Mount_Rinjani', rating: 4.8, reviews: 3300, blurb: 'A multi-day trek to a crater lake on Indonesia\'s second-highest volcano.', price: '\$\$', tags: ['Hiking', 'Volcano', 'Crater lake']),
  Place(id: 'taman_mini_indonesia_indah_jakarta', name: 'Taman Mini Indonesia Indah', city: 'Jakarta', country: 'Indonesia', cat: Cat.attraction, img: 'Taman_Mini_Indonesia_Indah', rating: 4.4, reviews: 6200, blurb: 'All of Indonesia\'s islands and cultures in one big park.', price: '\$', tags: ['Family', 'Culture park', 'Museums']),
  Place(id: 'victory_restaurant_singapore', name: 'Victory Restaurant', city: 'Singapore', country: 'Singapore', cat: Cat.restaurant, img: 'Murtabak', rating: 4.4, reviews: 3100, blurb: 'A North Road favourite for murtabak and biryani opposite Sultan Mosque.', price: '\$', halal: true, tags: ['Halal', 'Murtabak', 'Arab Street']),
  Place(id: 'aspire_park_doha', name: 'Aspire Park', city: 'Doha', country: 'Qatar', cat: Cat.attraction, img: 'Aspire_Park', rating: 4.6, reviews: 5100, blurb: 'Doha\'s biggest park, beside the Torch Tower.', tags: ['Free', 'Family', 'Lake']),
  Place(id: 'doha_corniche_doha', name: 'Doha Corniche', city: 'Doha', country: 'Qatar', cat: Cat.attraction, img: 'Doha_Corniche', rating: 4.6, reviews: 7200, blurb: 'A 7 km waterfront promenade facing the West Bay skyline.', tags: ['Free', 'Walks', 'Skyline']),
  Place(id: '3_2_1_qatar_olympic_and_sports_museum_doha', name: '3-2-1 Qatar Olympic and Sports Museum', city: 'Doha', country: 'Qatar', cat: Cat.attraction, img: '3-2-1_Qatar_Olympic_and_Sports_Museum', rating: 4.7, reviews: 2900, blurb: 'One of the world\'s largest sports museums, very hands-on.', price: '\$\$', tags: ['Family', 'Sports', 'Interactive']),
  Place(id: 'al_mughsail_beach_salalah', name: 'Al Mughsail Beach', city: 'Salalah', country: 'Oman', cat: Cat.attraction, img: 'Salalah', rating: 4.6, reviews: 2700, blurb: 'A long white beach with blowholes that spray during the monsoon.', tags: ['Beach', 'Blowholes', 'Cliffs']),
  Place(id: 'wadi_darbat_salalah', name: 'Wadi Darbat', city: 'Salalah', country: 'Oman', cat: Cat.attraction, img: 'Dhofar', rating: 4.7, reviews: 3400, blurb: 'Green lakes and a waterfall during the summer khareef season.', tags: ['Family', 'Waterfall', 'Khareef']),
  Place(id: 'nakhal_fort_nakhal', name: 'Nakhal Fort', city: 'Nakhal', country: 'Oman', cat: Cat.historical, img: 'Nakhal_Fort', rating: 4.6, reviews: 2100, blurb: 'A mountain-top fort above date groves and warm springs.', price: '\$', tags: ['Fort', 'Mountains', 'Hot springs']),
  Place(id: 'kargeen_cafe_muscat', name: 'Kargeen Café', city: 'Muscat', country: 'Oman', cat: Cat.restaurant, img: 'Omani_cuisine', rating: 4.5, reviews: 2800, blurb: 'A lantern-lit garden café in Madinat Qaboos.', price: '\$\$', halal: true, tags: ['Halal', 'Garden', 'Omani']),
  Place(id: 'bahrain_international_circuit_sakhir', name: 'Bahrain International Circuit', city: 'Sakhir', country: 'Bahrain', cat: Cat.attraction, img: 'Bahrain_International_Circuit', rating: 4.6, reviews: 3300, blurb: 'Home of the Bahrain Grand Prix, with karting and driving experiences.', price: '\$\$', tags: ['Family', 'Racing', 'Driving experiences']),
  Place(id: 'scientific_center_of_kuwait_kuwait_city', name: 'Scientific Center of Kuwait', city: 'Kuwait City', country: 'Kuwait', cat: Cat.attraction, img: 'Salmiya', rating: 4.6, reviews: 3600, blurb: 'A big aquarium and science discovery centre on the Salmiya waterfront.', price: '\$', tags: ['Family', 'Aquarium', 'Science']),
  Place(id: 'batumi_boulevard_batumi', name: 'Batumi Boulevard', city: 'Batumi', country: 'Georgia', cat: Cat.attraction, img: 'Batumi', rating: 4.6, reviews: 4800, blurb: 'A 7 km seaside promenade with fountains and bikes.', tags: ['Beach', 'Free', 'Promenade']),
  Place(id: 'martvili_canyon_martvili', name: 'Martvili Canyon', city: 'Martvili', country: 'Georgia', cat: Cat.attraction, img: 'Martvili', rating: 4.6, reviews: 3300, blurb: 'A boat ride through a mossy canyon of waterfalls.', price: '\$', tags: ['Canyon', 'Boat ride', 'Waterfalls']),
  Place(id: 'baku_boulevard_baku', name: 'Baku Boulevard', city: 'Baku', country: 'Azerbaijan', cat: Cat.attraction, img: 'Baku_Boulevard', rating: 4.7, reviews: 5600, blurb: 'A century-old seaside park along the Caspian.', tags: ['Free', 'Family', 'Caspian']),
  Place(id: 'shahdag_mountain_resort_qusar', name: 'Shahdag Mountain Resort', city: 'Qusar', country: 'Azerbaijan', cat: Cat.attraction, img: 'Shahdag_Mountain_Resort', rating: 4.6, reviews: 2600, blurb: 'Skiing in winter and mountain activities in summer.', price: '\$\$', tags: ['Family', 'Skiing', 'Mountains']),
  Place(id: 'sumakh_baku', name: 'Sumakh', city: 'Baku', country: 'Azerbaijan', cat: Cat.restaurant, img: 'Dolma', rating: 4.7, reviews: 2400, blurb: 'Modern Azerbaijani cooking with Caucasus herbs.', price: '\$\$', halal: true, tags: ['Halal', 'Azerbaijani', 'Modern']),
  Place(id: 'vrelo_bosne_sarajevo', name: 'Vrelo Bosne', city: 'Sarajevo', country: 'Bosnia and Herzegovina', cat: Cat.attraction, img: 'Vrelo_Bosne', rating: 4.7, reviews: 4800, blurb: 'Spring-fed streams and swans, reached by horse-drawn carriage.', price: '\$', tags: ['Family', 'Springs', 'Carriages']),
  Place(id: 'rhine_falls_schaffhausen', name: 'Rhine Falls', city: 'Schaffhausen', country: 'Switzerland', cat: Cat.attraction, img: 'Rhine_Falls', rating: 4.7, reviews: 9800, blurb: 'Europe\'s most powerful waterfall. Take the boat to the rock.', tags: ['Waterfall', 'Family', 'Boat']),
  Place(id: 'krimml_waterfalls_krimml', name: 'Krimml Waterfalls', city: 'Krimml', country: 'Austria', cat: Cat.attraction, img: 'Krimml_Waterfalls', rating: 4.8, reviews: 4300, blurb: 'Austria\'s tallest falls, with a trail alongside.', price: '\$', tags: ['Hiking', 'Waterfalls', 'Alps']),
  Place(id: 'myrtos_beach_kefalonia', name: 'Myrtos Beach', city: 'Kefalonia', country: 'Greece', cat: Cat.attraction, img: 'Myrtos_Beach', rating: 4.8, reviews: 5300, blurb: 'A brilliant white beach below steep cliffs.', tags: ['Beach', 'Cliffs', 'Turquoise']),
  Place(id: 'hulhumale_beach_hulhumale', name: 'Hulhumalé Beach', city: 'Hulhumalé', country: 'Maldives', cat: Cat.attraction, img: 'Hulhumalé', rating: 4.4, reviews: 2600, blurb: 'A free public beach near the airport, popular with locals in the evening.', tags: ['Beach', 'Free', 'Local']),
  Place(id: 'riyadh_boulevard_riyadh', name: 'Riyadh Boulevard', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Riyadh', rating: 4.5, reviews: 9800, blurb: 'Lights, restaurants and shows that come alive in the Riyadh Season.', price: '\$\$', tags: ['Family', 'Night', 'Shows']),
  Place(id: 'king_abdullah_park_riyadh', name: 'King Abdullah Park', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Riyadh', rating: 4.5, reviews: 6200, blurb: 'A big city park with a dancing fountain show every evening.', tags: ['Family', 'Free', 'Fountain show']),
  Place(id: 'murabba_palace_riyadh', name: 'Murabba Palace', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.historical, img: 'Murabba_Palace', rating: 4.5, reviews: 2100, blurb: 'King Abdulaziz\'s mud-brick palace, part of the King Abdulaziz Historical Center.', tags: ['Palace', 'Mud-brick', 'Free']),
  Place(id: 'al_faisaliah_tower_riyadh', name: 'Al Faisaliah Tower', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Kingdom_Centre', rating: 4.5, reviews: 5400, blurb: 'The golden globe near the top gives one of the best views of Riyadh.', price: '\$\$', tags: ['Skyline', 'Globe', 'Views']),
  Place(id: 'diriyah_bujairi_terrace_riyadh', name: 'Diriyah Bujairi Terrace', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.gem, img: 'Diriyah', rating: 4.7, reviews: 5800, blurb: 'Terrace restaurants facing the UNESCO ruins of At-Turaif.', price: '\$\$\$', tags: ['Dining', 'Heritage', 'Views']),
  Place(id: 'mama_noura_riyadh_riyadh', name: 'Mama Noura Riyadh', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'Shawarma', rating: 4.4, reviews: 8100, blurb: 'Riyadh\'s beloved shawarma and juice spot, busy past midnight.', price: '\$', halal: true, tags: ['Shawarma', 'Local', 'Late night']),
  Place(id: 'takya_riyadh', name: 'Takya', city: 'Riyadh', country: 'Saudi Arabia', cat: Cat.restaurant, img: 'Kabsa', rating: 4.6, reviews: 2600, blurb: 'Modern Saudi dishes inspired by recipes from every region of the Kingdom.', price: '\$\$\$', halal: true, tags: ['Saudi cuisine', 'Modern', 'Heritage']),
  Place(id: 'alula_old_town_alula', name: 'AlUla Old Town', city: 'AlUla', country: 'Saudi Arabia', cat: Cat.historical, img: 'AlUla', rating: 4.7, reviews: 4100, blurb: 'A labyrinth of 900 mud-brick houses, lit beautifully at night.', tags: ['Old town', 'Mud-brick', 'Night']),
  Place(id: 'qasr_al_farid_alula', name: 'Qasr al-Farid', city: 'AlUla', country: 'Saudi Arabia', cat: Cat.gem, img: 'AlUla', rating: 4.9, reviews: 2900, blurb: 'The lonely Qasr al-Farid tomb, carved from a single rock.', price: '\$\$', tags: ['Nabataean', 'UNESCO', 'Desert']),
  Place(id: 'harrat_viewpoint_alula', name: 'Harrat Viewpoint', city: 'AlUla', country: 'Saudi Arabia', cat: Cat.attraction, img: 'AlUla', rating: 4.7, reviews: 1800, blurb: 'A volcanic plateau with sweeping views over the AlUla valley at sunset.', tags: ['Sunset', 'Volcanic', 'Views']),
  Place(id: 'dadan_alula', name: 'Dadan', city: 'AlUla', country: 'Saudi Arabia', cat: Cat.historical, img: 'AlUla', rating: 4.6, reviews: 1600, blurb: 'The capital of the ancient Dadanite and Lihyanite kingdoms.', price: '\$', tags: ['Ancient kingdom', 'Lion tombs', 'History']),
  Place(id: 'jeddah_waterfront_jeddah', name: 'Jeddah Waterfront', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Jeddah_Corniche', rating: 4.6, reviews: 9400, blurb: 'A long seaside park with play areas, fishing piers and sunset walks.', tags: ['Free', 'Family', 'Seaside']),
  Place(id: 'naseef_house_jeddah', name: 'Naseef House', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Al-Balad,_Jeddah', rating: 4.6, reviews: 2700, blurb: 'A grand coral-stone merchant house in historic Al-Balad.', price: '\$', tags: ['Coral house', 'Heritage', 'Al-Balad']),
  Place(id: 'fakieh_aquarium_jeddah', name: 'Fakieh Aquarium', city: 'Jeddah', country: 'Saudi Arabia', cat: Cat.gem, img: 'Jeddah', rating: 4.4, reviews: 4300, blurb: 'Red Sea fish and a dolphin show on the corniche.', price: '\$\$', tags: ['Family', 'Aquarium', 'Dolphins']),
  Place(id: 'seven_mosques_madinah', name: 'Seven Mosques', city: 'Madinah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Medina', rating: 4.7, reviews: 3300, blurb: 'Small mosques marking the site of the Battle of the Trench.', tags: ['History', 'Battle of the Trench', 'Mosques']),
  Place(id: 'hijaz_railway_museum_madinah', name: 'Hijaz Railway Museum', city: 'Madinah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Hejaz_railway', rating: 4.6, reviews: 2400, blurb: 'The Ottoman station at the end of the old Hejaz Railway.', price: '\$', tags: ['Railway', 'Ottoman', 'Museum']),
  Place(id: 'jabal_thawr_makkah', name: 'Jabal Thawr', city: 'Makkah', country: 'Saudi Arabia', cat: Cat.historical, img: 'Jabal_Thawr', rating: 4.8, reviews: 3800, blurb: 'The mountain cave where the Prophet ﷺ sheltered during the Hijrah.', tags: ['Cave of Thawr', 'Hijrah', 'Climb']),
  Place(id: 'shada_palace_abha', name: 'Shada Palace', city: 'Abha', country: 'Saudi Arabia', cat: Cat.historical, img: 'Abha', rating: 4.4, reviews: 1200, blurb: 'A stone palace-tower turned museum of Asiri life.', price: '\$', tags: ['Museum', 'Stone tower', 'Heritage']),
  Place(id: 'al_shafa_taif', name: 'Al Shafa', city: 'Taif', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Taif', rating: 4.6, reviews: 2700, blurb: 'Mountain farms of pomegranates and roses high above Taif.', tags: ['Mountains', 'Fruit farms', 'Cool air']),
  Place(id: 'ibrahim_palace_hofuf', name: 'Ibrahim Palace', city: 'Hofuf', country: 'Saudi Arabia', cat: Cat.historical, img: 'Hofuf', rating: 4.5, reviews: 1300, blurb: 'An Ottoman-era fortress with a domed mosque in old Hofuf.', price: '\$', tags: ['Ottoman', 'Fort', 'Mosque']),
  Place(id: 'half_moon_bay_khobar', name: 'Half Moon Bay', city: 'Khobar', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Khobar', rating: 4.4, reviews: 3900, blurb: 'A crescent-shaped beach where families gather on weekends.', tags: ['Beach', 'Family', 'Gulf']),
  Place(id: 'khobar_corniche_khobar', name: 'Khobar Corniche', city: 'Khobar', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Khobar', rating: 4.5, reviews: 5100, blurb: 'A seaside promenade with the iconic water tower.', tags: ['Free', 'Seaside', 'Water tower']),
  Place(id: 'tabuk_castle_tabuk', name: 'Tabuk Castle', city: 'Tabuk', country: 'Saudi Arabia', cat: Cat.attraction, img: 'Tabuk,_Saudi_Arabia', rating: 4.4, reviews: 1100, blurb: 'A restored Ottoman fortress on the Syrian Hajj route.', price: '\$', tags: ['Fort', 'Ottoman', 'History']),
  Place(id: 'hisma_desert_tabuk', name: 'Hisma Desert', city: 'Tabuk', country: 'Saudi Arabia', cat: Cat.gem, img: 'Tabuk_Province', rating: 4.8, reviews: 1300, blurb: 'Pink sandstone formations and dunes near the Jordanian border.', tags: ['Desert', 'Sandstone', 'Camping']),
  Place(id: 'dubai_creek_harbour_dubai', name: 'Dubai Creek Harbour', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Dubai_Creek', rating: 4.5, reviews: 4100, blurb: 'A new waterfront district with views back to the Downtown skyline.', tags: ['Waterfront', 'Skyline', 'Walks']),
  Place(id: 'dubai_opera_dubai', name: 'Dubai Opera', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Dubai_Opera', rating: 4.7, reviews: 6200, blurb: 'A dhow-shaped opera house in Downtown Dubai.', price: '\$\$\$', tags: ['Opera', 'Architecture', 'Shows']),
  Place(id: 'palm_jumeirah_dubai', name: 'Palm Jumeirah', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Palm_Jumeirah', rating: 4.6, reviews: 14800, blurb: 'The palm-shaped island, best seen from The View at The Palm.', tags: ['Island', 'Skyline', 'Beach clubs']),
  Place(id: 'the_dubai_mall_dubai', name: 'The Dubai Mall', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'The_Dubai_Mall', rating: 4.7, reviews: 38200, blurb: 'One of the largest malls on earth, with an aquarium and ice rink.', tags: ['Shopping', 'Family', 'Ice rink']),
  Place(id: 'ski_dubai_dubai', name: 'Ski Dubai', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Ski_Dubai', rating: 4.6, reviews: 12100, blurb: 'Indoor skiing and penguins in the middle of the desert.', price: '\$\$\$', tags: ['Family', 'Snow', 'Penguins']),
  Place(id: 'gold_souk_dubai', name: 'Gold Souk', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.gem, img: 'Burj_Khalifa', rating: 4.4, reviews: 9200, blurb: 'Lanes of shimmering gold shops in old Deira.', tags: ['Souq', 'Gold', 'Deira']),
  Place(id: 'spice_souk_dubai', name: 'Spice Souk', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.gem, img: 'Deira', rating: 4.3, reviews: 6100, blurb: 'Sacks of saffron, frankincense and dried limes beside the creek.', tags: ['Souq', 'Spices', 'Deira']),
  Place(id: 'img_worlds_of_adventure_dubai', name: 'IMG Worlds of Adventure', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.attraction, img: 'IMG_Worlds_of_Adventure', rating: 4.4, reviews: 7400, blurb: 'One of the world\'s largest indoor theme parks.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Indoor']),
  Place(id: 'logma_dubai', name: 'Logma', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.restaurant, img: 'Luqaimat', rating: 4.4, reviews: 2800, blurb: 'Modern Emirati comfort food, from luqaimat to chebab pancakes.', price: '\$\$', halal: true, tags: ['Emirati', 'Breakfast', 'Modern']),
  Place(id: 'jumeirah_al_qasr_dubai', name: 'Jumeirah Al Qasr', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.stay, img: 'Madinat_Jumeirah', rating: 4.8, reviews: 3100, blurb: 'A summer-palace style resort with canals and abra boats.', price: '\$\$\$\$', tags: ['Resort', 'Beach', 'Canals']),
  Place(id: 'atlantis_the_royal_dubai', name: 'Atlantis The Royal', city: 'Dubai', country: 'United Arab Emirates', cat: Cat.stay, img: 'Atlantis_The_Royal', rating: 4.8, reviews: 1900, blurb: 'A sculptural tower resort at the tip of the Palm.', price: '\$\$\$\$', tags: ['Luxury', 'Sky pool', 'Palm']),
  Place(id: 'al_jahili_fort_al_ain', name: 'Al Jahili Fort', city: 'Al Ain', country: 'United Arab Emirates', cat: Cat.historical, img: 'Al_Jahili_Fort', rating: 4.6, reviews: 1700, blurb: 'A round-towered fort from the 1890s, now a museum.', tags: ['Fort', 'Museum', 'Free']),
  Place(id: 'al_ain_zoo_al_ain', name: 'Al Ain Zoo', city: 'Al Ain', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Al_Ain_Zoo', rating: 4.6, reviews: 5800, blurb: 'A large zoo and safari park with Arabian wildlife.', price: '\$', tags: ['Family', 'Zoo', 'Safari']),
  Place(id: 'yas_waterworld_abu_dhabi', name: 'Yas Waterworld', city: 'Abu Dhabi', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Yas_Waterworld', rating: 4.7, reviews: 7200, blurb: 'An Emirati-themed water park on Yas Island.', price: '\$\$\$', tags: ['Water park', 'Family', 'Slides']),
  Place(id: 'warner_bros_world_abu_dhabi_abu_dhabi', name: 'Warner Bros. World Abu Dhabi', city: 'Abu Dhabi', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Warner_Bros._World_Abu_Dhabi', rating: 4.6, reviews: 6300, blurb: 'An indoor theme park of Gotham City and Looney Tunes.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Indoor']),
  Place(id: 'qasr_al_hosn_abu_dhabi', name: 'Qasr Al Hosn', city: 'Abu Dhabi', country: 'United Arab Emirates', cat: Cat.historical, img: 'Qasr_Al_Hosn', rating: 4.6, reviews: 3100, blurb: 'The oldest stone building in Abu Dhabi.', price: '\$', tags: ['Fort', 'Oldest building', 'Museum']),
  Place(id: 'abu_dhabi_corniche_abu_dhabi', name: 'Abu Dhabi Corniche', city: 'Abu Dhabi', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Abu_Dhabi', rating: 4.6, reviews: 6800, blurb: 'An 8 km waterfront with beaches, parks and bike paths.', tags: ['Free', 'Beach', 'Cycling']),
  Place(id: 'al_noor_mosque_sharjah', name: 'Al Noor Mosque', city: 'Sharjah', country: 'United Arab Emirates', cat: Cat.historical, img: 'Al_Noor_Mosque_(Sharjah)', rating: 4.7, reviews: 2100, blurb: 'An Ottoman-style mosque on the Khalid Lagoon, open for tours.', tags: ['Mosque', 'Ottoman style', 'Tours']),
  Place(id: 'al_noor_island_sharjah', name: 'Al Noor Island', city: 'Sharjah', country: 'United Arab Emirates', cat: Cat.attraction, img: 'Sharjah', rating: 4.6, reviews: 2600, blurb: 'An island garden with a butterfly house and art installations.', price: '\$', tags: ['Butterflies', 'Art', 'Family']),
  Place(id: 'chora_church_istanbul', name: 'Chora Church', city: 'Istanbul', country: 'Turkey', cat: Cat.historical, img: 'Chora_Church', rating: 4.6, reviews: 5400, blurb: 'Some of the finest Byzantine mosaics and frescoes anywhere.', price: '\$\$', tags: ['Mosaics', 'Byzantine', 'Kariye']),
  Place(id: 'rumeli_fortress_istanbul', name: 'Rumeli Fortress', city: 'Istanbul', country: 'Turkey', cat: Cat.historical, img: 'Rumelihisarı', rating: 4.6, reviews: 6300, blurb: 'Sultan Mehmed II\'s fortress built in just four months.', price: '\$', tags: ['Fortress', 'Bosphorus', 'Ottoman']),
  Place(id: 'kuzguncuk_istanbul', name: 'Kuzguncuk', city: 'Istanbul', country: 'Turkey', cat: Cat.gem, img: 'Kuzguncuk', rating: 4.6, reviews: 2300, blurb: 'A colourful village of wooden houses on the Asian shore.', tags: ['Asian side', 'Wooden houses', 'Cafés']),
  Place(id: 'fener_istanbul', name: 'Fener', city: 'Istanbul', country: 'Turkey', cat: Cat.gem, img: 'Fener', rating: 4.5, reviews: 2900, blurb: 'Steep lanes of colourful houses next to Balat.', tags: ['Colourful houses', 'Golden Horn', 'Walks']),
  Place(id: 'camlca_mosque_istanbul', name: 'Çamlıca Mosque', city: 'Istanbul', country: 'Turkey', cat: Cat.attraction, img: 'Çamlıca_Mosque', rating: 4.8, reviews: 7100, blurb: 'Turkey\'s largest mosque on Çamlıca Hill.', tags: ['Mosque', 'Largest in Turkey', 'Views']),
  Place(id: 'emirgan_park_istanbul', name: 'Emirgan Park', city: 'Istanbul', country: 'Turkey', cat: Cat.attraction, img: 'Emirgan_Park', rating: 4.7, reviews: 6200, blurb: 'A hillside park famous for its April tulip festival.', tags: ['Tulips', 'Bosphorus', 'Free']),
  Place(id: 'sultanahmet_koftecisi_istanbul', name: 'Sultanahmet Köftecisi', city: 'Istanbul', country: 'Turkey', cat: Cat.restaurant, img: 'Köfte', rating: 4.4, reviews: 9100, blurb: 'Grilled meatballs and white bean salad near Hagia Sophia since 1920.', price: '\$', halal: true, tags: ['Köfte', 'Since 1920', 'Old City']),
  Place(id: 'ciya_kebap_istanbul', name: 'Ciya Kebap', city: 'Istanbul', country: 'Turkey', cat: Cat.restaurant, img: 'Kebab', rating: 4.6, reviews: 3200, blurb: 'The kebab sister of Çiya Sofrası in Kadıköy market.', price: '\$\$', halal: true, tags: ['Kebab', 'Kadıköy', 'Anatolian']),
  Place(id: 'pandeli_istanbul', name: 'Pandeli', city: 'Istanbul', country: 'Turkey', cat: Cat.restaurant, img: 'Spice_Bazaar', rating: 4.3, reviews: 2600, blurb: 'A turquoise-tiled Ottoman restaurant above the Spice Bazaar.', price: '\$\$\$', halal: true, tags: ['Ottoman', 'Spice Bazaar', 'Tiles']),
  Place(id: 'spice_bazaar_istanbul', name: 'Spice Bazaar', city: 'Istanbul', country: 'Turkey', cat: Cat.gem, img: 'Spice_Bazaar', rating: 4.6, reviews: 14800, blurb: 'The Egyptian Bazaar of spices, nuts and lokum since 1664.', tags: ['Bazaar', 'Spices', 'Turkish delight']),
  Place(id: 'hierapolis_pamukkale', name: 'Hierapolis', city: 'Pamukkale', country: 'Turkey', cat: Cat.historical, img: 'Hierapolis', rating: 4.8, reviews: 7100, blurb: 'A Roman spa city above the travertines, with a grand theatre.', price: '\$', tags: ['Roman', 'Theatre', 'UNESCO']),
  Place(id: 'cleopatra_pool_pamukkale', name: 'Cleopatra Pool', city: 'Pamukkale', country: 'Turkey', cat: Cat.attraction, img: 'Pamukkale', rating: 4.5, reviews: 4100, blurb: 'Swim among fallen Roman columns in a warm spring pool.', price: '\$\$', tags: ['Thermal pool', 'Ruins', 'Swimming']),
  Place(id: 'aspendos_antalya', name: 'Aspendos', city: 'Antalya', country: 'Turkey', cat: Cat.historical, img: 'Aspendos', rating: 4.8, reviews: 5200, blurb: 'The best-preserved Roman theatre in the world.', price: '\$', tags: ['Roman theatre', 'Best preserved', 'Concerts']),
  Place(id: 'duden_waterfalls_antalya', name: 'Düden Waterfalls', city: 'Antalya', country: 'Turkey', cat: Cat.attraction, img: 'Düden_Waterfalls', rating: 4.6, reviews: 6800, blurb: 'A waterfall that plunges straight into the Mediterranean.', price: '\$', tags: ['Waterfall', 'Sea', 'Family']),
  Place(id: 'konyaalt_beach_antalya', name: 'Konyaaltı Beach', city: 'Antalya', country: 'Turkey', cat: Cat.attraction, img: 'Konyaaltı_Beach', rating: 4.5, reviews: 7200, blurb: 'A long pebble beach backed by the Taurus Mountains.', tags: ['Beach', 'Mountains', 'Free']),
  Place(id: 'saklkent_gorge_fethiye', name: 'Saklıkent Gorge', city: 'Fethiye', country: 'Turkey', cat: Cat.gem, img: 'Saklıkent_National_Park', rating: 4.6, reviews: 4400, blurb: 'Wade through an icy river in a deep, narrow gorge.', price: '\$', tags: ['Canyon', 'Hiking', 'River']),
  Place(id: 'gobekli_tepe_sanlurfa', name: 'Göbekli Tepe', city: 'Şanlıurfa', country: 'Turkey', cat: Cat.historical, img: 'Göbekli_Tepe', rating: 4.8, reviews: 3700, blurb: 'The world\'s oldest known temple, 11,000 years old.', price: '\$\$', tags: ['Oldest temple', 'UNESCO', 'Prehistory']),
  Place(id: 'balklgol_sanlurfa', name: 'Balıklıgöl', city: 'Şanlıurfa', country: 'Turkey', cat: Cat.historical, img: 'Balıklıgöl', rating: 4.7, reviews: 3100, blurb: 'Sacred fish pools linked to the story of Prophet Ibrahim.', tags: ['Sacred pools', 'Prophet Ibrahim', 'Mosques']),
  Place(id: 'ani_ruins_kars', name: 'Ani Ruins', city: 'Kars', country: 'Turkey', cat: Cat.historical, img: 'Ani', rating: 4.8, reviews: 1900, blurb: 'A ruined medieval capital on the Armenian border.', price: '\$', tags: ['Medieval city', 'UNESCO', 'Border']),
  Place(id: 'mount_nemrut_adyaman', name: 'Mount Nemrut', city: 'Adıyaman', country: 'Turkey', cat: Cat.historical, img: 'Mount_Nemrut', rating: 4.8, reviews: 2700, blurb: 'Giant stone heads on a mountaintop tomb. Go for sunrise.', price: '\$', tags: ['Statues', 'Sunrise', 'UNESCO']),
  Place(id: 'ayder_plateau_rize', name: 'Ayder Plateau', city: 'Rize', country: 'Turkey', cat: Cat.attraction, img: 'Ayder', rating: 4.7, reviews: 2300, blurb: 'Green highland meadows and wooden chalets above the Black Sea.', tags: ['Highlands', 'Black Sea', 'Waterfalls']),
  Place(id: 'safranbolu_safranbolu', name: 'Safranbolu', city: 'Safranbolu', country: 'Turkey', cat: Cat.gem, img: 'Safranbolu', rating: 4.7, reviews: 3600, blurb: 'A perfectly kept Ottoman town of timber houses.', tags: ['Ottoman houses', 'UNESCO', 'Lokum']),
  Place(id: 'kebapc_halil_usta_adana', name: 'Kebapçı Halil Usta', city: 'Adana', country: 'Turkey', cat: Cat.restaurant, img: 'Adana_kebabı', rating: 4.6, reviews: 2100, blurb: 'The real Adana kebab, in the city that named it.', price: '\$', halal: true, tags: ['Adana kebab', 'Local', 'Since 1960s']),
  Place(id: 'cvk_park_bosphorus_istanbul', name: 'CVK Park Bosphorus', city: 'Istanbul', country: 'Turkey', cat: Cat.stay, img: 'Taksim_Square', rating: 4.7, reviews: 3400, blurb: 'A grand hotel with Bosphorus views near Taksim.', price: '\$\$\$', tags: ['Bosphorus views', 'Taksim', 'Rooftop']),
  Place(id: 'sirkeci_mansion_istanbul', name: 'Sirkeci Mansion', city: 'Istanbul', country: 'Turkey', cat: Cat.stay, img: 'Sirkeci', rating: 4.8, reviews: 2200, blurb: 'A boutique hotel steps from Sultanahmet\'s sights.', price: '\$\$', tags: ['Old City', 'Boutique', 'Family']),
  Place(id: 'meiji_jingu_gaien_tokyo', name: 'Meiji-jingu Gaien', city: 'Tokyo', country: 'Japan', cat: Cat.historical, img: 'Meiji_Shrine', rating: 4.5, reviews: 3100, blurb: 'A golden ginkgo-lined avenue every November.', tags: ['Ginkgo avenue', 'Autumn', 'Free']),
  Place(id: 'tokyo_tower_tokyo', name: 'Tokyo Tower', city: 'Tokyo', country: 'Japan', cat: Cat.attraction, img: 'Tokyo_Tower', rating: 4.6, reviews: 17200, blurb: 'The red-and-white tower that defined the Tokyo skyline.', price: '\$\$', tags: ['Views', 'Landmark', 'Night']),
  Place(id: 'akihabara_tokyo', name: 'Akihabara', city: 'Tokyo', country: 'Japan', cat: Cat.attraction, img: 'Akihabara', rating: 4.5, reviews: 14100, blurb: 'Electric Town for gadgets, anime and arcades.', tags: ['Electronics', 'Anime', 'Shopping']),
  Place(id: 'harajuku_takeshita_street_tokyo', name: 'Harajuku Takeshita Street', city: 'Tokyo', country: 'Japan', cat: Cat.attraction, img: 'Takeshita_Street', rating: 4.4, reviews: 12800, blurb: 'Tokyo\'s youth fashion street of crepes and colour.', tags: ['Fashion', 'Crepes', 'Youth culture']),
  Place(id: 'yanaka_tokyo', name: 'Yanaka', city: 'Tokyo', country: 'Japan', cat: Cat.gem, img: 'Yanaka,_Tokyo', rating: 4.6, reviews: 3200, blurb: 'A quiet old-Tokyo neighbourhood that survived the war.', tags: ['Old Tokyo', 'Temples', 'Cats']),
  Place(id: 'odaiba_tokyo', name: 'Odaiba', city: 'Tokyo', country: 'Japan', cat: Cat.attraction, img: 'Odaiba', rating: 4.5, reviews: 9800, blurb: 'A waterfront island of museums, malls and the giant Gundam.', tags: ['Family', 'Gundam', 'Waterfront']),
  Place(id: 'ghibli_museum_mitaka', name: 'Ghibli Museum', city: 'Mitaka', country: 'Japan', cat: Cat.attraction, img: 'Ghibli_Museum', rating: 4.7, reviews: 8100, blurb: 'Miyazaki\'s whimsical museum. Tickets sell out monthly.', price: '\$\$', tags: ['Studio Ghibli', 'Family', 'Book ahead']),
  Place(id: 'fushimi_momoyama_kyoto', name: 'Fushimi Momoyama', city: 'Kyoto', country: 'Japan', cat: Cat.attraction, img: 'Fushimi-ku,_Kyoto', rating: 4.4, reviews: 1500, blurb: 'A canal district of old wooden storehouses.', tags: ['Storehouses', 'Canals', 'Walks']),
  Place(id: 'ginkaku_ji_kyoto', name: 'Ginkaku-ji', city: 'Kyoto', country: 'Japan', cat: Cat.historical, img: 'Ginkaku-ji', rating: 4.6, reviews: 8800, blurb: 'The Silver Pavilion and its raked sand garden.', price: '\$', tags: ['Silver Pavilion', 'Garden', 'Zen']),
  Place(id: 'ryoan_ji_kyoto', name: 'Ryoan-ji', city: 'Kyoto', country: 'Japan', cat: Cat.historical, img: 'Ryōan-ji', rating: 4.5, reviews: 7300, blurb: 'Japan\'s most famous Zen rock garden.', price: '\$', tags: ['Zen garden', 'UNESCO', 'Rocks']),
  Place(id: 'kibune_kyoto', name: 'Kibune', city: 'Kyoto', country: 'Japan', cat: Cat.gem, img: 'Kifune_Shrine', rating: 4.6, reviews: 2100, blurb: 'A mountain village where summer meals are served over the river.', tags: ['Mountain village', 'River dining', 'Shrine']),
  Place(id: 'kasuga_taisha_nara', name: 'Kasuga Taisha', city: 'Nara', country: 'Japan', cat: Cat.attraction, img: 'Kasuga-taisha', rating: 4.7, reviews: 5100, blurb: 'Thousands of stone and bronze lanterns in a sacred forest.', price: '\$', tags: ['Lanterns', 'Shrine', 'UNESCO']),
  Place(id: 'kaiyukan_aquarium_osaka', name: 'Kaiyukan Aquarium', city: 'Osaka', country: 'Japan', cat: Cat.attraction, img: 'Osaka_Aquarium_Kaiyukan', rating: 4.7, reviews: 11900, blurb: 'One of the world\'s largest aquariums, home to a whale shark.', price: '\$\$', tags: ['Aquarium', 'Family', 'Whale shark']),
  Place(id: 'shinsekai_osaka', name: 'Shinsekai', city: 'Osaka', country: 'Japan', cat: Cat.gem, img: 'Shinsekai', rating: 4.4, reviews: 5600, blurb: 'A retro neighbourhood around Tsutenkaku Tower.', tags: ['Retro', 'Tsutenkaku', 'Street food']),
  Place(id: 'kobe_harborland_kobe', name: 'Kobe Harborland', city: 'Kobe', country: 'Japan', cat: Cat.attraction, img: 'Kobe_Port_Tower', rating: 4.5, reviews: 4100, blurb: 'A harbour of shops and night views around Port Tower.', tags: ['Waterfront', 'Night views', 'Family']),
  Place(id: 'arashiyama_monkey_park_kyoto', name: 'Arashiyama Monkey Park', city: 'Kyoto', country: 'Japan', cat: Cat.attraction, img: 'Arashiyama', rating: 4.5, reviews: 5400, blurb: 'Wild monkeys on a hilltop with views over Kyoto.', price: '\$', tags: ['Monkeys', 'Views', 'Hike']),
  Place(id: 'sapporo_odori_park_sapporo', name: 'Sapporo Odori Park', city: 'Sapporo', country: 'Japan', cat: Cat.attraction, img: 'Odori_Park', rating: 4.5, reviews: 6100, blurb: 'Home of the February Snow Festival\'s giant ice sculptures.', tags: ['Snow festival', 'Park', 'Free']),
  Place(id: 'biei_hokkaido', name: 'Biei', city: 'Hokkaido', country: 'Japan', cat: Cat.gem, img: 'Biei,_Hokkaido', rating: 4.7, reviews: 2700, blurb: 'Rolling fields of lavender and the surreal Blue Pond.', tags: ['Flower fields', 'Blue Pond', 'Summer']),
  Place(id: 'nikko_kegon_falls_nikko', name: 'Nikko Kegon Falls', city: 'Nikko', country: 'Japan', cat: Cat.attraction, img: 'Kegon_Falls', rating: 4.7, reviews: 3800, blurb: 'A 97-metre waterfall below Lake Chūzenji.', price: '\$', tags: ['Waterfall', 'Autumn', 'Lake Chuzenji']),
  Place(id: 'sacre_cur_paris', name: 'Sacré-Cœur', city: 'Paris', country: 'France', cat: Cat.historical, img: 'Sacré-Cœur,_Paris', rating: 4.7, reviews: 26100, blurb: 'The white basilica crowning Montmartre with views over Paris.', tags: ['Basilica', 'Montmartre', 'Views']),
  Place(id: 'seine_river_cruise_paris', name: 'Seine River Cruise', city: 'Paris', country: 'France', cat: Cat.attraction, img: 'Seine', rating: 4.6, reviews: 15400, blurb: 'See Notre-Dame and the Eiffel Tower lit up from the water.', price: '\$\$', tags: ['Boat', 'Night', 'Landmarks']),
  Place(id: 'champs_elysees_paris', name: 'Champs-Élysées', city: 'Paris', country: 'France', cat: Cat.attraction, img: 'Champs-Élysées', rating: 4.5, reviews: 21300, blurb: 'The grand avenue from Concorde to the Arc de Triomphe.', tags: ['Avenue', 'Shopping', 'Arc de Triomphe']),
  Place(id: 'jardin_des_tuileries_paris', name: 'Jardin des Tuileries', city: 'Paris', country: 'France', cat: Cat.attraction, img: 'Tuileries_Garden', rating: 4.6, reviews: 12700, blurb: 'Formal gardens between the Louvre and Concorde.', tags: ['Free', 'Gardens', 'Louvre']),
  Place(id: 'les_invalides_paris', name: 'Les Invalides', city: 'Paris', country: 'France', cat: Cat.historical, img: 'Les_Invalides', rating: 4.7, reviews: 11300, blurb: 'Napoleon\'s tomb under a golden dome.', price: '\$\$', tags: ['Napoleon', 'Dome', 'Museum']),
  Place(id: 'centre_pompidou_paris', name: 'Centre Pompidou', city: 'Paris', country: 'France', cat: Cat.attraction, img: 'Centre_Pompidou', rating: 4.5, reviews: 9800, blurb: 'Inside-out architecture and modern art.', price: '\$\$', tags: ['Modern art', 'Architecture', 'Views']),
  Place(id: 'le_marais_paris', name: 'Le Marais', city: 'Paris', country: 'France', cat: Cat.gem, img: 'Le_Marais', rating: 4.6, reviews: 7400, blurb: 'Medieval lanes, boutiques and the Place des Vosges.', tags: ['Old Paris', 'Boutiques', 'Place des Vosges']),
  Place(id: 'canal_saint_martin_paris', name: 'Canal Saint-Martin', city: 'Paris', country: 'France', cat: Cat.gem, img: 'Canal_Saint-Martin', rating: 4.5, reviews: 4100, blurb: 'Iron footbridges and canal-side picnics.', tags: ['Canal', 'Bridges', 'Picnics']),
  Place(id: 'chateau_de_chenonceau_loire_valley', name: 'Château de Chenonceau', city: 'Loire Valley', country: 'France', cat: Cat.historical, img: 'Château_de_Chenonceau', rating: 4.8, reviews: 8300, blurb: 'The castle that spans the River Cher.', price: '\$\$', tags: ['Castle', 'River', 'Gardens']),
  Place(id: 'chateau_de_fontainebleau_fontainebleau', name: 'Château de Fontainebleau', city: 'Fontainebleau', country: 'France', cat: Cat.historical, img: 'Palace_of_Fontainebleau', rating: 4.7, reviews: 5600, blurb: 'A royal palace used by kings for 800 years.', price: '\$\$', tags: ['Palace', 'Forest', 'Napoleon']),
  Place(id: 'vieux_port_marseille', name: 'Vieux Port', city: 'Marseille', country: 'France', cat: Cat.attraction, img: 'Old_Port_of_Marseille', rating: 4.5, reviews: 6900, blurb: 'Marseille\'s old harbour and its morning fish market.', tags: ['Harbour', 'Fish market', 'Ferries']),
  Place(id: 'notre_dame_de_la_garde_marseille', name: 'Notre-Dame de la Garde', city: 'Marseille', country: 'France', cat: Cat.historical, img: 'Notre-Dame_de_la_Garde', rating: 4.8, reviews: 8100, blurb: 'The golden Madonna watching over Marseille.', tags: ['Basilica', 'Views', 'Hilltop']),
  Place(id: 'pont_du_gard_nimes', name: 'Pont du Gard', city: 'Nîmes', country: 'France', cat: Cat.attraction, img: 'Pont_du_Gard', rating: 4.8, reviews: 8600, blurb: 'A three-tier Roman aqueduct over a river you can swim in.', price: '\$', tags: ['Roman aqueduct', 'UNESCO', 'Swimming']),
  Place(id: 'roussillon_provence', name: 'Roussillon', city: 'Provence', country: 'France', cat: Cat.gem, img: 'Roussillon,_Vaucluse', rating: 4.7, reviews: 3100, blurb: 'An ochre-red village with a cliff trail.', tags: ['Ochre', 'Red cliffs', 'Village']),
  Place(id: 'valensole_lavender_fields_provence', name: 'Valensole Lavender Fields', city: 'Provence', country: 'France', cat: Cat.gem, img: 'Valensole', rating: 4.8, reviews: 4900, blurb: 'Endless purple rows in late June and July.', tags: ['Lavender', 'July', 'Photography']),
  Place(id: 'old_town_lyon_lyon', name: 'Old Town Lyon', city: 'Lyon', country: 'France', cat: Cat.attraction, img: 'Vieux_Lyon', rating: 4.7, reviews: 6100, blurb: 'Renaissance lanes and secret traboule passages.', tags: ['UNESCO', 'Traboules', 'Renaissance']),
  Place(id: 'strasbourg_petite_france_strasbourg', name: 'Strasbourg Petite France', city: 'Strasbourg', country: 'France', cat: Cat.attraction, img: 'Petite_France,_Strasbourg', rating: 4.8, reviews: 7200, blurb: 'Half-timbered houses on canals.', tags: ['Half-timbered', 'Canals', 'Christmas market']),
  Place(id: 'biarritz_grande_plage_biarritz', name: 'Biarritz Grande Plage', city: 'Biarritz', country: 'France', cat: Cat.attraction, img: 'Biarritz', rating: 4.6, reviews: 4400, blurb: 'A Belle Époque surf beach on the Basque coast.', tags: ['Beach', 'Surf', 'Basque']),
  Place(id: 'laduree_champs_elysees_paris', name: 'Ladurée Champs-Élysées', city: 'Paris', country: 'France', cat: Cat.restaurant, img: 'Ladurée', rating: 4.4, reviews: 6100, blurb: 'The famous tea room on the Champs-Élysées.', price: '\$\$', tags: ['Macarons', 'Tea room', 'Pastries']),
  Place(id: 'le_petit_cler_paris', name: 'Le Petit Cler', city: 'Paris', country: 'France', cat: Cat.restaurant, img: 'Eiffel_Tower', rating: 4.4, reviews: 1700, blurb: 'A classic café on the Rue Cler market street.', price: '\$\$', tags: ['French', 'Rue Cler', 'Café']),
  Place(id: 'roman_forum_rome', name: 'Roman Forum', city: 'Rome', country: 'Italy', cat: Cat.historical, img: 'Roman_Forum', rating: 4.8, reviews: 24800, blurb: 'The heart of ancient Rome beside the Colosseum.', price: '\$\$', tags: ['Ancient Rome', 'Ruins', 'Palatine']),
  Place(id: 'castel_sant_angelo_rome', name: 'Castel Sant\'Angelo', city: 'Rome', country: 'Italy', cat: Cat.historical, img: 'Castel_Sant\'Angelo', rating: 4.7, reviews: 12100, blurb: 'Hadrian\'s tomb turned papal fortress.', price: '\$\$', tags: ['Fortress', 'Hadrian', 'Views']),
  Place(id: 'piazza_navona_rome', name: 'Piazza Navona', city: 'Rome', country: 'Italy', cat: Cat.attraction, img: 'Piazza_Navona', rating: 4.7, reviews: 19200, blurb: 'A Baroque square with Bernini\'s Fountain of the Four Rivers.', tags: ['Fountains', 'Baroque', 'Free']),
  Place(id: 'borghese_gallery_rome', name: 'Borghese Gallery', city: 'Rome', country: 'Italy', cat: Cat.attraction, img: 'Galleria_Borghese', rating: 4.8, reviews: 9800, blurb: 'Bernini sculptures in a villa. Timed tickets only.', price: '\$\$', tags: ['Bernini', 'Caravaggio', 'Book ahead']),
  Place(id: 'ponte_vecchio_florence', name: 'Ponte Vecchio', city: 'Florence', country: 'Italy', cat: Cat.historical, img: 'Ponte_Vecchio', rating: 4.7, reviews: 19300, blurb: 'The medieval bridge lined with jewellery shops.', tags: ['Bridge', 'Jewellers', 'Arno']),
  Place(id: 'piazzale_michelangelo_florence', name: 'Piazzale Michelangelo', city: 'Florence', country: 'Italy', cat: Cat.attraction, img: 'Florence_Cathedral', rating: 4.8, reviews: 14100, blurb: 'The classic sunset panorama over Florence.', tags: ['Views', 'Sunset', 'Free']),
  Place(id: 'accademia_gallery_florence', name: 'Accademia Gallery', city: 'Florence', country: 'Italy', cat: Cat.attraction, img: 'Galleria_dell\'Accademia', rating: 4.7, reviews: 13700, blurb: 'Home of Michelangelo\'s David.', price: '\$\$', tags: ['David', 'Michelangelo', 'Art']),
  Place(id: 'palazzo_pitti_florence', name: 'Palazzo Pitti', city: 'Florence', country: 'Italy', cat: Cat.historical, img: 'Palazzo_Pitti', rating: 4.6, reviews: 6800, blurb: 'The Medici palace and the Boboli Gardens.', price: '\$\$', tags: ['Palace', 'Boboli Gardens', 'Art']),
  Place(id: 'grand_canal_gondola_venice', name: 'Grand Canal Gondola', city: 'Venice', country: 'Italy', cat: Cat.attraction, img: 'Gondola', rating: 4.6, reviews: 9100, blurb: 'A gondola ride through Venice\'s back canals.', price: '\$\$\$', tags: ['Gondola', 'Canals', 'Classic']),
  Place(id: 'murano_venice', name: 'Murano', city: 'Venice', country: 'Italy', cat: Cat.gem, img: 'Murano', rating: 4.5, reviews: 5100, blurb: 'The island of glassblowers.', tags: ['Glassblowing', 'Island', 'Workshops']),
  Place(id: 'lake_garda_riva_lake_garda', name: 'Lake Garda Riva', city: 'Lake Garda', country: 'Italy', cat: Cat.attraction, img: 'Riva_del_Garda', rating: 4.7, reviews: 3600, blurb: 'A lakeside town under cliffs.', tags: ['Lake', 'Mountains', 'Windsurfing']),
  Place(id: 'portofino_liguria', name: 'Portofino', city: 'Liguria', country: 'Italy', cat: Cat.gem, img: 'Portofino', rating: 4.7, reviews: 6200, blurb: 'A pastel fishing harbour with walks to San Fruttuoso.', tags: ['Harbour', 'Colourful', 'Hike']),
  Place(id: 'mount_etna_sicily', name: 'Mount Etna', city: 'Sicily', country: 'Italy', cat: Cat.attraction, img: 'Mount_Etna', rating: 4.8, reviews: 5400, blurb: 'Europe\'s highest active volcano.', price: '\$\$', tags: ['Volcano', 'Hiking', 'Cable car']),
  Place(id: 'taormina_sicily', name: 'Taormina', city: 'Sicily', country: 'Italy', cat: Cat.attraction, img: 'Taormina', rating: 4.8, reviews: 5800, blurb: 'A hilltop town with an ancient theatre facing Etna.', tags: ['Greek theatre', 'Views', 'Etna']),
  Place(id: 'herculaneum_naples', name: 'Herculaneum', city: 'Naples', country: 'Italy', cat: Cat.historical, img: 'Herculaneum', rating: 4.8, reviews: 4900, blurb: 'A smaller, better-preserved Pompeii.', price: '\$\$', tags: ['Roman town', 'Vesuvius', 'Preserved']),
  Place(id: 'amalfi_amalfi_coast', name: 'Amalfi', city: 'Amalfi Coast', country: 'Italy', cat: Cat.attraction, img: 'Amalfi', rating: 4.7, reviews: 6300, blurb: 'The town that gave the coast its name.', tags: ['Cathedral', 'Coast', 'Lemons']),
  Place(id: 'ravello_amalfi_coast', name: 'Ravello', city: 'Amalfi Coast', country: 'Italy', cat: Cat.gem, img: 'Ravello', rating: 4.8, reviews: 3700, blurb: 'Cliff-top villas with the coast\'s best views.', price: '\$', tags: ['Villa gardens', 'Views', 'Concerts']),
  Place(id: 'lake_braies_dolomites', name: 'Lake Braies', city: 'Dolomites', country: 'Italy', cat: Cat.gem, img: 'Pragser_Wildsee', rating: 4.8, reviews: 5100, blurb: 'An emerald lake with wooden rowing boats.', tags: ['Lake', 'Rowing', 'Mountains']),
  Place(id: 'seceda_dolomites', name: 'Seceda', city: 'Dolomites', country: 'Italy', cat: Cat.attraction, img: 'Amalfi_Coast', rating: 4.9, reviews: 3300, blurb: 'A dramatic ridgeline above Val Gardena.', price: '\$\$', tags: ['Ridgeline', 'Hiking', 'Cable car']),
  Place(id: 'pizzeria_gino_sorbillo_lievito_madre_al_mare_naples', name: 'Pizzeria Gino Sorbillo Lievito Madre al Mare', city: 'Naples', country: 'Italy', cat: Cat.restaurant, img: 'Pizza', rating: 4.5, reviews: 3100, blurb: 'Neapolitan pizza on the seafront.', price: '\$', tags: ['Pizza', 'Seafront', 'Margherita']),
  Place(id: 'palacio_real_gardens_madrid', name: 'Palacio Real Gardens', city: 'Madrid', country: 'Spain', cat: Cat.historical, img: 'Royal_Palace_of_Madrid', rating: 4.6, reviews: 5100, blurb: 'The Sabatini and Campo del Moro gardens.', tags: ['Gardens', 'Free', 'Palace']),
  Place(id: 'puerta_del_sol_madrid', name: 'Puerta del Sol', city: 'Madrid', country: 'Spain', cat: Cat.attraction, img: 'Puerta_del_Sol', rating: 4.4, reviews: 14200, blurb: 'Madrid\'s busiest square and Spain\'s kilometre zero.', tags: ['Square', 'Kilometre zero', 'Bear statue']),
  Place(id: 'plaza_mayor_madrid', name: 'Plaza Mayor', city: 'Madrid', country: 'Spain', cat: Cat.attraction, img: 'Plaza_Mayor,_Madrid', rating: 4.6, reviews: 18400, blurb: 'An arcaded 17th-century square.', tags: ['Square', 'Arcades', 'Christmas market']),
  Place(id: 'reina_sofia_museum_madrid', name: 'Reina Sofía Museum', city: 'Madrid', country: 'Spain', cat: Cat.attraction, img: 'Museo_Reina_Sofía', rating: 4.6, reviews: 9800, blurb: 'Home of Picasso\'s Guernica.', price: '\$\$', tags: ['Guernica', 'Picasso', 'Modern art']),
  Place(id: 'templo_de_debod_madrid', name: 'Templo de Debod', city: 'Madrid', country: 'Spain', cat: Cat.historical, img: 'Temple_of_Debod', rating: 4.6, reviews: 9200, blurb: 'A real Egyptian temple, best at sunset.', tags: ['Egyptian temple', 'Sunset', 'Free']),
  Place(id: 'casa_mila_barcelona', name: 'Casa Milà', city: 'Barcelona', country: 'Spain', cat: Cat.attraction, img: 'Casa_Milà', rating: 4.6, reviews: 14900, blurb: 'Gaudí\'s wavy apartment block with warrior chimneys.', price: '\$\$', tags: ['Gaudí', 'Rooftop', 'Modernisme']),
  Place(id: 'barceloneta_beach_barcelona', name: 'Barceloneta Beach', city: 'Barcelona', country: 'Spain', cat: Cat.attraction, img: 'Sagrada_Família', rating: 4.4, reviews: 11200, blurb: 'Barcelona\'s city beach.', tags: ['Beach', 'City', 'Free']),
  Place(id: 'gothic_quarter_barcelona', name: 'Gothic Quarter', city: 'Barcelona', country: 'Spain', cat: Cat.gem, img: 'Gothic_Quarter,_Barcelona', rating: 4.7, reviews: 13600, blurb: 'Narrow medieval lanes around the cathedral.', tags: ['Medieval', 'Lanes', 'Cathedral']),
  Place(id: 'montjuic_barcelona', name: 'Montjuïc', city: 'Barcelona', country: 'Spain', cat: Cat.attraction, img: 'Montjuïc', rating: 4.6, reviews: 7900, blurb: 'A hill of museums, gardens and the Magic Fountain.', tags: ['Cable car', 'Castle', 'Magic fountain']),
  Place(id: 'seville_cathedral_seville', name: 'Seville Cathedral', city: 'Seville', country: 'Spain', cat: Cat.historical, img: 'Seville_Cathedral', rating: 4.8, reviews: 17300, blurb: 'The Giralda was once the minaret of the great mosque.', price: '\$\$', tags: ['Giralda', 'Gothic', 'Columbus']),
  Place(id: 'barrio_santa_cruz_seville', name: 'Barrio Santa Cruz', city: 'Seville', country: 'Spain', cat: Cat.gem, img: 'Santa_Cruz,_Seville', rating: 4.7, reviews: 6800, blurb: 'Whitewashed lanes and hidden patios.', tags: ['Old quarter', 'Orange trees', 'Patios']),
  Place(id: 'generalife_granada', name: 'Generalife', city: 'Granada', country: 'Spain', cat: Cat.historical, img: 'Generalife', rating: 4.8, reviews: 7200, blurb: 'The summer palace gardens of the Nasrid sultans.', price: '\$\$', tags: ['Gardens', 'Nasrid', 'UNESCO']),
  Place(id: 'sacromonte_granada', name: 'Sacromonte', city: 'Granada', country: 'Spain', cat: Cat.gem, img: 'Sacromonte', rating: 4.6, reviews: 2900, blurb: 'Cave houses with views of the Alhambra.', tags: ['Cave houses', 'Views', 'Flamenco']),
  Place(id: 'ronda_bullring_gardens_ronda', name: 'Ronda Bullring Gardens', city: 'Ronda', country: 'Spain', cat: Cat.attraction, img: 'Ronda', rating: 4.5, reviews: 2100, blurb: 'Cliff-edge gardens with views over the gorge.', tags: ['Views', 'Cliff', 'Walks']),
  Place(id: 'alcazaba_of_malaga_malaga', name: 'Alcazaba of Málaga', city: 'Málaga', country: 'Spain', cat: Cat.historical, img: 'Alcazaba_of_Málaga', rating: 4.7, reviews: 7100, blurb: 'A Moorish palace-fortress above the port.', price: '\$', tags: ['Moorish fortress', 'Gardens', 'Views']),
  Place(id: 'nerja_caves_nerja', name: 'Nerja Caves', city: 'Nerja', country: 'Spain', cat: Cat.attraction, img: 'Alhambra', rating: 4.6, reviews: 5900, blurb: 'Vast caves with one of the world\'s largest columns.', price: '\$', tags: ['Caves', 'Family', 'Stalactites']),
  Place(id: 'ibiza_old_town_ibiza', name: 'Ibiza Old Town', city: 'Ibiza', country: 'Spain', cat: Cat.attraction, img: 'Alhambra', rating: 4.6, reviews: 4100, blurb: 'The walled hilltop Dalt Vila.', tags: ['UNESCO', 'Walls', 'Views']),
  Place(id: 'city_of_arts_and_sciences_valencia', name: 'City of Arts and Sciences', city: 'Valencia', country: 'Spain', cat: Cat.attraction, img: 'City_of_Arts_and_Sciences', rating: 4.8, reviews: 14100, blurb: 'Futuristic buildings and Europe\'s biggest aquarium.', price: '\$\$', tags: ['Architecture', 'Aquarium', 'Family']),
  Place(id: 'st_paul_s_cathedral_london', name: 'St Paul\'s Cathedral', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'St_Paul\'s_Cathedral', rating: 4.7, reviews: 17900, blurb: 'Wren\'s masterpiece. Climb to the Golden Gallery.', price: '\$\$', tags: ['Dome', 'Whispering Gallery', 'Wren']),
  Place(id: 'big_ben_london', name: 'Big Ben', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'Big_Ben', rating: 4.7, reviews: 23100, blurb: 'The clock tower of the Houses of Parliament.', tags: ['Landmark', 'Westminster', 'Free']),
  Place(id: 'covent_garden_london', name: 'Covent Garden', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'Covent_Garden', rating: 4.6, reviews: 16200, blurb: 'A covered market with street performers.', tags: ['Market', 'Street performers', 'Shopping']),
  Place(id: 'camden_market_london', name: 'Camden Market', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'Camden_Market', rating: 4.5, reviews: 14800, blurb: 'Street food from every corner of the world.', tags: ['Market', 'Street food', 'Vintage']),
  Place(id: 'greenwich_london', name: 'Greenwich', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'Greenwich', rating: 4.7, reviews: 7700, blurb: 'Stand on the Prime Meridian.', tags: ['Meridian', 'Park', 'Cutty Sark']),
  Place(id: 'victoria_and_albert_museum_london', name: 'Victoria and Albert Museum', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: 'Victoria_and_Albert_Museum', rating: 4.8, reviews: 12900, blurb: 'The world\'s greatest museum of art and design.', tags: ['Free', 'Design', 'Fashion']),
  Place(id: 'sky_garden_london', name: 'Sky Garden', city: 'London', country: 'United Kingdom', cat: Cat.attraction, img: '20_Fenchurch_Street', rating: 4.7, reviews: 9200, blurb: 'A free rooftop garden. Book online.', tags: ['Free', 'Views', 'Book ahead']),
  Place(id: 'shahi_pakwan_london', name: 'Shahi Pakwan', city: 'London', country: 'United Kingdom', cat: Cat.restaurant, img: 'Hyderabadi_biryani', rating: 4.5, reviews: 1600, blurb: 'Hyderabadi biryani and haleem in North London.', price: '\$', halal: true, tags: ['Halal', 'Hyderabadi', 'Biryani']),
  Place(id: 'royal_mile_edinburgh', name: 'Royal Mile', city: 'Edinburgh', country: 'United Kingdom', cat: Cat.historical, img: 'Royal_Mile', rating: 4.7, reviews: 13400, blurb: 'The street from the castle to Holyrood Palace.', tags: ['Old Town', 'Castle', 'Holyrood']),
  Place(id: 'holyrood_palace_edinburgh', name: 'Holyrood Palace', city: 'Edinburgh', country: 'United Kingdom', cat: Cat.historical, img: 'Holyrood_Palace', rating: 4.6, reviews: 5400, blurb: 'The monarch\'s official residence in Scotland.', price: '\$\$', tags: ['Royal', 'Abbey', 'Arthur\'s Seat']),
  Place(id: 'loch_ness_highlands', name: 'Loch Ness', city: 'Highlands', country: 'United Kingdom', cat: Cat.attraction, img: 'Loch_Ness', rating: 4.5, reviews: 8900, blurb: 'Search for Nessie from Urquhart Castle.', tags: ['Lake', 'Castle', 'Legend']),
  Place(id: 'eilean_donan_highlands', name: 'Eilean Donan', city: 'Highlands', country: 'United Kingdom', cat: Cat.attraction, img: 'Eilean_Donan', rating: 4.8, reviews: 6100, blurb: 'Scotland\'s most photographed castle.', price: '\$', tags: ['Castle', 'Lochs', 'Iconic']),
  Place(id: 'york_minster_york', name: 'York Minster', city: 'York', country: 'United Kingdom', cat: Cat.historical, img: 'York_Minster', rating: 4.8, reviews: 9100, blurb: 'One of the largest Gothic cathedrals in Europe.', price: '\$\$', tags: ['Gothic', 'Stained glass', 'Tower climb']),
  Place(id: 'the_shambles_york', name: 'The Shambles', city: 'York', country: 'United Kingdom', cat: Cat.gem, img: 'The_Shambles', rating: 4.7, reviews: 7300, blurb: 'A crooked medieval lane.', tags: ['Medieval street', 'Shops', 'Harry Potter']),
  Place(id: 'bath_royal_crescent_bath', name: 'Bath Royal Crescent', city: 'Bath', country: 'United Kingdom', cat: Cat.attraction, img: 'Royal_Crescent', rating: 4.7, reviews: 4900, blurb: 'A sweeping crescent of Georgian townhouses.', tags: ['Georgian', 'Architecture', 'Free']),
  Place(id: 'snowdonia_wales', name: 'Snowdonia', city: 'Wales', country: 'United Kingdom', cat: Cat.attraction, img: 'Snowdonia', rating: 4.9, reviews: 7800, blurb: 'Wales\'s highest mountains.', tags: ['Hiking', 'Mountains', 'National park']),
  Place(id: 'cardiff_castle_cardiff', name: 'Cardiff Castle', city: 'Cardiff', country: 'United Kingdom', cat: Cat.attraction, img: 'Cardiff_Castle', rating: 4.6, reviews: 4900, blurb: 'A Victorian Gothic castle with Roman walls.', price: '\$\$', tags: ['Castle', 'Victorian', 'Roman']),
  Place(id: 'top_of_the_rock_new_york_city', name: 'Top of the Rock', city: 'New York City', country: 'United States', cat: Cat.attraction, img: 'Top_of_the_Rock', rating: 4.8, reviews: 14100, blurb: 'The best view of the Empire State Building.', price: '\$\$', tags: ['Views', 'Rockefeller Center', 'Sunset']),
  Place(id: '9_11_memorial_new_york_city', name: '9/11 Memorial', city: 'New York City', country: 'United States', cat: Cat.attraction, img: 'National_September_11_Memorial_&_Museum', rating: 4.8, reviews: 18200, blurb: 'Twin reflecting pools on the footprints of the towers.', tags: ['Memorial', 'Free', 'History']),
  Place(id: 'the_high_line_new_york_city', name: 'The High Line', city: 'New York City', country: 'United States', cat: Cat.attraction, img: 'High_Line', rating: 4.7, reviews: 13900, blurb: 'An elevated railway turned into a park.', tags: ['Free', 'Elevated park', 'Walks']),
  Place(id: 'american_museum_of_natural_history_new_york_city', name: 'American Museum of Natural History', city: 'New York City', country: 'United States', cat: Cat.attraction, img: 'American_Museum_of_Natural_History', rating: 4.7, reviews: 16100, blurb: 'Dinosaurs and a planetarium.', price: '\$\$', tags: ['Dinosaurs', 'Family', 'Planetarium']),
  Place(id: 'navy_pier_chicago', name: 'Navy Pier', city: 'Chicago', country: 'United States', cat: Cat.attraction, img: 'Navy_Pier', rating: 4.5, reviews: 9100, blurb: 'A lakefront pier with a Ferris wheel.', tags: ['Family', 'Ferris wheel', 'Lake']),
  Place(id: 'art_institute_of_chicago_chicago', name: 'Art Institute of Chicago', city: 'Chicago', country: 'United States', cat: Cat.attraction, img: 'Art_Institute_of_Chicago', rating: 4.8, reviews: 9700, blurb: 'Seurat, Monet and American Gothic.', price: '\$\$', tags: ['Art', 'Impressionists', 'Lions']),
  Place(id: 'willis_tower_skydeck_chicago', name: 'Willis Tower Skydeck', city: 'Chicago', country: 'United States', cat: Cat.attraction, img: 'Willis_Tower', rating: 4.6, reviews: 8200, blurb: 'Step onto the glass box 412 metres up.', price: '\$\$', tags: ['Glass ledge', 'Views', 'Skyscraper']),
  Place(id: 'universal_studios_hollywood_los_angeles', name: 'Universal Studios Hollywood', city: 'Los Angeles', country: 'United States', cat: Cat.attraction, img: 'Universal_Studios_Hollywood', rating: 4.6, reviews: 17200, blurb: 'Rides and a real working studio tour.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Studio tour']),
  Place(id: 'getty_center_los_angeles', name: 'Getty Center', city: 'Los Angeles', country: 'United States', cat: Cat.attraction, img: 'Getty_Center', rating: 4.8, reviews: 9900, blurb: 'Free art museum on a hilltop.', tags: ['Free', 'Art', 'Gardens']),
  Place(id: 'venice_beach_los_angeles', name: 'Venice Beach', city: 'Los Angeles', country: 'United States', cat: Cat.attraction, img: 'Hollywood_Sign', rating: 4.4, reviews: 12800, blurb: 'A colourful boardwalk and skate park.', tags: ['Beach', 'Boardwalk', 'Skate park']),
  Place(id: 'pike_place_market_seattle', name: 'Pike Place Market', city: 'Seattle', country: 'United States', cat: Cat.attraction, img: 'Pike_Place_Market', rating: 4.7, reviews: 14100, blurb: 'The fish-throwing market on the waterfront.', tags: ['Market', 'Fish toss', 'Waterfront']),
  Place(id: 'space_needle_seattle', name: 'Space Needle', city: 'Seattle', country: 'United States', cat: Cat.attraction, img: 'Space_Needle', rating: 4.6, reviews: 11800, blurb: 'A rotating glass floor high above Seattle.', price: '\$\$', tags: ['Views', 'Landmark', 'Glass floor']),
  Place(id: 'freedom_trail_boston', name: 'Freedom Trail', city: 'Boston', country: 'United States', cat: Cat.attraction, img: 'Freedom_Trail', rating: 4.7, reviews: 7900, blurb: 'A red-brick line linking 16 historic sites.', tags: ['History', 'Walking trail', 'Free']),
  Place(id: 'kennedy_space_center_orlando', name: 'Kennedy Space Center', city: 'Orlando', country: 'United States', cat: Cat.attraction, img: 'Kennedy_Space_Center_Visitor_Complex', rating: 4.8, reviews: 13100, blurb: 'Rocket launches and a Space Shuttle.', price: '\$\$\$', tags: ['NASA', 'Rockets', 'Family']),
  Place(id: 'everglades_national_park_miami', name: 'Everglades National Park', city: 'Miami', country: 'United States', cat: Cat.attraction, img: 'Everglades_National_Park', rating: 4.6, reviews: 6800, blurb: 'Airboats through the sawgrass.', price: '\$\$', tags: ['Wetlands', 'Airboat', 'Alligators']),
  Place(id: 'bryce_canyon_utah', name: 'Bryce Canyon', city: 'Utah', country: 'United States', cat: Cat.attraction, img: 'Bryce_Canyon_National_Park', rating: 4.9, reviews: 7100, blurb: 'An amphitheatre of orange hoodoos.', price: '\$', tags: ['Hoodoos', 'Hiking', 'Sunrise']),
  Place(id: 'glacier_national_park_montana', name: 'Glacier National Park', city: 'Montana', country: 'United States', cat: Cat.attraction, img: 'Glacier_National_Park_(U.S.)', rating: 4.9, reviews: 5400, blurb: 'Going-to-the-Sun Road and turquoise lakes.', price: '\$', tags: ['Glaciers', 'Hiking', 'Lakes']),
  Place(id: 'smithsonian_national_zoo_washington_d_c', name: 'Smithsonian National Zoo', city: 'Washington, D.C.', country: 'United States', cat: Cat.attraction, img: 'National_Zoological_Park_(United_States)', rating: 4.6, reviews: 6700, blurb: 'A free zoo with giant pandas.', tags: ['Free', 'Family', 'Pandas']),
  Place(id: 'niagara_falls_state_park_niagara_falls', name: 'Niagara Falls State Park', city: 'Niagara Falls', country: 'United States', cat: Cat.attraction, img: 'Niagara_Falls_State_Park', rating: 4.7, reviews: 12100, blurb: 'Get soaked on the American side.', tags: ['Waterfalls', 'Maid of the Mist', 'Family']),
  Place(id: 'shatila_bakery_dearborn', name: 'Shatila Bakery', city: 'Dearborn', country: 'United States', cat: Cat.restaurant, img: 'Knafeh', rating: 4.7, reviews: 3100, blurb: 'Kunafa and baklava in Dearborn since 1979.', price: '\$', halal: true, tags: ['Halal', 'Arabic sweets', 'Since 1979']),
  Place(id: 'nile_felucca_ride_aswan', name: 'Nile Felucca Ride', city: 'Aswan', country: 'Egypt', cat: Cat.attraction, img: 'Felucca', rating: 4.8, reviews: 4100, blurb: 'Sail around Elephantine Island at sunset.', price: '\$', tags: ['Felucca', 'Sunset', 'Nile']),
  Place(id: 'nubian_village_aswan', name: 'Nubian Village', city: 'Aswan', country: 'Egypt', cat: Cat.gem, img: 'Nubians', rating: 4.6, reviews: 3600, blurb: 'Colourful Nubian houses and hospitality.', price: '\$', tags: ['Nubian culture', 'Colourful houses', 'Boat']),
  Place(id: 'kom_ombo_temple_kom_ombo', name: 'Kom Ombo Temple', city: 'Kom Ombo', country: 'Egypt', cat: Cat.historical, img: 'Temple_of_Kom_Ombo', rating: 4.7, reviews: 5800, blurb: 'A double temple on the river.', price: '\$', tags: ['Temple', 'Crocodile museum', 'Nile']),
  Place(id: 'edfu_temple_edfu', name: 'Edfu Temple', city: 'Edfu', country: 'Egypt', cat: Cat.historical, img: 'Temple_of_Edfu', rating: 4.8, reviews: 5900, blurb: 'The best-preserved temple in Egypt.', price: '\$', tags: ['Temple', 'Horus', 'Preserved']),
  Place(id: 'luxor_hot_air_balloon_luxor', name: 'Luxor Hot Air Balloon', city: 'Luxor', country: 'Egypt', cat: Cat.attraction, img: 'Luxor', rating: 4.8, reviews: 4800, blurb: 'Float over the Valley of the Kings at sunrise.', price: '\$\$\$', tags: ['Balloon', 'Sunrise', 'West Bank']),
  Place(id: 'colossi_of_memnon_luxor', name: 'Colossi of Memnon', city: 'Luxor', country: 'Egypt', cat: Cat.historical, img: 'Colossi_of_Memnon', rating: 4.5, reviews: 5100, blurb: 'Two giant seated statues of Amenhotep III.', tags: ['Statues', 'West Bank', 'Free']),
  Place(id: 'grand_egyptian_museum_giza', name: 'Grand Egyptian Museum', city: 'Giza', country: 'Egypt', cat: Cat.attraction, img: 'Grand_Egyptian_Museum', rating: 4.8, reviews: 7900, blurb: 'The world\'s largest archaeological museum.', price: '\$\$', tags: ['Museum', 'Tutankhamun', 'Pyramids view']),
  Place(id: 'mosque_of_muhammad_ali_cairo', name: 'Mosque of Muhammad Ali', city: 'Cairo', country: 'Egypt', cat: Cat.historical, img: 'Mosque_of_Muhammad_Ali', rating: 4.8, reviews: 9300, blurb: 'The alabaster mosque crowning the Citadel.', price: '\$', tags: ['Mosque', 'Citadel', 'Alabaster']),
  Place(id: 'coptic_cairo_cairo', name: 'Coptic Cairo', city: 'Cairo', country: 'Egypt', cat: Cat.gem, img: 'Coptic_Cairo', rating: 4.6, reviews: 4100, blurb: 'Ancient churches and the Ben Ezra synagogue.', tags: ['Churches', 'History', 'Old Cairo']),
  Place(id: 'cairo_tower_cairo', name: 'Cairo Tower', city: 'Cairo', country: 'Egypt', cat: Cat.attraction, img: 'Cairo_Tower', rating: 4.5, reviews: 6200, blurb: 'A lotus-shaped tower with views to the pyramids.', price: '\$', tags: ['Views', 'Nile', 'Zamalek']),
  Place(id: 'montaza_palace_gardens_alexandria', name: 'Montaza Palace Gardens', city: 'Alexandria', country: 'Egypt', cat: Cat.attraction, img: 'Montaza_Palace', rating: 4.5, reviews: 5300, blurb: 'Royal gardens and beaches on the Mediterranean.', price: '\$', tags: ['Gardens', 'Beach', 'Palace']),
  Place(id: 'sharm_naama_bay_sharm_el_sheikh', name: 'Sharm Naama Bay', city: 'Sharm El Sheikh', country: 'Egypt', cat: Cat.attraction, img: 'Naama_Bay', rating: 4.5, reviews: 6100, blurb: 'The lively bay of Sharm with reefs nearby.', tags: ['Beach', 'Promenade', 'Diving']),
  Place(id: 'el_gouna_hurghada', name: 'El Gouna', city: 'Hurghada', country: 'Egypt', cat: Cat.attraction, img: 'El_Gouna', rating: 4.6, reviews: 4900, blurb: 'A lagoon town of canals and beaches.', tags: ['Lagoons', 'Kitesurfing', 'Family']),
  Place(id: 'marsa_alam_abu_dabbab_marsa_alam', name: 'Marsa Alam Abu Dabbab', city: 'Marsa Alam', country: 'Egypt', cat: Cat.attraction, img: 'Marsa_Alam', rating: 4.7, reviews: 2600, blurb: 'Snorkel with turtles and maybe a dugong.', tags: ['Turtles', 'Dugongs', 'Snorkelling']),
  Place(id: 'fayoum_wadi_el_rayan_fayoum', name: 'Fayoum Wadi El Rayan', city: 'Fayoum', country: 'Egypt', cat: Cat.gem, img: 'Wadi_El_Rayan', rating: 4.6, reviews: 2100, blurb: 'Desert lakes and Egypt\'s only waterfalls.', price: '\$', tags: ['Waterfalls', 'Desert lakes', 'Day trip']),
  Place(id: 'menara_gardens_marrakech', name: 'Menara Gardens', city: 'Marrakech', country: 'Morocco', cat: Cat.attraction, img: 'Menara_gardens', rating: 4.3, reviews: 7800, blurb: 'An olive grove and pool facing the Atlas.', tags: ['Gardens', 'Atlas views', 'Pavilion']),
  Place(id: 'saadian_tombs_marrakech', name: 'Saadian Tombs', city: 'Marrakech', country: 'Morocco', cat: Cat.historical, img: 'Saadian_Tombs', rating: 4.5, reviews: 7600, blurb: 'Lavish 16th-century royal tombs.', price: '\$', tags: ['Tombs', 'Saadian', 'Carved cedar']),
  Place(id: 'ourika_valley_marrakech', name: 'Ourika Valley', city: 'Marrakech', country: 'Morocco', cat: Cat.gem, img: 'Ourika_Valley', rating: 4.6, reviews: 4100, blurb: 'Berber villages and waterfalls an hour from Marrakech.', tags: ['Atlas', 'Waterfalls', 'Day trip']),
  Place(id: 'agafay_desert_marrakech', name: 'Agafay Desert', city: 'Marrakech', country: 'Morocco', cat: Cat.attraction, img: 'Koutoubia_Mosque', rating: 4.7, reviews: 3900, blurb: 'A rocky desert of luxury camps near the city.', price: '\$\$', tags: ['Stone desert', 'Camps', 'Sunset']),
  Place(id: 'al_attarine_madrasa_fes', name: 'Al-Attarine Madrasa', city: 'Fes', country: 'Morocco', cat: Cat.historical, img: 'Al-Attarine_Madrasa', rating: 4.7, reviews: 2300, blurb: 'A jewel-box Marinid madrasa.', price: '\$', tags: ['Madrasa', 'Marinid', 'Tiles']),
  Place(id: 'bab_mansour_meknes', name: 'Bab Mansour', city: 'Meknes', country: 'Morocco', cat: Cat.historical, img: 'Bab_Mansour', rating: 4.5, reviews: 2300, blurb: 'The grandest gate in Morocco.', tags: ['Gate', 'Imperial city', 'Tiles']),
  Place(id: 'akchour_waterfalls_chefchaouen', name: 'Akchour Waterfalls', city: 'Chefchaouen', country: 'Morocco', cat: Cat.attraction, img: 'Chefchaouen', rating: 4.7, reviews: 2700, blurb: 'A river hike to waterfalls and a natural arch.', tags: ['Hiking', 'Waterfalls', 'Bridge of God']),
  Place(id: 'taghazout_agadir', name: 'Taghazout', city: 'Agadir', country: 'Morocco', cat: Cat.attraction, img: 'Taghazout', rating: 4.6, reviews: 3100, blurb: 'Morocco\'s surfing village.', tags: ['Surf', 'Beach', 'Village']),
  Place(id: 'dakhla_lagoon_dakhla', name: 'Dakhla Lagoon', city: 'Dakhla', country: 'Morocco', cat: Cat.attraction, img: 'Dakhla,_Western_Sahara', rating: 4.8, reviews: 1600, blurb: 'A desert lagoon famous for kitesurfing.', tags: ['Kitesurfing', 'Lagoon', 'Desert']),
  Place(id: 'mausoleum_of_mohammed_v_rabat', name: 'Mausoleum of Mohammed V', city: 'Rabat', country: 'Morocco', cat: Cat.historical, img: 'Mausoleum_of_Mohammed_V', rating: 4.7, reviews: 3900, blurb: 'The royal mausoleum beside the Hassan Tower.', tags: ['Mausoleum', 'Guards', 'Free']),
  Place(id: 'tangier_kasbah_tangier', name: 'Tangier Kasbah', city: 'Tangier', country: 'Morocco', cat: Cat.attraction, img: 'Tangier', rating: 4.5, reviews: 3400, blurb: 'A hilltop kasbah facing Spain.', tags: ['Kasbah', 'Views', 'Museum']),
  Place(id: 'le_jardin_marrakech', name: 'Le Jardin', city: 'Marrakech', country: 'Morocco', cat: Cat.restaurant, img: 'Marrakesh', rating: 4.4, reviews: 3100, blurb: 'A green garden courtyard restaurant in the medina.', price: '\$\$', halal: true, tags: ['Moroccan', 'Garden', 'Medina']),
  Place(id: 'chez_lamine_hadj_mustapha_marrakech', name: 'Chez Lamine Hadj Mustapha', city: 'Marrakech', country: 'Morocco', cat: Cat.restaurant, img: 'Mechoui', rating: 4.6, reviews: 2400, blurb: 'Slow-roasted lamb pulled from underground ovens.', price: '\$', halal: true, tags: ['Tanjia', 'Mechoui', 'Local']),
  Place(id: 'la_sultana_marrakech_marrakech', name: 'La Sultana Marrakech', city: 'Marrakech', country: 'Morocco', cat: Cat.stay, img: 'Marrakesh', rating: 4.7, reviews: 1300, blurb: 'A luxury riad beside the Saadian Tombs.', price: '\$\$\$\$', tags: ['Riad', 'Kasbah', 'Spa']),
  Place(id: 'wat_saket_bangkok', name: 'Wat Saket', city: 'Bangkok', country: 'Thailand', cat: Cat.historical, img: 'Wat_Saket', rating: 4.6, reviews: 6900, blurb: 'Climb the Golden Mount for views over old Bangkok.', price: '\$', tags: ['Golden Mount', 'Views', 'Temple']),
  Place(id: 'jim_thompson_house_bangkok', name: 'Jim Thompson House', city: 'Bangkok', country: 'Thailand', cat: Cat.historical, img: 'Jim_Thompson_House', rating: 4.5, reviews: 5400, blurb: 'Traditional teak houses of the silk king.', price: '\$', tags: ['Thai houses', 'Silk', 'Museum']),
  Place(id: 'asiatique_the_riverfront_bangkok', name: 'Asiatique the Riverfront', city: 'Bangkok', country: 'Thailand', cat: Cat.attraction, img: 'Asiatique', rating: 4.4, reviews: 9300, blurb: 'A riverside night market.', tags: ['Night market', 'Riverside', 'Ferris wheel']),
  Place(id: 'iconsiam_bangkok', name: 'ICONSIAM', city: 'Bangkok', country: 'Thailand', cat: Cat.attraction, img: 'Iconsiam', rating: 4.6, reviews: 11200, blurb: 'A riverside mega mall with an indoor floating market.', tags: ['Mall', 'Riverside', 'Floating market']),
  Place(id: 'wat_chedi_luang_chiang_mai', name: 'Wat Chedi Luang', city: 'Chiang Mai', country: 'Thailand', cat: Cat.historical, img: 'Wat_Chedi_Luang', rating: 4.6, reviews: 5700, blurb: 'A ruined giant chedi in Chiang Mai\'s old city.', price: '\$', tags: ['Ruined chedi', 'Monk chat', 'Old City']),
  Place(id: 'elephant_nature_park_chiang_mai', name: 'Elephant Nature Park', city: 'Chiang Mai', country: 'Thailand', cat: Cat.attraction, img: 'Elephant_Nature_Park', rating: 4.8, reviews: 5900, blurb: 'An ethical sanctuary for rescued elephants.', price: '\$\$\$', tags: ['Ethical', 'Elephants', 'Sanctuary']),
  Place(id: 'big_buddha_phuket_phuket', name: 'Big Buddha Phuket', city: 'Phuket', country: 'Thailand', cat: Cat.attraction, img: 'Phuket_Province', rating: 4.6, reviews: 7100, blurb: 'A 45-metre marble Buddha on a hilltop.', tags: ['Buddha', 'Views', 'Free']),
  Place(id: 'patong_beach_phuket', name: 'Patong Beach', city: 'Phuket', country: 'Thailand', cat: Cat.attraction, img: 'Patong', rating: 4.3, reviews: 9800, blurb: 'Phuket\'s busiest beach.', tags: ['Beach', 'Water sports', 'Busy']),
  Place(id: 'kata_beach_phuket', name: 'Kata Beach', city: 'Phuket', country: 'Thailand', cat: Cat.attraction, img: 'Kata_Beach', rating: 4.6, reviews: 5100, blurb: 'A calmer, family-friendly beach.', tags: ['Beach', 'Surf', 'Family']),
  Place(id: 'koh_lipe_satun', name: 'Koh Lipe', city: 'Satun', country: 'Thailand', cat: Cat.gem, img: 'Ko_Lipe', rating: 4.7, reviews: 2900, blurb: 'A tiny island near Malaysia with clear water.', tags: ['Island', 'Snorkelling', 'Walking Street']),
  Place(id: 'koh_tao_surat_thani', name: 'Koh Tao', city: 'Surat Thani', country: 'Thailand', cat: Cat.gem, img: 'Ko_Tao', rating: 4.7, reviews: 4100, blurb: 'One of the world\'s top places to learn to dive.', tags: ['Diving', 'Island', 'Beaches']),
  Place(id: 'koh_samui_surat_thani', name: 'Koh Samui', city: 'Surat Thani', country: 'Thailand', cat: Cat.attraction, img: 'Ko_Samui', rating: 4.6, reviews: 7800, blurb: 'Palm-fringed beaches and resorts.', tags: ['Island', 'Beaches', 'Resorts']),
  Place(id: 'wat_phra_that_doi_kong_mu_mae_hong_son', name: 'Wat Phra That Doi Kong Mu', city: 'Mae Hong Son', country: 'Thailand', cat: Cat.historical, img: 'Mae_Hong_Son', rating: 4.6, reviews: 1100, blurb: 'A hilltop temple above a mountain town.', tags: ['Temple', 'Mountains', 'Views']),
  Place(id: 'masjid_jamek_kuala_lumpur', name: 'Masjid Jamek', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.historical, img: 'Masjid_Jamek', rating: 4.6, reviews: 4900, blurb: 'Kuala Lumpur\'s oldest mosque where two rivers meet.', tags: ['Mosque', 'River confluence', 'Moorish']),
  Place(id: 'kl_tower_kuala_lumpur', name: 'KL Tower', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.attraction, img: 'Kuala_Lumpur_Tower', rating: 4.6, reviews: 9100, blurb: 'A sky box with views of the Petronas Towers.', price: '\$\$', tags: ['Views', 'Sky box', 'Landmark']),
  Place(id: 'merdeka_square_kuala_lumpur', name: 'Merdeka Square', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.attraction, img: 'Merdeka_Square,_Kuala_Lumpur', rating: 4.5, reviews: 6100, blurb: 'Where Malaysian independence was declared.', tags: ['History', 'Free', 'Colonial']),
  Place(id: 'aquaria_klcc_kuala_lumpur', name: 'Aquaria KLCC', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.attraction, img: 'Aquaria_KLCC', rating: 4.5, reviews: 7100, blurb: 'An aquarium with a 90-metre tunnel.', price: '\$\$', tags: ['Aquarium', 'Family', 'Tunnel']),
  Place(id: 'islamic_arts_museum_malaysia_kuala_lumpur', name: 'Islamic Arts Museum Malaysia', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.attraction, img: 'Islamic_Arts_Museum_Malaysia', rating: 4.8, reviews: 5300, blurb: 'One of the largest Islamic art museums in the world.', price: '\$', tags: ['Islamic art', 'Museum', 'Domes']),
  Place(id: 'kampung_baru_kuala_lumpur', name: 'Kampung Baru', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.gem, img: 'Petronas_Towers', rating: 4.4, reviews: 2600, blurb: 'A Malay village surrounded by skyscrapers.', tags: ['Malay village', 'Food', 'Skyline']),
  Place(id: 'langkawi_cable_car_langkawi', name: 'Langkawi Cable Car', city: 'Langkawi', country: 'Malaysia', cat: Cat.attraction, img: 'Langkawi_Cable_Car', rating: 4.7, reviews: 8800, blurb: 'A steep cable car up Gunung Mat Cincang.', price: '\$\$', tags: ['Cable car', 'Sky Bridge', 'Views']),
  Place(id: 'tanjung_rhu_beach_langkawi', name: 'Tanjung Rhu Beach', city: 'Langkawi', country: 'Malaysia', cat: Cat.attraction, img: 'Langkawi', rating: 4.6, reviews: 3200, blurb: 'A quiet beach of soft sand and limestone islets.', tags: ['Beach', 'Calm', 'Sunset']),
  Place(id: 'kinabalu_park_sabah', name: 'Kinabalu Park', city: 'Sabah', country: 'Malaysia', cat: Cat.attraction, img: 'Kinabalu_National_Park', rating: 4.8, reviews: 3300, blurb: 'Gardens and trails at the foot of Mount Kinabalu.', price: '\$', tags: ['UNESCO', 'Rainforest', 'Hiking']),
  Place(id: 'sepilok_orangutan_centre_sabah', name: 'Sepilok Orangutan Centre', city: 'Sabah', country: 'Malaysia', cat: Cat.attraction, img: 'Sepilok_Orangutan_Rehabilitation_Centre', rating: 4.7, reviews: 3900, blurb: 'Watch rescued orangutans at feeding time.', price: '\$', tags: ['Orangutans', 'Family', 'Rainforest']),
  Place(id: 'redang_island_terengganu', name: 'Redang Island', city: 'Terengganu', country: 'Malaysia', cat: Cat.gem, img: 'Redang_Island', rating: 4.8, reviews: 2900, blurb: 'White sand and clear water off the east coast.', tags: ['Island', 'Snorkelling', 'Turtles']),
  Place(id: 'armenian_street_penang', name: 'Armenian Street', city: 'Penang', country: 'Malaysia', cat: Cat.attraction, img: 'George_Town,_Penang', rating: 4.6, reviews: 4100, blurb: 'George Town\'s street-art lane.', tags: ['Street art', 'Heritage', 'Shophouses']),
  Place(id: 'restoran_kapitan_penang', name: 'Restoran Kapitan', city: 'Penang', country: 'Malaysia', cat: Cat.restaurant, img: 'Tandoori_chicken', rating: 4.4, reviews: 3900, blurb: 'Tandoori chicken and nasi kandar on Chulia Street.', price: '\$', halal: true, tags: ['Halal', 'Tandoori', 'Chicken']),
  Place(id: 'hadramawt_restaurant_kuala_lumpur', name: 'Hadramawt Restaurant', city: 'Kuala Lumpur', country: 'Malaysia', cat: Cat.restaurant, img: 'Mandi_(food)', rating: 4.4, reviews: 2100, blurb: 'Arab mandi and grills in Bukit Bintang.', price: '\$\$', halal: true, tags: ['Halal', 'Arab', 'Mandi']),
  Place(id: 'besakih_temple_bali', name: 'Besakih Temple', city: 'Bali', country: 'Indonesia', cat: Cat.historical, img: 'Besakih', rating: 4.5, reviews: 5800, blurb: 'Bali\'s largest and holiest temple complex.', price: '\$', tags: ['Mother temple', 'Mount Agung', 'Bali']),
  Place(id: 'mount_batur_bali', name: 'Mount Batur', city: 'Bali', country: 'Indonesia', cat: Cat.attraction, img: 'Mount_Batur', rating: 4.7, reviews: 6900, blurb: 'A pre-dawn hike to watch sunrise over the caldera.', price: '\$\$', tags: ['Volcano', 'Sunrise hike', 'Lake']),
  Place(id: 'sekumpul_waterfall_bali', name: 'Sekumpul Waterfall', city: 'Bali', country: 'Indonesia', cat: Cat.gem, img: 'Bali', rating: 4.8, reviews: 3600, blurb: 'Bali\'s most beautiful waterfall, deep in the north.', price: '\$', tags: ['Waterfall', 'Hike', 'Jungle']),
  Place(id: 'seminyak_beach_bali', name: 'Seminyak Beach', city: 'Bali', country: 'Indonesia', cat: Cat.attraction, img: 'Seminyak', rating: 4.5, reviews: 7200, blurb: 'A wide sunset beach lined with cafés.', tags: ['Beach', 'Sunset', 'Cafés']),
  Place(id: 'kraton_yogyakarta_yogyakarta', name: 'Kraton Yogyakarta', city: 'Yogyakarta', country: 'Indonesia', cat: Cat.historical, img: 'Kraton_Ngayogyakarta_Hadiningrat', rating: 4.5, reviews: 4800, blurb: 'The living palace of the Sultan of Yogyakarta.', price: '\$', tags: ['Sultan\'s palace', 'Javanese', 'Gamelan']),
  Place(id: 'malioboro_street_yogyakarta', name: 'Malioboro Street', city: 'Yogyakarta', country: 'Indonesia', cat: Cat.attraction, img: 'Malioboro', rating: 4.5, reviews: 6100, blurb: 'Yogyakarta\'s buzzing shopping street.', tags: ['Shopping', 'Street food', 'Batik']),
  Place(id: 'national_monument_jakarta', name: 'National Monument', city: 'Jakarta', country: 'Indonesia', cat: Cat.attraction, img: 'National_Monument_(Indonesia)', rating: 4.5, reviews: 7900, blurb: 'Jakarta\'s gold-topped independence tower.', price: '\$', tags: ['Monument', 'Views', 'Merdeka Square']),
  Place(id: 'thousand_islands_jakarta', name: 'Thousand Islands', city: 'Jakarta', country: 'Indonesia', cat: Cat.attraction, img: 'Thousand_Islands_(Indonesia)', rating: 4.4, reviews: 2700, blurb: 'Islands a boat ride from Jakarta.', price: '\$\$', tags: ['Islands', 'Snorkelling', 'Day trip']),
  Place(id: 'tana_toraja_sulawesi', name: 'Tana Toraja', city: 'Sulawesi', country: 'Indonesia', cat: Cat.gem, img: 'Tana_Toraja_Regency', rating: 4.7, reviews: 1500, blurb: 'Boat-roofed houses in the Sulawesi highlands.', price: '\$', tags: ['Culture', 'Traditional houses', 'Highlands']),
  Place(id: 'lombok_pink_beach_lombok', name: 'Lombok Pink Beach', city: 'Lombok', country: 'Indonesia', cat: Cat.attraction, img: 'Lombok', rating: 4.6, reviews: 1800, blurb: 'A pink-sand beach on Lombok\'s south-east tip.', tags: ['Pink sand', 'Snorkelling', 'Remote']),
  Place(id: 'grand_mosque_of_central_java_semarang', name: 'Grand Mosque of Central Java', city: 'Semarang', country: 'Indonesia', cat: Cat.historical, img: 'Prambanan', rating: 4.8, reviews: 3100, blurb: 'A grand mosque with Madinah-style umbrellas.', tags: ['Mosque', 'Umbrellas', 'Tower']),
  Place(id: 'bebek_bengil_bali', name: 'Bebek Bengil', city: 'Bali', country: 'Indonesia', cat: Cat.restaurant, img: 'Ubud', rating: 4.4, reviews: 4800, blurb: 'Crispy duck with rice-field views in Ubud.', price: '\$\$', tags: ['Crispy duck', 'Rice fields', 'Ubud']),
  Place(id: 'soto_betawi_h_ma_ruf_jakarta', name: 'Soto Betawi H. Ma\'ruf', city: 'Jakarta', country: 'Indonesia', cat: Cat.restaurant, img: 'Soto_(food)', rating: 4.5, reviews: 1900, blurb: 'Jakarta\'s famous coconut beef soup since 1940.', price: '\$', halal: true, tags: ['Halal', 'Soto', 'Since 1940']),
  Place(id: 'lycabettus_hill_athens', name: 'Lycabettus Hill', city: 'Athens', country: 'Greece', cat: Cat.attraction, img: 'Mount_Lycabettus', rating: 4.7, reviews: 7300, blurb: 'The highest point in Athens.', tags: ['Views', 'Sunset', 'Funicular']),
  Place(id: 'acropolis_museum_athens', name: 'Acropolis Museum', city: 'Athens', country: 'Greece', cat: Cat.attraction, img: 'Acropolis_Museum', rating: 4.8, reviews: 14800, blurb: 'Walk over excavations on a glass floor.', price: '\$\$', tags: ['Museum', 'Parthenon marbles', 'Glass floor']),
  Place(id: 'temple_of_olympian_zeus_athens', name: 'Temple of Olympian Zeus', city: 'Athens', country: 'Greece', cat: Cat.historical, img: 'Temple_of_Olympian_Zeus,_Athens', rating: 4.5, reviews: 6900, blurb: 'Giant columns of the largest temple in Greece.', price: '\$', tags: ['Ruins', 'Columns', 'Ancient']),
  Place(id: 'fira_to_oia_hike_santorini', name: 'Fira to Oia Hike', city: 'Santorini', country: 'Greece', cat: Cat.attraction, img: 'Santorini', rating: 4.8, reviews: 3900, blurb: 'A 10 km caldera-edge hike.', tags: ['Hiking', 'Caldera', 'Sunset']),
  Place(id: 'red_beach_santorini', name: 'Red Beach', city: 'Santorini', country: 'Greece', cat: Cat.attraction, img: 'Red_Beach_(Santorini)', rating: 4.4, reviews: 5100, blurb: 'Red volcanic cliffs above a small beach.', tags: ['Beach', 'Red cliffs', 'Swimming']),
  Place(id: 'zagori_epirus', name: 'Zagori', city: 'Epirus', country: 'Greece', cat: Cat.gem, img: 'Zagori', rating: 4.8, reviews: 1600, blurb: 'Stone villages above Vikos Gorge.', tags: ['Stone villages', 'Vikos Gorge', 'Hiking']),
  Place(id: 'corfu_old_fortress_corfu', name: 'Corfu Old Fortress', city: 'Corfu', country: 'Greece', cat: Cat.attraction, img: 'Old_Fortress,_Corfu', rating: 4.6, reviews: 3800, blurb: 'A Venetian fortress on a promontory.', price: '\$', tags: ['Fortress', 'Views', 'Venetian']),
  Place(id: 'paleokastritsa_corfu', name: 'Paleokastritsa', city: 'Corfu', country: 'Greece', cat: Cat.attraction, img: 'Palaiokastritsa', rating: 4.7, reviews: 3600, blurb: 'Turquoise coves under a monastery.', tags: ['Beach', 'Coves', 'Monastery']),
  Place(id: 'nafplio_peloponnese', name: 'Nafplio', city: 'Peloponnese', country: 'Greece', cat: Cat.attraction, img: 'Nafplio', rating: 4.8, reviews: 4100, blurb: 'Greece\'s first capital with a hilltop fortress.', tags: ['Old town', 'Fortress', 'Seaside']),
  Place(id: 'mycenae_peloponnese', name: 'Mycenae', city: 'Peloponnese', country: 'Greece', cat: Cat.historical, img: 'Mycenae', rating: 4.6, reviews: 4300, blurb: 'The Lion Gate of Agamemnon\'s citadel.', price: '\$', tags: ['Lion Gate', 'Ancient', 'UNESCO']),
  Place(id: 'the_pearl_qatar_doha', name: 'The Pearl-Qatar', city: 'Doha', country: 'Qatar', cat: Cat.attraction, img: 'The_Pearl-Qatar', rating: 4.6, reviews: 7300, blurb: 'A man-made island of marinas and promenades.', tags: ['Marina', 'Waterfront', 'Dining']),
  Place(id: 'lusail_boulevard_lusail', name: 'Lusail Boulevard', city: 'Lusail', country: 'Qatar', cat: Cat.attraction, img: 'Lusail', rating: 4.6, reviews: 3900, blurb: 'A grand boulevard in the new city of Lusail.', tags: ['Boulevard', 'Night', 'Family']),
  Place(id: 'lusail_stadium_lusail', name: 'Lusail Stadium', city: 'Lusail', country: 'Qatar', cat: Cat.attraction, img: 'Lusail_Stadium', rating: 4.7, reviews: 2900, blurb: 'The golden bowl that hosted the 2022 World Cup final.', tags: ['World Cup', 'Architecture', 'Football']),
  Place(id: 'msheireb_downtown_doha', name: 'Msheireb Downtown', city: 'Doha', country: 'Qatar', cat: Cat.attraction, img: 'Msheireb_Downtown_Doha', rating: 4.6, reviews: 3600, blurb: 'A walkable downtown with heritage house museums.', tags: ['Architecture', 'Museums', 'Walkable']),
  Place(id: 'al_thakira_mangroves_al_khor', name: 'Al Thakira Mangroves', city: 'Al Khor', country: 'Qatar', cat: Cat.gem, img: 'Al_Khor', rating: 4.6, reviews: 1700, blurb: 'Kayak through calm mangrove channels.', tags: ['Kayaking', 'Mangroves', 'Birds']),
  Place(id: 'fire_station_museum_doha', name: 'Fire Station Museum', city: 'Doha', country: 'Qatar', cat: Cat.attraction, img: 'Doha', rating: 4.5, reviews: 1100, blurb: 'A fire station turned art space.', tags: ['Art', 'Free', 'Studios']),
  Place(id: 'mina_district_doha', name: 'Mina District', city: 'Doha', country: 'Qatar', cat: Cat.attraction, img: 'Doha', rating: 4.6, reviews: 2600, blurb: 'A colourful old port district.', tags: ['Colourful', 'Port', 'Cafés']),
  Place(id: 'al_mourjan_doha', name: 'Al Mourjan', city: 'Doha', country: 'Qatar', cat: Cat.restaurant, img: 'Lebanese_cuisine', rating: 4.5, reviews: 2400, blurb: 'Lebanese seafood on the Corniche.', price: '\$\$\$', halal: true, tags: ['Lebanese', 'Corniche', 'Seafood']),
  Place(id: 'jabrin_castle_bahla', name: 'Jabrin Castle', city: 'Bahla', country: 'Oman', cat: Cat.historical, img: 'Sultan_Qaboos_Grand_Mosque', rating: 4.7, reviews: 1900, blurb: 'A castle with painted ceilings.', price: '\$', tags: ['Castle', 'Painted ceilings', 'History']),
  Place(id: 'nizwa_souq_nizwa', name: 'Nizwa Souq', city: 'Nizwa', country: 'Oman', cat: Cat.historical, img: 'Nizwa', rating: 4.6, reviews: 4100, blurb: 'Friday\'s goat auction and silver souq.', tags: ['Souq', 'Goat market', 'Friday']),
  Place(id: 'jebel_shams_al_hamra', name: 'Jebel Shams', city: 'Al Hamra', country: 'Oman', cat: Cat.attraction, img: 'Jebel_Shams', rating: 4.8, reviews: 2300, blurb: 'Oman\'s highest mountain and the Balcony Walk.', tags: ['Grand Canyon of Arabia', 'Hiking', 'Views']),
  Place(id: 'ras_al_jinz_turtle_reserve_sur', name: 'Ras al Jinz Turtle Reserve', city: 'Sur', country: 'Oman', cat: Cat.gem, img: 'Sultan_Qaboos_Grand_Mosque', rating: 4.7, reviews: 2100, blurb: 'Watch green turtles nest on the beach at night.', price: '\$\$', tags: ['Turtles', 'Night', 'Family']),
  Place(id: 'musandam_fjords_khasab', name: 'Musandam Fjords', city: 'Khasab', country: 'Oman', cat: Cat.attraction, img: 'Musandam_Governorate', rating: 4.8, reviews: 2200, blurb: 'Dhow cruises through Arabian fjords with dolphins.', price: '\$\$', tags: ['Dhow cruise', 'Dolphins', 'Fjords']),
  Place(id: 'al_alam_palace_muscat', name: 'Al Alam Palace', city: 'Muscat', country: 'Oman', cat: Cat.attraction, img: 'Al_Alam_Palace', rating: 4.5, reviews: 3900, blurb: 'The Sultan\'s ceremonial palace with mushroom columns.', tags: ['Palace', 'Free', 'Photos']),
  Place(id: 'qurum_beach_muscat', name: 'Qurum Beach', city: 'Muscat', country: 'Oman', cat: Cat.attraction, img: 'Muscat', rating: 4.5, reviews: 2900, blurb: 'Muscat\'s long city beach.', tags: ['Beach', 'Family', 'Free']),
  Place(id: 'jordan_museum_amman', name: 'Jordan Museum', city: 'Amman', country: 'Jordan', cat: Cat.attraction, img: 'Jordan_Museum', rating: 4.6, reviews: 2700, blurb: 'The Dead Sea Scrolls and \'Ain Ghazal statues.', price: '\$', tags: ['Dead Sea Scrolls', 'Museum', 'History']),
  Place(id: 'king_abdullah_i_mosque_amman', name: 'King Abdullah I Mosque', city: 'Amman', country: 'Jordan', cat: Cat.historical, img: 'King_Abdullah_I_Mosque', rating: 4.6, reviews: 3100, blurb: 'A blue-domed mosque open to visitors.', tags: ['Blue dome', 'Mosque', 'Tours']),
  Place(id: 'ajloun_castle_ajloun', name: 'Ajloun Castle', city: 'Ajloun', country: 'Jordan', cat: Cat.historical, img: 'Ajloun_Castle', rating: 4.6, reviews: 3800, blurb: 'Saladin\'s general\'s castle in green hills.', price: '\$', tags: ['Ayyubid', 'Castle', 'Forests']),
  Place(id: 'mount_nebo_madaba', name: 'Mount Nebo', city: 'Madaba', country: 'Jordan', cat: Cat.historical, img: 'Mount_Nebo', rating: 4.6, reviews: 4900, blurb: 'Views over the Jordan Valley and Byzantine mosaics.', price: '\$', tags: ['Views', 'Mosaics', 'Holy Land']),
  Place(id: 'madaba_mosaic_map_madaba', name: 'Madaba Mosaic Map', city: 'Madaba', country: 'Jordan', cat: Cat.historical, img: 'Madaba_Map', rating: 4.5, reviews: 3100, blurb: 'The oldest map of the Holy Land, in mosaic.', price: '\$', tags: ['Mosaic map', 'Church', 'History']),
  Place(id: 'little_petra_petra', name: 'Little Petra', city: 'Petra', country: 'Jordan', cat: Cat.attraction, img: 'Siq_al-Barid', rating: 4.7, reviews: 2600, blurb: 'A quieter sister of Petra.', tags: ['Siq al-Barid', 'Free', 'Quiet']),
  Place(id: 'bahrain_bay_manama', name: 'Bahrain Bay', city: 'Manama', country: 'Bahrain', cat: Cat.attraction, img: 'Manama', rating: 4.5, reviews: 1800, blurb: 'A waterfront promenade with skyline views.', tags: ['Waterfront', 'Skyline', 'Walks']),
  Place(id: 'arad_fort_muharraq', name: 'Arad Fort', city: 'Muharraq', country: 'Bahrain', cat: Cat.historical, img: 'Arad_Fort', rating: 4.5, reviews: 1700, blurb: 'A 15th-century fort lit up at night.', price: '\$', tags: ['Fort', 'Sea', 'Night lights']),
  Place(id: 'pearling_path_muharraq', name: 'Pearling Path', city: 'Muharraq', country: 'Bahrain', cat: Cat.historical, img: 'Pearling,_Testimony_of_an_Island_Economy', rating: 4.6, reviews: 1300, blurb: 'A UNESCO trail through pearling merchants\' houses.', tags: ['UNESCO', 'Pearling', 'Heritage houses']),
  Place(id: 'al_areen_wildlife_park_sakhir', name: 'Al Areen Wildlife Park', city: 'Sakhir', country: 'Bahrain', cat: Cat.attraction, img: 'Al_Areen_Wildlife_Park', rating: 4.4, reviews: 2100, blurb: 'Arabian oryx and gazelles in a desert reserve.', price: '\$', tags: ['Family', 'Oryx', 'Safari']),
  Place(id: 'saffron_by_jena_muharraq', name: 'Saffron by Jena', city: 'Muharraq', country: 'Bahrain', cat: Cat.restaurant, img: 'Bahraini_cuisine', rating: 4.6, reviews: 1600, blurb: 'Bahraini breakfasts in a heritage house.', price: '\$', halal: true, tags: ['Halal', 'Bahraini breakfast', 'Heritage house']),
  Place(id: 'marina_crescent_kuwait_city', name: 'Marina Crescent', city: 'Kuwait City', country: 'Kuwait', cat: Cat.attraction, img: 'Kuwait_City', rating: 4.4, reviews: 2200, blurb: 'A seafront crescent of cafés.', tags: ['Waterfront', 'Cafés', 'Family']),
  Place(id: 'al_shaheed_park_kuwait_city', name: 'Al Shaheed Park', city: 'Kuwait City', country: 'Kuwait', cat: Cat.attraction, img: 'Kuwait_Towers', rating: 4.7, reviews: 3600, blurb: 'A green park with museums and gardens.', tags: ['Park', 'Free', 'Museums']),
  Place(id: 'kuwait_national_museum_kuwait_city', name: 'Kuwait National Museum', city: 'Kuwait City', country: 'Kuwait', cat: Cat.attraction, img: 'Kuwait_National_Museum', rating: 4.3, reviews: 1200, blurb: 'Kuwait\'s history and a planetarium.', tags: ['Museum', 'Planetarium', 'History']),
  Place(id: 'shawarma_shuwaikh_kuwait_city', name: 'Shawarma Shuwaikh', city: 'Kuwait City', country: 'Kuwait', cat: Cat.restaurant, img: 'Shawarma', rating: 4.4, reviews: 2600, blurb: 'A favourite late-night shawarma.', price: '\$', halal: true, tags: ['Halal', 'Shawarma', 'Local']),
  Place(id: 'vaadhoo_sea_of_stars_raa_atoll', name: 'Vaadhoo Sea of Stars', city: 'Raa Atoll', country: 'Maldives', cat: Cat.attraction, img: 'Maldives', rating: 4.6, reviews: 1600, blurb: 'Glowing plankton on the shore at night.', tags: ['Bioluminescence', 'Night', 'Beach']),
  Place(id: 'fulhadhoo_baa_atoll', name: 'Fulhadhoo', city: 'Baa Atoll', country: 'Maldives', cat: Cat.gem, img: 'Baa_Atoll', rating: 4.8, reviews: 900, blurb: 'A local island with an empty beach.', tags: ['Local island', 'Empty beaches', 'Snorkelling']),
  Place(id: 'conrad_maldives_rangali_alif_dhaal_atoll', name: 'Conrad Maldives Rangali', city: 'Alif Dhaal Atoll', country: 'Maldives', cat: Cat.stay, img: 'Maldives', rating: 4.8, reviews: 1900, blurb: 'Overwater villas and the underwater restaurant.', price: '\$\$\$\$', tags: ['Overwater', 'Undersea', 'Luxury']),
  Place(id: 'kurumba_maldives_male', name: 'Kurumba Maldives', city: 'Malé', country: 'Maldives', cat: Cat.stay, img: 'Malé', rating: 4.6, reviews: 1600, blurb: 'The first resort in the Maldives, close to Malé.', price: '\$\$\$', tags: ['Resort', 'Close to airport', 'Family']),
  Place(id: 'banana_reef_kaafu_atoll', name: 'Banana Reef', city: 'Kaafu Atoll', country: 'Maldives', cat: Cat.attraction, img: 'Maldives', rating: 4.6, reviews: 900, blurb: 'One of the first dive sites in the Maldives.', price: '\$\$', tags: ['Diving', 'Reef', 'Caves']),
  Place(id: 'ella_rock_ella', name: 'Ella Rock', city: 'Ella', country: 'Sri Lanka', cat: Cat.attraction, img: 'Ella,_Sri_Lanka', rating: 4.7, reviews: 3100, blurb: 'A morning hike above Ella.', tags: ['Hiking', 'Views', 'Tea country']),
  Place(id: 'kandy_lake_kandy', name: 'Kandy Lake', city: 'Kandy', country: 'Sri Lanka', cat: Cat.attraction, img: 'Kandy_Lake', rating: 4.5, reviews: 3800, blurb: 'A lake walk beside the Temple of the Tooth.', tags: ['Lake', 'Walks', 'Temple']),
  Place(id: 'nuwara_eliya_nuwara_eliya', name: 'Nuwara Eliya', city: 'Nuwara Eliya', country: 'Sri Lanka', cat: Cat.attraction, img: 'Nuwara_Eliya', rating: 4.6, reviews: 4100, blurb: 'Little England in the tea hills.', tags: ['Tea estates', 'Cool air', 'Colonial']),
  Place(id: 'sigiriya_pidurangala_sigiriya', name: 'Sigiriya Pidurangala', city: 'Sigiriya', country: 'Sri Lanka', cat: Cat.attraction, img: 'Sigiriya', rating: 4.8, reviews: 2900, blurb: 'The best view of Sigiriya from a neighbouring rock.', price: '\$', tags: ['Hiking', 'Sunrise', 'Lion Rock views']),
  Place(id: 'unawatuna_beach_galle', name: 'Unawatuna Beach', city: 'Galle', country: 'Sri Lanka', cat: Cat.attraction, img: 'Unawatuna', rating: 4.5, reviews: 3200, blurb: 'A sheltered bay near Galle.', tags: ['Beach', 'Snorkelling', 'Turtles']),
  Place(id: 'india_gate_delhi', name: 'India Gate', city: 'Delhi', country: 'India', cat: Cat.attraction, img: 'India_Gate', rating: 4.6, reviews: 11800, blurb: 'The war memorial lit up every evening.', tags: ['Memorial', 'Free', 'Evening']),
  Place(id: 'lotus_temple_delhi', name: 'Lotus Temple', city: 'Delhi', country: 'India', cat: Cat.historical, img: 'Lotus_Temple', rating: 4.6, reviews: 9100, blurb: 'A lotus-shaped house of worship.', tags: ['Architecture', 'Free', 'Peaceful']),
  Place(id: 'akshardham_delhi', name: 'Akshardham', city: 'Delhi', country: 'India', cat: Cat.historical, img: 'Akshardham_(Delhi)', rating: 4.7, reviews: 10200, blurb: 'A vast carved temple with a water show.', tags: ['Temple', 'Carvings', 'Water show']),
  Place(id: 'agra_fort_agra', name: 'Agra Fort', city: 'Agra', country: 'India', cat: Cat.historical, img: 'Agra_Fort', rating: 4.7, reviews: 8100, blurb: 'Red sandstone fort with Taj Mahal views.', price: '\$', tags: ['Mughal fort', 'UNESCO', 'Taj views']),
  Place(id: 'itimad_ud_daulah_agra', name: 'Itimad-ud-Daulah', city: 'Agra', country: 'India', cat: Cat.historical, img: 'Tomb_of_I\'timād-ud-Daulah', rating: 4.6, reviews: 3800, blurb: 'The Baby Taj, with exquisite stone inlay.', price: '\$', tags: ['Baby Taj', 'Inlay', 'Mughal']),
  Place(id: 'jal_mahal_jaipur', name: 'Jal Mahal', city: 'Jaipur', country: 'India', cat: Cat.attraction, img: 'Jal_Mahal', rating: 4.4, reviews: 5100, blurb: 'A palace floating in Man Sagar Lake.', tags: ['Water palace', 'Lake', 'Free']),
  Place(id: 'jantar_mantar_jaipur', name: 'Jantar Mantar', city: 'Jaipur', country: 'India', cat: Cat.historical, img: 'Jantar_Mantar,_Jaipur', rating: 4.6, reviews: 6200, blurb: 'Giant 18th-century astronomical instruments.', price: '\$', tags: ['Astronomy', 'UNESCO', 'Instruments']),
  Place(id: 'marine_drive_mumbai', name: 'Marine Drive', city: 'Mumbai', country: 'India', cat: Cat.attraction, img: 'Marine_Drive,_Mumbai', rating: 4.6, reviews: 12100, blurb: 'The curving seafront called the Queen\'s Necklace.', tags: ['Seafront', 'Sunset', 'Queen\'s Necklace']),
  Place(id: 'haji_ali_dargah_mumbai', name: 'Haji Ali Dargah', city: 'Mumbai', country: 'India', cat: Cat.historical, img: 'Haji_Ali_Dargah', rating: 4.7, reviews: 8800, blurb: 'A mosque and shrine reached by a causeway at low tide.', tags: ['Shrine', 'Sea causeway', 'Mosque']),
  Place(id: 'goa_palolem_beach_goa', name: 'Goa Palolem Beach', city: 'Goa', country: 'India', cat: Cat.attraction, img: 'Palolem', rating: 4.5, reviews: 5100, blurb: 'A crescent beach in South Goa.', tags: ['Beach', 'Kayaking', 'Huts']),
  Place(id: 'mecca_masjid_hyderabad', name: 'Mecca Masjid', city: 'Hyderabad', country: 'India', cat: Cat.historical, img: 'Mecca_Masjid,_Hyderabad', rating: 4.6, reviews: 3800, blurb: 'One of India\'s largest mosques.', tags: ['Mosque', 'Charminar', 'Historic']),
  Place(id: 'golconda_fort_hyderabad', name: 'Golconda Fort', city: 'Hyderabad', country: 'India', cat: Cat.historical, img: 'Golconda', rating: 4.6, reviews: 7100, blurb: 'A hilltop fort famous for its acoustics.', price: '\$', tags: ['Fort', 'Acoustics', 'Views']),
  Place(id: 'bulguksa_gyeongju', name: 'Bulguksa', city: 'Gyeongju', country: 'South Korea', cat: Cat.historical, img: 'Bulguksa', rating: 4.7, reviews: 3100, blurb: 'A Silla-era temple in the ancient capital.', price: '\$', tags: ['Temple', 'UNESCO', 'Silla']),
  Place(id: 'lotte_world_seoul', name: 'Lotte World', city: 'Seoul', country: 'South Korea', cat: Cat.attraction, img: 'Lotte_World', rating: 4.6, reviews: 9800, blurb: 'The world\'s largest indoor theme park.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Indoor']),
  Place(id: 'starfield_library_seoul', name: 'Starfield Library', city: 'Seoul', country: 'South Korea', cat: Cat.attraction, img: 'COEX_Mall', rating: 4.5, reviews: 5100, blurb: 'A giant two-storey wall of books in COEX mall.', tags: ['Library', 'Free', 'Instagram']),
  Place(id: 'nami_island_chuncheon', name: 'Nami Island', city: 'Chuncheon', country: 'South Korea', cat: Cat.attraction, img: 'Namiseom', rating: 4.6, reviews: 7300, blurb: 'Tree-lined paths and autumn colour.', price: '\$', tags: ['Island', 'Autumn', 'Tree-lined paths']),
  Place(id: 'ihwa_mural_village_seoul', name: 'Ihwa Mural Village', city: 'Seoul', country: 'South Korea', cat: Cat.gem, img: 'Gyeongbokgung', rating: 4.3, reviews: 2900, blurb: 'A hillside village of murals.', tags: ['Murals', 'Hillside', 'Views']),
  Place(id: 'manjanggul_cave_jeju', name: 'Manjanggul Cave', city: 'Jeju', country: 'South Korea', cat: Cat.attraction, img: 'Manjanggul', rating: 4.6, reviews: 3900, blurb: 'One of the world\'s longest lava tubes.', price: '\$', tags: ['Lava tube', 'UNESCO', 'Caves']),
  Place(id: 'haedong_yonggungsa_busan', name: 'Haedong Yonggungsa', city: 'Busan', country: 'South Korea', cat: Cat.attraction, img: 'Haedong_Yonggungsa', rating: 4.6, reviews: 5300, blurb: 'A temple on the rocks by the sea.', tags: ['Seaside temple', 'Sunrise', 'Rocks']),
  Place(id: 'kervan_halal_turkish_seoul', name: 'Kervan Halal Turkish', city: 'Seoul', country: 'South Korea', cat: Cat.restaurant, img: 'Kebab', rating: 4.5, reviews: 1300, blurb: 'Turkish kebabs in Itaewon.', price: '\$\$', halal: true, tags: ['Halal', 'Turkish', 'Itaewon']),
  Place(id: 'shanghai_disneyland_shanghai', name: 'Shanghai Disneyland', city: 'Shanghai', country: 'China', cat: Cat.attraction, img: 'Shanghai_Disneyland_Park', rating: 4.6, reviews: 9100, blurb: 'Disney\'s largest castle.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Castle']),
  Place(id: 'yu_garden_shanghai', name: 'Yu Garden', city: 'Shanghai', country: 'China', cat: Cat.gem, img: 'Yu_Garden', rating: 4.5, reviews: 8100, blurb: 'A Ming-dynasty garden in the old city.', price: '\$', tags: ['Classical garden', 'Ming', 'Bazaar']),
  Place(id: 'shanghai_tower_shanghai', name: 'Shanghai Tower', city: 'Shanghai', country: 'China', cat: Cat.attraction, img: 'Shanghai_Tower', rating: 4.7, reviews: 6800, blurb: 'China\'s tallest building.', price: '\$\$', tags: ['Skyscraper', 'Views', 'Fast lifts']),
  Place(id: 'potala_palace_lhasa', name: 'Potala Palace', city: 'Lhasa', country: 'China', cat: Cat.historical, img: 'Potala_Palace', rating: 4.9, reviews: 3300, blurb: 'The former palace of the Dalai Lamas.', price: '\$\$', tags: ['Palace', 'Tibet', 'UNESCO']),
  Place(id: 'giant_panda_base_chengdu', name: 'Giant Panda Base', city: 'Chengdu', country: 'China', cat: Cat.attraction, img: 'Chengdu_Research_Base_of_Giant_Panda_Breeding', rating: 4.8, reviews: 7900, blurb: 'Watch pandas at breakfast time.', price: '\$', tags: ['Pandas', 'Family', 'Morning']),
  Place(id: 'victoria_peak_hong_kong', name: 'Victoria Peak', city: 'Hong Kong', country: 'China', cat: Cat.attraction, img: 'Victoria_Peak', rating: 4.7, reviews: 12900, blurb: 'Take the Peak Tram to the classic skyline view.', price: '\$', tags: ['Views', 'Peak Tram', 'Skyline']),
  Place(id: 'star_ferry_hong_kong', name: 'Star Ferry', city: 'Hong Kong', country: 'China', cat: Cat.attraction, img: 'Star_Ferry', rating: 4.7, reviews: 9100, blurb: 'The classic harbour crossing since 1888.', price: '\$', tags: ['Ferry', 'Harbour', 'Classic']),
  Place(id: 'tian_tan_buddha_hong_kong', name: 'Tian Tan Buddha', city: 'Hong Kong', country: 'China', cat: Cat.attraction, img: 'Tian_Tan_Buddha', rating: 4.7, reviews: 8300, blurb: 'A giant bronze Buddha reached by cable car.', tags: ['Big Buddha', 'Cable car', 'Lantau']),
  Place(id: 'ma_zi_lu_beef_noodles_lanzhou', name: 'Ma Zi Lu Beef Noodles', city: 'Lanzhou', country: 'China', cat: Cat.restaurant, img: 'Lanzhou_beef_noodle_soup', rating: 4.6, reviews: 2100, blurb: 'Hand-pulled beef noodles in their home city.', price: '\$', halal: true, tags: ['Halal', 'Lanzhou noodles', 'Hui']),
  Place(id: 'islamic_centre_canteen_hong_kong', name: 'Islamic Centre Canteen', city: 'Hong Kong', country: 'China', cat: Cat.restaurant, img: 'Dim_sum', rating: 4.3, reviews: 1700, blurb: 'Halal dim sum in the Masjid Ammar building.', price: '\$', halal: true, tags: ['Halal', 'Dim sum', 'Wan Chai']),
  Place(id: 'ark_of_bukhara_bukhara', name: 'Ark of Bukhara', city: 'Bukhara', country: 'Uzbekistan', cat: Cat.historical, img: 'Ark_of_Bukhara', rating: 4.6, reviews: 2100, blurb: 'The fortress of the emirs of Bukhara.', price: '\$', tags: ['Fortress', 'Emirs', 'History']),
  Place(id: 'po_i_kalyan_bukhara', name: 'Po-i-Kalyan', city: 'Bukhara', country: 'Uzbekistan', cat: Cat.historical, img: 'Po-i-Kalyan', rating: 4.9, reviews: 2900, blurb: 'The great minaret, mosque and madrasa ensemble.', tags: ['Minaret', 'Mosque', 'Madrasa']),
  Place(id: 'gur_e_amir_samarkand', name: 'Gur-e-Amir', city: 'Samarkand', country: 'Uzbekistan', cat: Cat.historical, img: 'Gur-e-Amir', rating: 4.8, reviews: 2700, blurb: 'Timur\'s mausoleum with a ribbed blue dome.', price: '\$', tags: ['Timur\'s tomb', 'Blue dome', 'Gold']),
  Place(id: 'ulugh_beg_observatory_samarkand', name: 'Ulugh Beg Observatory', city: 'Samarkand', country: 'Uzbekistan', cat: Cat.historical, img: 'Ulugh_Beg_Observatory', rating: 4.5, reviews: 1300, blurb: 'A 15th-century observatory.', price: '\$', tags: ['Astronomy', 'Timurid', 'Museum']),
  Place(id: 'tashkent_metro_tashkent', name: 'Tashkent Metro', city: 'Tashkent', country: 'Uzbekistan', cat: Cat.attraction, img: 'Tashkent_Metro', rating: 4.7, reviews: 2400, blurb: 'Palatial metro stations with chandeliers.', price: '\$', tags: ['Metro', 'Art', 'Chandeliers']),
  Place(id: 'kalta_minor_khiva', name: 'Kalta Minor', city: 'Khiva', country: 'Uzbekistan', cat: Cat.historical, img: 'Khiva', rating: 4.7, reviews: 1200, blurb: 'An unfinished turquoise minaret.', tags: ['Minaret', 'Turquoise', 'Unfinished']),
  Place(id: 'gabala_gabala', name: 'Gabala', city: 'Gabala', country: 'Azerbaijan', cat: Cat.attraction, img: 'Icheri_Sheher', rating: 4.6, reviews: 1800, blurb: 'Mountain resorts and cable cars.', tags: ['Mountains', 'Cable car', 'Forests']),
  Place(id: 'shirvanshahs_palace_baku', name: 'Shirvanshahs\' Palace', city: 'Baku', country: 'Azerbaijan', cat: Cat.historical, img: 'Palace_of_the_Shirvanshahs', rating: 4.7, reviews: 3600, blurb: 'The 15th-century palace of the Shirvanshahs.', price: '\$', tags: ['Palace', 'UNESCO', 'Old City']),
  Place(id: 'maiden_tower_baku', name: 'Maiden Tower', city: 'Baku', country: 'Azerbaijan', cat: Cat.historical, img: 'Maiden_Tower_(Baku)', rating: 4.6, reviews: 4900, blurb: 'Baku\'s mysterious tower.', price: '\$', tags: ['Tower', 'UNESCO', 'Views']),
  Place(id: 'ateshgah_fire_temple_baku', name: 'Ateshgah Fire Temple', city: 'Baku', country: 'Azerbaijan', cat: Cat.attraction, img: 'Ateshgah_of_Baku', rating: 4.4, reviews: 2400, blurb: 'A fire temple built on natural gas vents.', price: '\$', tags: ['Fire temple', 'History', 'Museum']),
  Place(id: 'nergiz_baku', name: 'Nergiz', city: 'Baku', country: 'Azerbaijan', cat: Cat.restaurant, img: 'Plov', rating: 4.5, reviews: 1700, blurb: 'Plov, kebabs and dolma near Fountain Square.', price: '\$\$', halal: true, tags: ['Halal', 'Azerbaijani', 'Old City']),
  Place(id: 'tbilisi_cable_car_tbilisi', name: 'Tbilisi Cable Car', city: 'Tbilisi', country: 'Georgia', cat: Cat.attraction, img: 'Tbilisi', rating: 4.6, reviews: 3900, blurb: 'A cable car up to Narikala Fortress.', price: '\$', tags: ['Cable car', 'Views', 'Narikala']),
  Place(id: 'mtskheta_mtskheta', name: 'Mtskheta', city: 'Mtskheta', country: 'Georgia', cat: Cat.historical, img: 'Mtskheta', rating: 4.8, reviews: 3600, blurb: 'Georgia\'s ancient capital.', tags: ['UNESCO', 'Cathedral', 'Old capital']),
  Place(id: 'gudauri_gudauri', name: 'Gudauri', city: 'Gudauri', country: 'Georgia', cat: Cat.attraction, img: 'Gudauri', rating: 4.7, reviews: 2700, blurb: 'Paragliding over the Caucasus.', tags: ['Mountains', 'Paragliding', 'Skiing']),
  Place(id: 'batumi_botanical_garden_batumi', name: 'Batumi Botanical Garden', city: 'Batumi', country: 'Georgia', cat: Cat.attraction, img: 'Batumi_Botanical_Garden', rating: 4.6, reviews: 2900, blurb: 'Subtropical gardens above the Black Sea.', price: '\$', tags: ['Gardens', 'Sea views', 'Family']),
  Place(id: 'vardzia_aspindza', name: 'Vardzia', city: 'Aspindza', country: 'Georgia', cat: Cat.gem, img: 'Vardzia', rating: 4.8, reviews: 2100, blurb: 'A 12th-century cave city in a cliff.', price: '\$', tags: ['Cave monastery', 'Cliffs', 'History']),
  Place(id: 'juta_valley_kazbegi', name: 'Juta Valley', city: 'Kazbegi', country: 'Georgia', cat: Cat.attraction, img: 'Tbilisi', rating: 4.8, reviews: 1600, blurb: 'A hike to the Chaukhi massif.', tags: ['Hiking', 'Mountains', 'Lakes']),
  Place(id: 'blagaj_tekke_mostar', name: 'Blagaj Tekke', city: 'Mostar', country: 'Bosnia and Herzegovina', cat: Cat.attraction, img: 'Blagaj_Tekke', rating: 4.8, reviews: 3900, blurb: 'A Sufi house at the source of the Buna river.', price: '\$', tags: ['Sufi house', 'Spring', 'Cliff']),
  Place(id: 'trebevic_cable_car_sarajevo', name: 'Trebević Cable Car', city: 'Sarajevo', country: 'Bosnia and Herzegovina', cat: Cat.attraction, img: 'Trebević', rating: 4.6, reviews: 1900, blurb: 'A cable car to the abandoned Olympic bobsled track.', price: '\$', tags: ['Cable car', 'Views', 'Bobsled track']),
  Place(id: 'sarajevo_city_hall_sarajevo', name: 'Sarajevo City Hall', city: 'Sarajevo', country: 'Bosnia and Herzegovina', cat: Cat.historical, img: 'Sarajevo_City_Hall', rating: 4.7, reviews: 2100, blurb: 'A Moorish-revival city hall.', price: '\$', tags: ['Moorish revival', 'Library', 'History']),
  Place(id: 'jajce_waterfall_jajce', name: 'Jajce Waterfall', city: 'Jajce', country: 'Bosnia and Herzegovina', cat: Cat.attraction, img: 'Jajce', rating: 4.7, reviews: 1700, blurb: 'A waterfall in the middle of a medieval town.', price: '\$', tags: ['Waterfall', 'Town', 'Medieval']),
  Place(id: 'kairouan_medina_kairouan', name: 'Kairouan Medina', city: 'Kairouan', country: 'Tunisia', cat: Cat.historical, img: 'Kairouan', rating: 4.6, reviews: 1100, blurb: 'A walled medina of carpets and makroud.', tags: ['Medina', 'UNESCO', 'Carpets']),
  Place(id: 'hammamet_medina_hammamet', name: 'Hammamet Medina', city: 'Hammamet', country: 'Tunisia', cat: Cat.attraction, img: 'Sidi_Bou_Said', rating: 4.5, reviews: 1900, blurb: 'A beach town with a little medina.', tags: ['Beach', 'Medina', 'Resorts']),
  Place(id: 'ribat_of_monastir_monastir', name: 'Ribat of Monastir', city: 'Monastir', country: 'Tunisia', cat: Cat.historical, img: 'Ribat_of_Monastir', rating: 4.6, reviews: 1500, blurb: 'An 8th-century fortress by the sea.', price: '\$', tags: ['Fortress', 'Sea', 'Film sets']),
  Place(id: 'chebika_oasis_tozeur', name: 'Chebika Oasis', city: 'Tozeur', country: 'Tunisia', cat: Cat.attraction, img: 'Sidi_Bou_Said', rating: 4.6, reviews: 1200, blurb: 'A mountain oasis with a palm-fringed waterfall.', tags: ['Mountain oasis', 'Waterfall', 'Desert']),
  Place(id: 'ketchaoua_mosque_algiers', name: 'Ketchaoua Mosque', city: 'Algiers', country: 'Algeria', cat: Cat.historical, img: 'Ketchaoua_Mosque', rating: 4.6, reviews: 1200, blurb: 'An Ottoman mosque at the foot of the Casbah.', tags: ['Mosque', 'Casbah', 'Ottoman']),
  Place(id: 'djamaa_el_djazair_algiers', name: 'Djamaa el Djazaïr', city: 'Algiers', country: 'Algeria', cat: Cat.historical, img: 'Djamaa_el_Djazaïr', rating: 4.8, reviews: 1600, blurb: 'Africa\'s largest mosque with the world\'s tallest minaret.', tags: ['Mosque', 'World\'s tallest minaret', 'Modern']),
  Place(id: 'constantine_bridges_constantine', name: 'Constantine Bridges', city: 'Constantine', country: 'Algeria', cat: Cat.attraction, img: 'Constantine,_Algeria', rating: 4.7, reviews: 900, blurb: 'Bridges over a deep gorge.', tags: ['Bridges', 'Gorge', 'City of bridges']),
  Place(id: 'nairobi_national_park_nairobi', name: 'Nairobi National Park', city: 'Nairobi', country: 'Kenya', cat: Cat.attraction, img: 'Nairobi_National_Park', rating: 4.6, reviews: 3900, blurb: 'Lions and rhinos with a city skyline behind.', price: '\$\$', tags: ['Safari', 'Skyline', 'Rhinos']),
  Place(id: 'lake_nakuru_nakuru', name: 'Lake Nakuru', city: 'Nakuru', country: 'Kenya', cat: Cat.attraction, img: 'Lake_Nakuru', rating: 4.7, reviews: 2600, blurb: 'Flamingos and rhinos on a soda lake.', price: '\$\$', tags: ['Flamingos', 'Rhinos', 'Safari']),
  Place(id: 'watamu_watamu', name: 'Watamu', city: 'Watamu', country: 'Kenya', cat: Cat.attraction, img: 'Watamu', rating: 4.6, reviews: 1500, blurb: 'A marine park beach with turtles.', tags: ['Beach', 'Marine park', 'Turtles']),
  Place(id: 'prison_island_zanzibar', name: 'Prison Island', city: 'Zanzibar', country: 'Tanzania', cat: Cat.attraction, img: 'Changuu_Island', rating: 4.4, reviews: 2700, blurb: 'Giant tortoises on an island off Stone Town.', price: '\$', tags: ['Giant tortoises', 'Snorkelling', 'Boat']),
  Place(id: 'jozani_forest_zanzibar', name: 'Jozani Forest', city: 'Zanzibar', country: 'Tanzania', cat: Cat.attraction, img: 'Jozani_Chwaka_Bay_National_Park', rating: 4.5, reviews: 2300, blurb: 'Home of the rare red colobus monkey.', price: '\$', tags: ['Red colobus', 'Forest', 'Mangroves']),
  Place(id: 'tarangire_national_park_arusha', name: 'Tarangire National Park', city: 'Arusha', country: 'Tanzania', cat: Cat.attraction, img: 'Tarangire_National_Park', rating: 4.8, reviews: 1900, blurb: 'Huge elephant herds among baobabs.', price: '\$\$\$', tags: ['Elephants', 'Baobabs', 'Safari']),
  Place(id: 'kirstenbosch_garden_cape_town', name: 'Kirstenbosch Garden', city: 'Cape Town', country: 'South Africa', cat: Cat.attraction, img: 'Kirstenbosch_National_Botanical_Garden', rating: 4.8, reviews: 7900, blurb: 'A botanical garden on Table Mountain\'s slopes.', price: '\$', tags: ['Gardens', 'Treetop walkway', 'Family']),
  Place(id: 'chapman_s_peak_drive_cape_town', name: 'Chapman\'s Peak Drive', city: 'Cape Town', country: 'South Africa', cat: Cat.attraction, img: 'Chapman\'s_Peak', rating: 4.8, reviews: 3900, blurb: 'A cliff-hugging coastal drive.', price: '\$', tags: ['Road trip', 'Cliffs', 'Ocean']),
  Place(id: 'camps_bay_cape_town', name: 'Camps Bay', city: 'Cape Town', country: 'South Africa', cat: Cat.attraction, img: 'Camps_Bay', rating: 4.7, reviews: 5100, blurb: 'A white beach below the Twelve Apostles.', tags: ['Beach', 'Twelve Apostles', 'Sunset']),
  Place(id: 'ushaka_marine_world_durban', name: 'uShaka Marine World', city: 'Durban', country: 'South Africa', cat: Cat.attraction, img: 'UShaka_Marine_World', rating: 4.5, reviews: 5600, blurb: 'Africa\'s largest aquarium.', price: '\$\$', tags: ['Aquarium', 'Water park', 'Family']),
  Place(id: 'juma_masjid_durban_durban', name: 'Juma Masjid Durban', city: 'Durban', country: 'South Africa', cat: Cat.historical, img: 'Juma_Mosque,_Durban', rating: 4.6, reviews: 1100, blurb: 'One of the largest mosques in the Southern Hemisphere.', tags: ['Mosque', 'Grey Street', 'History']),
  Place(id: 'tram_28_lisbon', name: 'Tram 28', city: 'Lisbon', country: 'Portugal', cat: Cat.attraction, img: 'Belém_Tower', rating: 4.5, reviews: 7800, blurb: 'The yellow tram through Alfama.', price: '\$', tags: ['Tram', 'Alfama', 'Classic']),
  Place(id: 'sao_jorge_castle_lisbon', name: 'São Jorge Castle', city: 'Lisbon', country: 'Portugal', cat: Cat.historical, img: 'São_Jorge_Castle', rating: 4.6, reviews: 9700, blurb: 'A Moorish castle above Lisbon.', price: '\$', tags: ['Castle', 'Views', 'Moorish']),
  Place(id: 'oceanario_de_lisboa_lisbon', name: 'Oceanário de Lisboa', city: 'Lisbon', country: 'Portugal', cat: Cat.attraction, img: 'Lisbon_Oceanarium', rating: 4.7, reviews: 8800, blurb: 'One of Europe\'s best aquariums.', price: '\$\$', tags: ['Aquarium', 'Family', 'Sunfish']),
  Place(id: 'dom_luis_i_bridge_porto', name: 'Dom Luís I Bridge', city: 'Porto', country: 'Portugal', cat: Cat.attraction, img: 'Dom_Luís_I_Bridge', rating: 4.8, reviews: 9100, blurb: 'A double-deck iron bridge over the Douro.', tags: ['Bridge', 'Views', 'Free']),
  Place(id: 'ponta_da_piedade_algarve', name: 'Ponta da Piedade', city: 'Algarve', country: 'Portugal', cat: Cat.attraction, img: 'Ponta_da_Piedade', rating: 4.8, reviews: 5900, blurb: 'Golden sea cliffs and grottoes.', tags: ['Cliffs', 'Grottoes', 'Kayak']),
  Place(id: 'marienbrucke_fussen', name: 'Marienbrücke', city: 'Füssen', country: 'Germany', cat: Cat.attraction, img: 'Neuschwanstein_Castle', rating: 4.7, reviews: 4100, blurb: 'The classic view of Neuschwanstein.', tags: ['Bridge', 'Castle view', 'Alps']),
  Place(id: 'europa_park_rust', name: 'Europa-Park', city: 'Rust', country: 'Germany', cat: Cat.attraction, img: 'Europa-Park', rating: 4.8, reviews: 9800, blurb: 'Germany\'s biggest theme park.', price: '\$\$\$', tags: ['Theme park', 'Family', 'Roller coasters']),
  Place(id: 'zugspitze_garmisch', name: 'Zugspitze', city: 'Garmisch', country: 'Germany', cat: Cat.attraction, img: 'Zugspitze', rating: 4.8, reviews: 5100, blurb: 'Germany\'s highest peak.', price: '\$\$\$', tags: ['Highest peak', 'Cable car', 'Alps']),
  Place(id: 'miniatur_wunderland_hamburg', name: 'Miniatur Wunderland', city: 'Hamburg', country: 'Germany', cat: Cat.attraction, img: 'Miniatur_Wunderland', rating: 4.9, reviews: 10200, blurb: 'The world\'s largest model railway.', price: '\$\$', tags: ['Model railway', 'Family', 'Book ahead']),
  Place(id: 'lake_konigssee_berchtesgaden', name: 'Lake Königssee', city: 'Berchtesgaden', country: 'Germany', cat: Cat.attraction, img: 'Königssee', rating: 4.8, reviews: 3900, blurb: 'An emerald alpine lake.', price: '\$\$', tags: ['Lake', 'Boat', 'Alps']),
  Place(id: 'prater_vienna', name: 'Prater', city: 'Vienna', country: 'Austria', cat: Cat.attraction, img: 'Prater', rating: 4.5, reviews: 7100, blurb: 'Vienna\'s amusement park and giant wheel.', tags: ['Giant Ferris wheel', 'Park', 'Family']),
  Place(id: 'hallstatt_skywalk_hallstatt', name: 'Hallstatt Skywalk', city: 'Hallstatt', country: 'Austria', cat: Cat.attraction, img: 'Hallstatt', rating: 4.7, reviews: 3100, blurb: 'A viewing platform high above Hallstatt.', price: '\$\$', tags: ['Views', 'Salt mine', 'Lake']),
  Place(id: 'innsbruck_nordkette_innsbruck', name: 'Innsbruck Nordkette', city: 'Innsbruck', country: 'Austria', cat: Cat.attraction, img: 'Nordkette', rating: 4.8, reviews: 2900, blurb: 'From the city centre to the Alps in 20 minutes.', price: '\$\$', tags: ['Cable car', 'Alps', 'Views']),
  Place(id: 'efteling_kaatsheuvel', name: 'Efteling', city: 'Kaatsheuvel', country: 'Netherlands', cat: Cat.attraction, img: 'Efteling', rating: 4.7, reviews: 7200, blurb: 'A fairytale theme park.', price: '\$\$\$', tags: ['Theme park', 'Fairytales', 'Family']),
  Place(id: 'rotterdam_markthal_rotterdam', name: 'Rotterdam Markthal', city: 'Rotterdam', country: 'Netherlands', cat: Cat.attraction, img: 'Rijksmuseum', rating: 4.5, reviews: 6100, blurb: 'A market hall under a giant painted arch.', tags: ['Market', 'Architecture', 'Food']),
  Place(id: 'mount_pilatus_lucerne', name: 'Mount Pilatus', city: 'Lucerne', country: 'Switzerland', cat: Cat.attraction, img: 'Pilatus_(mountain)', rating: 4.8, reviews: 5800, blurb: 'The world\'s steepest cogwheel railway.', price: '\$\$\$', tags: ['Cog railway', 'Views', 'Alps']),
  Place(id: 'grindelwald_first_grindelwald', name: 'Grindelwald First', city: 'Grindelwald', country: 'Switzerland', cat: Cat.attraction, img: 'Grindelwald', rating: 4.8, reviews: 4100, blurb: 'A cliff walk and a hike to Bachalpsee.', price: '\$\$', tags: ['Cliff walk', 'Hiking', 'Bachalpsee']),
  Place(id: 'lake_geneva_promenade_geneva', name: 'Lake Geneva Promenade', city: 'Geneva', country: 'Switzerland', cat: Cat.attraction, img: 'Jet_d\'Eau', rating: 4.6, reviews: 5600, blurb: 'The lakefront promenade with the giant fountain.', tags: ['Jet d\'Eau', 'Lake', 'Free']),
  Place(id: 'rhone_glacier_valais', name: 'Rhône Glacier', city: 'Valais', country: 'Switzerland', cat: Cat.attraction, img: 'Rhône_Glacier', rating: 4.5, reviews: 1600, blurb: 'Walk inside an ice grotto.', price: '\$', tags: ['Ice grotto', 'Glacier', 'Road trip']),
  Place(id: 'petrin_lookout_tower_prague', name: 'Petřín Lookout Tower', city: 'Prague', country: 'Czechia', cat: Cat.attraction, img: 'Petřín_Lookout_Tower', rating: 4.5, reviews: 4100, blurb: 'A mini Eiffel Tower on Petřín Hill.', price: '\$', tags: ['Views', 'Tower', 'Park']),
  Place(id: 'gellert_hill_budapest', name: 'Gellért Hill', city: 'Budapest', country: 'Hungary', cat: Cat.attraction, img: 'Gellért_Hill', rating: 4.7, reviews: 5100, blurb: 'The best view of the Danube bridges.', tags: ['Views', 'Citadel', 'Free']),
  Place(id: 'geysir_golden_circle', name: 'Geysir', city: 'Golden Circle', country: 'Iceland', cat: Cat.attraction, img: 'Geysir', rating: 4.7, reviews: 7200, blurb: 'Strokkur erupts every few minutes.', tags: ['Geyser', 'Free', 'Golden Circle']),
  Place(id: 'gullfoss_golden_circle', name: 'Gullfoss', city: 'Golden Circle', country: 'Iceland', cat: Cat.attraction, img: 'Gullfoss', rating: 4.8, reviews: 7900, blurb: 'A two-tier waterfall into a canyon.', tags: ['Waterfall', 'Golden Circle', 'Rainbows']),
  Place(id: 'flyen_bergen', name: 'Fløyen', city: 'Bergen', country: 'Norway', cat: Cat.attraction, img: 'Fløyen', rating: 4.7, reviews: 5200, blurb: 'A funicular above Bergen.', price: '\$', tags: ['Funicular', 'Views', 'Hiking']),
  Place(id: 'zlatni_rat_brac', name: 'Zlatni Rat', city: 'Brač', country: 'Croatia', cat: Cat.attraction, img: 'Zlatni_Rat', rating: 4.7, reviews: 3100, blurb: 'A horn-shaped pebble beach.', tags: ['Beach', 'Windsurfing', 'Island']),
  Place(id: 'banff_gondola_banff', name: 'Banff Gondola', city: 'Banff', country: 'Canada', cat: Cat.attraction, img: 'Banff,_Alberta', rating: 4.7, reviews: 5900, blurb: 'Up Sulphur Mountain for Rockies views.', price: '\$\$', tags: ['Gondola', 'Views', 'Rockies']),
  Place(id: 'capilano_suspension_bridge_vancouver', name: 'Capilano Suspension Bridge', city: 'Vancouver', country: 'Canada', cat: Cat.attraction, img: 'Capilano_Suspension_Bridge', rating: 4.6, reviews: 8900, blurb: 'A swaying bridge over a canyon.', price: '\$\$', tags: ['Bridge', 'Rainforest', 'Family']),
  Place(id: 'montreal_old_port_montreal', name: 'Montreal Old Port', city: 'Montreal', country: 'Canada', cat: Cat.attraction, img: 'Old_Port_of_Montreal', rating: 4.6, reviews: 6100, blurb: 'Cobbled streets and the waterfront.', tags: ['Old Montreal', 'Waterfront', 'Family']),
  Place(id: 'toronto_islands_toronto', name: 'Toronto Islands', city: 'Toronto', country: 'Canada', cat: Cat.attraction, img: 'Toronto_Islands', rating: 4.7, reviews: 5400, blurb: 'Beaches and skyline views by ferry.', price: '\$', tags: ['Ferry', 'Beaches', 'Skyline']),
  Place(id: 'lake_louise_gondola_banff', name: 'Lake Louise Gondola', city: 'Banff', country: 'Canada', cat: Cat.attraction, img: 'Lake_Louise_Ski_Resort', rating: 4.7, reviews: 2900, blurb: 'Spot grizzlies from the gondola.', price: '\$\$', tags: ['Grizzlies', 'Views', 'Summer']),
  Place(id: 'xcaret_playa_del_carmen', name: 'Xcaret', city: 'Playa del Carmen', country: 'Mexico', cat: Cat.attraction, img: 'Xcaret_Park', rating: 4.7, reviews: 8100, blurb: 'An eco-park of underground rivers.', price: '\$\$\$', tags: ['Eco-park', 'Family', 'Underground rivers']),
  Place(id: 'isla_mujeres_cancun', name: 'Isla Mujeres', city: 'Cancún', country: 'Mexico', cat: Cat.attraction, img: 'Isla_Mujeres', rating: 4.6, reviews: 5300, blurb: 'A laid-back island a ferry ride from Cancún.', tags: ['Island', 'Beaches', 'Ferry']),
  Place(id: 'chapultepec_castle_mexico_city', name: 'Chapultepec Castle', city: 'Mexico City', country: 'Mexico', cat: Cat.attraction, img: 'Chapultepec_Castle', rating: 4.7, reviews: 7900, blurb: 'A hilltop castle in a vast park.', price: '\$', tags: ['Castle', 'Park', 'Views']),
  Place(id: 'ipanema_beach_rio_de_janeiro', name: 'Ipanema Beach', city: 'Rio de Janeiro', country: 'Brazil', cat: Cat.attraction, img: 'Ipanema', rating: 4.6, reviews: 9100, blurb: 'Sunsets behind the Two Brothers peaks.', tags: ['Beach', 'Sunset', 'Two Brothers']),
  Place(id: 'blue_mountains_sydney', name: 'Blue Mountains', city: 'Sydney', country: 'Australia', cat: Cat.attraction, img: 'Blue_Mountains_(New_South_Wales)', rating: 4.8, reviews: 7100, blurb: 'The Three Sisters and eucalyptus valleys.', tags: ['Three Sisters', 'Hiking', 'Lookouts']),
  Place(id: 'taronga_zoo_sydney', name: 'Taronga Zoo', city: 'Sydney', country: 'Australia', cat: Cat.attraction, img: 'Taronga_Zoo_Sydney', rating: 4.6, reviews: 9800, blurb: 'A zoo with harbour views.', price: '\$\$', tags: ['Family', 'Zoo', 'Harbour views']),
  Place(id: 'sydney_harbour_bridge_climb_sydney', name: 'Sydney Harbour Bridge Climb', city: 'Sydney', country: 'Australia', cat: Cat.attraction, img: 'Sydney_Harbour_Bridge', rating: 4.8, reviews: 6100, blurb: 'Climb the arch of the bridge.', price: '\$\$\$', tags: ['Bridge climb', 'Views', 'Adventure']),
  Place(id: 'phillip_island_penguin_parade_melbourne', name: 'Phillip Island Penguin Parade', city: 'Melbourne', country: 'Australia', cat: Cat.attraction, img: 'Phillip_Island', rating: 4.7, reviews: 5100, blurb: 'Little penguins return at sunset.', price: '\$\$', tags: ['Penguins', 'Family', 'Sunset']),
  Place(id: 'gold_coast_surfers_paradise_gold_coast', name: 'Gold Coast Surfers Paradise', city: 'Gold Coast', country: 'Australia', cat: Cat.attraction, img: 'Surfers_Paradise,_Queensland', rating: 4.5, reviews: 7900, blurb: 'Surf beaches and theme parks.', tags: ['Beach', 'Theme parks', 'Family']),
  Place(id: 'milford_track_fiordland', name: 'Milford Track', city: 'Fiordland', country: 'New Zealand', cat: Cat.attraction, img: 'Milford_Track', rating: 4.9, reviews: 1900, blurb: 'The finest walk in the world.', price: '\$\$\$', tags: ['Multi-day hike', 'Fiords', 'Waterfalls']),
  Place(id: 'queenstown_skyline_gondola_queenstown', name: 'Queenstown Skyline Gondola', city: 'Queenstown', country: 'New Zealand', cat: Cat.attraction, img: 'Skyline_Queenstown', rating: 4.7, reviews: 6100, blurb: 'A gondola and luge above the lake.', price: '\$\$', tags: ['Gondola', 'Luge', 'Views']),
  Place(id: 'rotorua_redwoods_rotorua', name: 'Rotorua Redwoods', city: 'Rotorua', country: 'New Zealand', cat: Cat.attraction, img: 'Milford_Sound', rating: 4.7, reviews: 3100, blurb: 'Giant redwoods and a canopy walk.', tags: ['Forest', 'Treewalk', 'Free']),
  Place(id: 'abel_tasman_coast_track_nelson', name: 'Abel Tasman Coast Track', city: 'Nelson', country: 'New Zealand', cat: Cat.attraction, img: 'Abel_Tasman_National_Park', rating: 4.8, reviews: 2600, blurb: 'Golden beaches and coastal trails.', tags: ['Hiking', 'Beaches', 'Kayaking']),
];

const worldCities = <City>[
  City('Nara', 'Japan', 'Tōdai-ji', 'Bowing deer, giant Buddhas and Japan\'s first capital, an easy day from Kyoto.'),
  City('Hakone', 'Japan', 'Lake_Ashi', 'Hot springs, ryokan and views of Mount Fuji across the lake.'),
  City('Kanazawa', 'Japan', 'Kenroku-en', 'Samurai lanes, geisha districts and one of Japan\'s great gardens.'),
  City('Naples', 'Italy', 'Naples', 'Pizza\'s birthplace: loud, generous and in the shadow of Vesuvius.'),
  City('Lake Como', 'Italy', 'Lake_Como', 'Villas, gardens and ferries between pastel lakeside towns.'),
  City('Matera', 'Italy', 'Sassi_di_Matera', 'An ancient cave city glowing gold at night.'),
  City('Vatican City', 'Vatican City', 'St._Peter\'s_Square', 'The smallest country on earth and home to Michelangelo\'s masterpieces.'),
  City('Seville', 'Spain', 'Seville_Cathedral', 'Orange trees, flamenco and Moorish palaces in the Andalusian sun.'),
  City('Córdoba', 'Spain', 'Mosque–Cathedral_of_Córdoba', 'The heart of Al-Andalus, with flower-filled patios.'),
  City('San Sebastián', 'Spain', 'San_Sebastián', 'A Basque beach city with more Michelin stars per person than almost anywhere.'),
  City('Lyon', 'France', 'Lyon', 'France\'s food capital, built where two rivers meet.'),
  City('Bursa', 'Turkey', 'Bursa', 'The first Ottoman capital, birthplace of İskender kebab.'),
  City('Alexandria', 'Egypt', 'Alexandria', 'Egypt\'s Mediterranean pearl of corniches and ancient history.'),
  City('Aswan', 'Egypt', 'Aswan', 'Feluccas, Nubian villages and the calmest stretch of the Nile.'),
  City('Essaouira', 'Morocco', 'Essaouira', 'Windswept ramparts, blue boats and grilled fish on the Atlantic.'),
  City('Santorini', 'Greece', 'Santorini', 'Whitewashed villages on the rim of a sunken volcano.'),
  City('Crete', 'Greece', 'Crete', 'Greece\'s biggest island: gorges, lagoons and Minoan palaces.'),
  City('Bath', 'United Kingdom', 'Bath,_Somerset', 'Roman baths and honey-coloured Georgian crescents.'),
  City('Chicago', 'United States', 'Chicago', 'Skyscrapers on the lake, deep-dish pizza and world-class architecture.'),
  City('Washington, D.C.', 'United States', 'Washington,_D.C.', 'Monuments, free museums and the National Mall.'),
  City('Honolulu', 'United States', 'Honolulu', 'Surf, volcanoes and Pacific sunsets on O\'ahu.'),
  City('Udaipur', 'India', 'Udaipur', 'The City of Lakes, with palaces floating on the water.'),
  City('Varanasi', 'India', 'Varanasi', 'India\'s spiritual heart on the banks of the Ganges.'),
  City('Mumbai', 'India', 'Mumbai', 'Bollywood, sea breezes and the best street food in India.'),
  City('Hyderabad', 'India', 'Hyderabad', 'The city of pearls, Charminar and the most famous biryani.'),
  City('Chiang Mai', 'Thailand', 'Chiang_Mai', 'Temples, night markets and mountain air in northern Thailand.'),
  City('Krabi', 'Thailand', 'Krabi_province', 'Limestone cliffs, islands and long-tail boats.'),
  City('Penang', 'Malaysia', 'George_Town,_Penang', 'Street art, heritage shophouses and Malaysia\'s food capital.'),
  City('Yogyakarta', 'Indonesia', 'Yogyakarta', 'Java\'s cultural capital, between Borobudur and Prambanan.'),
  City('Ho Chi Minh City', 'Vietnam', 'Ho_Chi_Minh_City', 'Motorbikes, rooftop views and the best street food in Vietnam.'),
  City('Hội An', 'Vietnam', 'Hội_An_Ancient_Town','Lantern-lit old town and tailor shops on the river.'),
  City('Xi\'an', 'China', 'Xi\'an', 'The start of the Silk Road, with terracotta warriors and Hui street food.'),
  City('Guilin', 'China', 'Guilin', 'Karst peaks and river cruises straight out of a painting.'),
  City('Busan', 'South Korea', 'Busan', 'Beaches, seafood markets and hillside villages by the sea.'),
  City('Jeju', 'South Korea', 'Jeju_Island', 'A volcanic island of waterfalls, tangerines and coastal trails.'),
  City('Lima', 'Peru', 'Lima', 'South America\'s food capital on cliffs above the Pacific.'),
  City('Melbourne', 'Australia', 'Melbourne', 'Laneways, coffee culture and street art.'),
  City('Quebec City', 'Canada', 'Quebec_City', 'A French-speaking walled city full of old-world charm.'),
  City('Banff', 'Canada', 'Banff,_Alberta', 'A mountain town surrounded by glacier lakes in the Rockies.'),
  City('Porto', 'Portugal', 'Porto', 'Riverside lanes, azulejo tiles and a bridge by Eiffel\'s partner.'),
  City('Split', 'Croatia', 'Split,_Croatia', 'A Roman palace that became a city on the Adriatic.'),
  City('Oslo', 'Norway', 'Oslo', 'Fjord-side capital of museums and modern architecture.'),
  City('Copenhagen', 'Denmark', 'Copenhagen', 'Bikes, design and the colourful harbour of Nyhavn.'),
  City('Helsinki', 'Finland', 'Helsinki', 'A seaside capital of saunas, design and island fortresses.'),
  City('Brussels', 'Belgium', 'Brussels', 'Waffles, comics and Europe\'s grandest square.'),
  City('Bruges', 'Belgium', 'Bruges', 'A medieval canal city frozen in time.'),
  City('Warsaw', 'Poland', 'Warsaw', 'A rebuilt old town and a lively modern capital.'),
  City('Bukhara', 'Uzbekistan', 'Bukhara', 'A Silk Road city of madrasas, domes and pools.'),
  City('Khiva', 'Uzbekistan', 'Khiva', 'A complete walled oasis city in the desert.'),
  City('Tashkent', 'Uzbekistan', 'Tashkent', 'Uzbekistan\'s capital of grand metros, bazaars and plov.'),
  City('Islamabad', 'Pakistan', 'Islamabad', 'A green capital at the foot of the Margalla Hills.'),
  City('Hunza', 'Pakistan', 'Hunza_Valley', 'Apricot orchards and Karakoram peaks along the Silk Road.'),
  City('Pokhara', 'Nepal', 'Pokhara', 'Lakeside town and gateway to the Annapurnas.'),
  City('Galle', 'Sri Lanka', 'Galle', 'A Dutch fort town on Sri Lanka\'s south coast.'),
  City('Paro', 'Bhutan', 'Paro_Taktsang', 'The valley of Tiger\'s Nest and Bhutan\'s only international airport.'),
  City('Luang Prabang', 'Laos', 'Luang_Prabang', 'Saffron-robed monks and golden temples on the Mekong.'),
  City('Taipei', 'Taiwan', 'Taipei', 'Night markets, temples and mountain hot springs.'),
  City('Manila', 'Philippines', 'Manila', 'A capital of Spanish walls, malls and bay sunsets.'),
  City('Salalah', 'Oman', 'Salalah', 'Monsoon-green mountains and frankincense trees in the south.'),
  City('Kazan', 'Russia', 'Kazan', 'Where Tatar and Russian cultures meet on the Volga.'),
  City('Amritsar', 'India', 'Golden_Temple', 'Home of the Golden Temple and generous Punjabi food.'),
  City('Cartagena', 'Colombia', 'Cartagena,_Colombia', 'A walled Caribbean city of colour and music.'),
  City('Santiago', 'Chile', 'Santiago', 'A capital framed by the snowy Andes.'),
  City('Havana', 'Cuba', 'Havana', 'Colonial plazas, classic cars and music on every corner.'),
  City('Kotor', 'Montenegro', 'Kotor', 'A medieval town tucked at the end of a dramatic bay.'),
  City('Valletta', 'Malta', 'Valletta', 'A tiny baroque capital surrounded by sea.'),
  City('Bled', 'Slovenia', 'Lake_Bled', 'An island church on an alpine lake.'),
  City('Shiraz', 'Iran', 'Shiraz', 'The city of poets, gardens and the Pink Mosque.'),
  City('Isfahan', 'Iran', 'Isfahan', 'Half the world: blue mosques and bridges.'),
  City('Windhoek', 'Namibia', 'Windhoek', 'Gateway to red dunes and desert safaris.'),
  City('Kigali', 'Rwanda', 'Kigali', 'A clean, green hill city and gateway to the gorillas.'),
  City('Dakar', 'Senegal', 'Dakar', 'Atlantic surf, music and the island of Gorée.'),
  City('Bogotá', 'Colombia', 'Bogotá', 'A high-altitude capital of gold, graffiti and coffee.'),
  City('Dearborn', 'United States', 'Islamic_Center_of_America', 'America\'s most Arab city, full of halal bakeries and Lebanese kitchens.'),
  City('Lucknow', 'India', 'Lucknow', 'The city of Nawabs, famous for kebabs and courtesy.'),
  City('Gaziantep', 'Turkey', 'Zeugma_Mosaic_Museum', 'Turkey\'s food capital: pistachio baklava, kebabs and mosaics.'),
  City('Konya', 'Turkey', 'Mevlana_Museum', 'The spiritual city of Rumi and the whirling dervishes.'),
  City('Trabzon', 'Turkey', 'Uzungöl', 'Green Black Sea mountains, monasteries and highland lakes.'),
  City('Tangier', 'Morocco', 'Tangier', 'Where Africa faces Europe across the Strait.'),
  City('Rabat', 'Morocco', 'Hassan_Tower', 'Morocco\'s calm capital of kasbahs and Atlantic breezes.'),
  City('Sharm El Sheikh', 'Egypt', 'Ras_Muhammad_National_Park', 'Red Sea reefs and resorts at the tip of Sinai.'),
  City('Srinagar', 'India', 'Dal_Lake', 'Houseboats, gardens and mosques in the Kashmir valley.'),
  City('Orlando', 'United States', 'Magic_Kingdom', 'Theme park capital of the world.'),
  City('Toledo', 'Spain', 'Toledo,_Spain', 'The city of three cultures above the Tagus.'),
  City('Amalfi Coast', 'Italy', 'Positano', 'Cliffside villages above a glittering sea.'),
  City('Mykonos', 'Greece', 'Mykonos', 'Windmills and whitewashed lanes in the Cyclades.'),
  City('Langkawi', 'Malaysia', 'Langkawi', 'Duty-free island of rainforest, beaches and sky bridges.'),
  City('Madinah', 'Saudi Arabia', 'Al-Masjid_an-Nabawi', 'The City of the Prophet ﷺ, home of Al-Masjid an-Nabawi.'),
  City('Makkah', 'Saudi Arabia', 'Masjid_al-Haram', 'The holiest city in Islam.'),
  City('Taif', 'Saudi Arabia', 'Taif', 'The city of roses, cool on the Sarawat mountains.'),
  City('Kuala Terengganu', 'Malaysia', 'Crystal_Mosque', 'East-coast gateway to islands and the Crystal Mosque.'),
  City('Karachi', 'Pakistan', 'Karachi', 'Pakistan\'s biggest city, with legendary street food.'),
  City('Kolkata', 'India', 'Kolkata', 'Colonial avenues, sweets and the famous biryani.'),
  City('Dubai', 'United Arab Emirates', 'Burj_Khalifa', 'Record-breaking towers, desert safaris and malls the size of towns.'),
  City('Al Ain', 'United Arab Emirates', 'Al_Ain_Oasis', 'The UAE\'s garden city of oases and Jebel Hafeet.'),
  City('Sharjah', 'United Arab Emirates', 'Sharjah_Museum_of_Islamic_Civilization', 'The UAE\'s capital of culture and museums.'),
  City('Tabuk', 'Saudi Arabia', 'Tabuk_Province', 'Gateway to Wadi Disah and the north-west\'s canyons.'),
  City('Dhahran', 'Saudi Arabia', 'King_Abdulaziz_Center_for_World_Culture', 'Home of Ithra on the Gulf coast.'),
  City('Batumi', 'Georgia', 'Batumi', 'Georgia\'s Black Sea resort city.'),
  City('Hurghada', 'Egypt', 'Giftun_Islands', 'Red Sea beaches and reefs.'),
  City('Marseille', 'France', 'Calanques_National_Park', 'A Mediterranean port of calanques and North African flavours.'),
  City('Tenerife', 'Spain', 'Teide_National_Park', 'Volcano, beaches and year-round spring.'),
  City('Agadir', 'Morocco', 'Agadir', '2 places to discover in Agadir, from landmarks to local favourites.'),
  City('Agra', 'India', 'Taj_Mahal', '4 places to discover in Agra, from landmarks to local favourites.'),
  City('Al-Ahsa', 'Saudi Arabia', 'Hofuf', '2 places to discover in Al-Ahsa, from landmarks to local favourites.'),
  City('Al-Jawf', 'Saudi Arabia', 'Dumat_al-Jandal', '2 places to discover in Al-Jawf, from landmarks to local favourites.'),
  City('Algarve', 'Portugal', 'Benagil', '2 places to discover in Algarve, from landmarks to local favourites.'),
  City('Alif Dhaal Atoll', 'Maldives', 'Maldives', '2 places to discover in Alif Dhaal Atoll, from landmarks to local favourites.'),
  City('Baa Atoll', 'Maldives', 'Manta_ray', '3 places to discover in Baa Atoll, from landmarks to local favourites.'),
  City('Bahla', 'Oman', 'Bahla_Fort', '2 places to discover in Bahla, from landmarks to local favourites.'),
  City('Cancún', 'Mexico', 'Tulum', '2 places to discover in Cancún, from landmarks to local favourites.'),
  City('Colombo', 'Sri Lanka', 'Colombo', '2 places to discover in Colombo, from landmarks to local favourites.'),
  City('Corfu', 'Greece', 'Old_Fortress,_Corfu', '2 places to discover in Corfu, from landmarks to local favourites.'),
  City('Dead Sea', 'Jordan', 'Dead_Sea', '2 places to discover in Dead Sea, from landmarks to local favourites.'),
  City('Dolomites', 'Italy', 'Tre_Cime_di_Lavaredo', '3 places to discover in Dolomites, from landmarks to local favourites.'),
  City('Durban', 'South Africa', 'UShaka_Marine_World', '2 places to discover in Durban, from landmarks to local favourites.'),
  City('East Java', 'Indonesia', 'Mount_Bromo', '2 places to discover in East Java, from landmarks to local favourites.'),
  City('Ella', 'Sri Lanka', 'Nine_Arches_Bridge', '2 places to discover in Ella, from landmarks to local favourites.'),
  City('Fethiye', 'Turkey', 'Ölüdeniz', '4 places to discover in Fethiye, from landmarks to local favourites.'),
  City('Fujiyoshida', 'Japan', 'Mount_Fuji', '2 places to discover in Fujiyoshida, from landmarks to local favourites.'),
  City('Füssen', 'Germany', 'Neuschwanstein_Castle', '2 places to discover in Füssen, from landmarks to local favourites.'),
  City('Geneva', 'Switzerland', 'Jet_d\'Eau', '2 places to discover in Geneva, from landmarks to local favourites.'),
  City('Golden Circle', 'Iceland', 'Gullfoss', '3 places to discover in Golden Circle, from landmarks to local favourites.'),
  City('Hallstatt', 'Austria', 'Hallstatt', '2 places to discover in Hallstatt, from landmarks to local favourites.'),
  City('Highlands', 'United Kingdom', 'Loch_Ness', '3 places to discover in Highlands, from landmarks to local favourites.'),
  City('Hong Kong', 'China', 'Victoria_Peak', '4 places to discover in Hong Kong, from landmarks to local favourites.'),
  City('Jakarta', 'Indonesia', 'National_Monument_(Indonesia)', '8 places to discover in Jakarta, from landmarks to local favourites.'),
  City('Jodhpur', 'India', 'Mehrangarh', '2 places to discover in Jodhpur, from landmarks to local favourites.'),
  City('Kairouan', 'Tunisia', 'Great_Mosque_of_Kairouan', '2 places to discover in Kairouan, from landmarks to local favourites.'),
  City('Kazbegi', 'Georgia', 'Gergeti_Trinity_Church', '3 places to discover in Kazbegi, from landmarks to local favourites.'),
  City('Kaş', 'Turkey', 'Kaputaş_Beach', '2 places to discover in Kaş, from landmarks to local favourites.'),
  City('Khobar', 'Saudi Arabia', 'Khobar', '2 places to discover in Khobar, from landmarks to local favourites.'),
  City('Kobe', 'Japan', 'Kobe_Port_Tower', '2 places to discover in Kobe, from landmarks to local favourites.'),
  City('Lake Garda', 'Italy', 'Gardaland', '3 places to discover in Lake Garda, from landmarks to local favourites.'),
  City('Liwa', 'United Arab Emirates', 'Liwa_Oasis', '2 places to discover in Liwa, from landmarks to local favourites.'),
  City('Loire Valley', 'France', 'Château_de_Chambord', '2 places to discover in Loire Valley, from landmarks to local favourites.'),
  City('Lombok', 'Indonesia', 'Gili_Islands', '4 places to discover in Lombok, from landmarks to local favourites.'),
  City('Lusail', 'Qatar', 'Lusail', '2 places to discover in Lusail, from landmarks to local favourites.'),
  City('Machu Picchu', 'Peru', 'Machu_Picchu', '2 places to discover in Machu Picchu, from landmarks to local favourites.'),
  City('Madaba', 'Jordan', 'Mount_Nebo', '2 places to discover in Madaba, from landmarks to local favourites.'),
  City('Meknes', 'Morocco', 'Volubilis', '2 places to discover in Meknes, from landmarks to local favourites.'),
  City('Miami', 'United States', 'Miami_Beach,_Florida', '2 places to discover in Miami, from landmarks to local favourites.'),
  City('Montreal', 'Canada', 'Schwartz\'s', '2 places to discover in Montreal, from landmarks to local favourites.'),
  City('Mostar', 'Bosnia and Herzegovina', 'Stari_Most', '2 places to discover in Mostar, from landmarks to local favourites.'),
  City('Muharraq', 'Bahrain', 'Arad_Fort', '3 places to discover in Muharraq, from landmarks to local favourites.'),
  City('Málaga', 'Spain', 'Caminito_del_Rey', '2 places to discover in Málaga, from landmarks to local favourites.'),
  City('Namib Desert', 'Namibia', 'Dune_45', '2 places to discover in Namib Desert, from landmarks to local favourites.'),
  City('Nikko', 'Japan', 'Nikkō_Tōshō-gū', '2 places to discover in Nikko, from landmarks to local favourites.'),
  City('Nizwa', 'Oman', 'Nizwa', '3 places to discover in Nizwa, from landmarks to local favourites.'),
  City('Normandy', 'France', 'Mont-Saint-Michel', '2 places to discover in Normandy, from landmarks to local favourites.'),
  City('Okinawa', 'Japan', 'Okinawa_Churaumi_Aquarium', '2 places to discover in Okinawa, from landmarks to local favourites.'),
  City('Pamukkale', 'Turkey', 'Pamukkale', '3 places to discover in Pamukkale, from landmarks to local favourites.'),
  City('Peloponnese', 'Greece', 'Mycenae', '2 places to discover in Peloponnese, from landmarks to local favourites.'),
  City('Phang Nga', 'Thailand', 'Phang_Nga_Bay', '2 places to discover in Phang Nga, from landmarks to local favourites.'),
  City('Provence', 'France', 'Verdon_Gorge', '4 places to discover in Provence, from landmarks to local favourites.'),
  City('Red Sea', 'Saudi Arabia', 'Red_Sea_Project', '2 places to discover in Red Sea, from landmarks to local favourites.'),
  City('Ronda', 'Spain', 'Puente_Nuevo', '2 places to discover in Ronda, from landmarks to local favourites.'),
  City('Rotorua', 'New Zealand', 'Whakarewarewa', '2 places to discover in Rotorua, from landmarks to local favourites.'),
  City('Sabah', 'Malaysia', 'Mount_Kinabalu', '3 places to discover in Sabah, from landmarks to local favourites.'),
  City('Saint Petersburg', 'Russia', 'Hermitage_Museum', '2 places to discover in Saint Petersburg, from landmarks to local favourites.'),
  City('Sakhir', 'Bahrain', 'Bahrain_International_Circuit', '3 places to discover in Sakhir, from landmarks to local favourites.'),
  City('Seattle', 'United States', 'Pike_Place_Market', '2 places to discover in Seattle, from landmarks to local favourites.'),
  City('Sicily', 'Italy', 'Taormina', '2 places to discover in Sicily, from landmarks to local favourites.'),
  City('Sigiriya', 'Sri Lanka', 'Sigiriya', '2 places to discover in Sigiriya, from landmarks to local favourites.'),
  City('Springdale', 'United States', 'Zion_National_Park', '2 places to discover in Springdale, from landmarks to local favourites.'),
  City('Sur', 'Oman', 'Wadi_Bani_Khalid', '2 places to discover in Sur, from landmarks to local favourites.'),
  City('Surat Thani', 'Thailand', 'Ko_Samui', '3 places to discover in Surat Thani, from landmarks to local favourites.'),
  City('Terengganu', 'Malaysia', 'Perhentian_Islands', '2 places to discover in Terengganu, from landmarks to local favourites.'),
  City('Toronto', 'Canada', 'CN_Tower', '4 places to discover in Toronto, from landmarks to local favourites.'),
  City('Vík', 'Iceland', 'Reynisfjara', '2 places to discover in Vík, from landmarks to local favourites.'),
  City('York', 'United Kingdom', 'York_Minster', '2 places to discover in York, from landmarks to local favourites.'),
  City('Zermatt', 'Switzerland', 'Matterhorn', '2 places to discover in Zermatt, from landmarks to local favourites.'),
  City('Şanlıurfa', 'Turkey', 'Göbekli_Tepe', '2 places to discover in Şanlıurfa, from landmarks to local favourites.'),
];
