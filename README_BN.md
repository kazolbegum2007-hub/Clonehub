# IG Vault — Step 1 + Manual Queue, v1.1.0 (ByteLoom Labs)

প্রতিটা Instagram account আলাদা profile-এ রাখার app। Meta account দিয়ে
Instagram বানানোর কাজটা আপনি নিজে হাতে করেন (Accounts Center খুলে দেওয়া হয়),
app শুধু profile গুছিয়ে রাখে আর কোনটা কোন ধাপে আছে সেটা মনে রাখে।

**App-এর নাম বদলাতে চাইলে:** `app/src/main/res/values/strings.xml`-এ
`app_name` বদলালেই হবে। Package: `com.byteloomlabs.igvault`

## যা যা আছে

- **Profile dashboard (বাংলা):** নাম, username, status, note, শেষ খোলার সময়,
  login আছে কিনা — এক নজরে। উপরে হিসাব: মোট profile / login আছে / সম্পন্ন।
- **আলাদা login:** প্রতিটা profile-এর WebView storage আলাদা
  (AndroidX WebKit multi-profile)। এক profile-এ এক account, আরেকটায় আরেকটা —
  logout না করেই বদলানো যায়।
- **Status ধাপ:** নতুন → Meta login হয়েছে → IG তৈরি হয়েছে → সম্পন্ন।
  List থেকেও বদলানো যায়, profile খুলেও বদলানো যায়।
- **Profile খুললে:** Accounts Center / IG Home / IG Login বাটন (menu-তে),
  Reload, Back, ছবি upload (profile photo) চলবে।
- **Deep Reset:** শুধু ওই profile-এর login/data মুছে IG Login খোলে।
  অন্য profile-এ হাত পড়ে না।
- **Add / Edit / Delete / Duplicate / Pin / Search** সব আছে।
- **Export/Import (JSON):** profile-এর নাম, username, note, status — শুধু এগুলো।
  অন্য ফোনে নেওয়া যাবে; login আবার করতে হবে।

- **Bulk profile import:** একবারে অনেক profile যোগ করা যায় — list paste করে
  অথবা .txt/.csv file থেকে। প্রতি লাইনে একটা profile, ফরম্যাট:
  `নাম | username | note` (Tab, comma বা `|` দিয়ে আলাদা করা যায়, শুধু নামও চলবে)।
  যোগ করার আগে preview দেখায়; duplicate (একই username, বা একই নাম+username)
  বাদ যায় আর হিসাব দেখায়। **Password/cookie import করা যাবে না** — ৩টার বেশি
  column থাকলে অতিরিক্তগুলো ফেলে দেওয়া হয়, সেভ হয় না।
- **কাজের queue:** মূল screen-এ **"পরের অসম্পন্ন profile খুলুন"** বাটন আর
  "সম্পন্ন X / মোট Y • বাকি Z" হিসাব। Queue-র ক্রম: অসম্পন্ন profile গুলো
  তৈরির ক্রমে (পুরোনো আগে); Pin করলে queue এগিয়ে যায় না।
  Profile খুলে menu-তে **"সম্পন্ন করে পরেরটা"** (সম্পন্ন ধরে পরেরটা খুলবে)
  আর **"এড়িয়ে পরেরটা (Skip)"** (status না বদলে পরেরটা; শেষটায় থাকলে
  ঘুরে প্রথম অসম্পন্নটায় যাবে)।
- **Report export (CSV):** নাম, username, status, login আছে/নেই, তৈরি তারিখ,
  শেষ খোলা, note — UTF-8 BOM সহ, যাতে বাংলা Excel/Sheets-এ ঠিক খোলে।
  **Report copy (text)** দিয়ে একই হিসাব clipboard-এ নিয়ে Sheet/Telegram-এ
  paste করা যায়।

## যা এই app করে না (ইচ্ছা করেই)

- Password সেভ করে না — কোথাও না।
- Cookie দেখায় না, copy করে না, পাঠায় না। শুধু "login আছে/নেই" এইটুকু দেখায়।
- নিজে থেকে account খোলে না, কোনো automation/captcha bypass নেই।
- Device fingerprint বদলায় না, server থেকে script আনে না।

## Queue দিয়ে কাজের ধারা

1. Menu → **Bulk profile import** দিয়ে list যোগ করুন (বা + দিয়ে একটা একটা)।
   উদাহরণ list:

   ```
   Rahim | rahim.ig | প্রথমটা
   Karim | @karim_01
   Jamal
   ```

2. মূল screen-এ **"পরের অসম্পন্ন profile খুলুন"** চাপুন।
3. Profile-এর ভেতরে নিজে Meta login করে Accounts Center থেকে IG তৈরি করুন।
   (App নিজে login বা account তৈরি করে না — ধাপগুলো আপনার হাতে।)
4. Username profile-এ লিখে রাখুন (list-এ Edit), তারপর menu থেকে
   **"সম্পন্ন করে পরেরটা"** — পরের অসম্পন্ন profile নিজে খুলে যাবে।
   কোনোটা এখন করতে না চাইলে **"এড়িয়ে পরেরটা (Skip)"**।
5. কাজ শেষে menu → **Report export (CSV)**। Google Sheet-এ নিতে:
   Sheet খুলে **File > Import** করে CSV file-টা বাছুন।
   সরাসরি Sheet connect এই version-এ নেই (Google OAuth লাগবে)।
   **সতর্কতা:** public link করা Sheet/file-এ কখনো password বা cookie রাখবেন না —
   link যার হাতে যাবে, account তার হাতে যাবে। এই app-এর report-এ
   password/cookie থাকেই না।

## GitHub-এ তুলে APK বানানো (ফোন থেকেই)

1. GitHub-এ নতুন একটা repo বানান (যেমন `igvault`)।
2. এই zip-এর **ভেতরের সব ফাইল** repo-র root-এ upload করুন
   (zip-টা নিজে না, ভেতরের ফাইলগুলো; `.github` folder-সহ)।
   ফোনের browser দিয়ে upload করলে folder ধরে ধরে করতে হতে পারে —
   `.github/workflows/build.yml` ফাইলটা যেন ঠিক জায়গায় থাকে, এটা সবচেয়ে জরুরি।
3. Repo-র **Actions** tab-এ যান → **Build IG Vault** → **Run workflow**।
   (main branch-এ push করলেও নিজে থেকে চলবে।)
4. Build শেষ হলে ওই run-এর নিচে **Artifacts** থেকে `igvault-debug-apk` download করুন,
   ভেতরে APK পাবেন।
5. APK install করুন (অজানা source থেকে install-এর অনুমতি চাইতে পারে)।

## প্রথম test checklist

1. App খুলুন — খালি list আর নির্দেশনা দেখা যাচ্ছে কিনা।
2. **+** দিয়ে ২টা profile বানান (নাম দিন, username/note ঐচ্ছিক)।
3. প্রথম profile খুলুন → Accounts Center / IG Login-এ নিজের একটা account login করুন।
4. Back দিয়ে list-এ ফিরুন — ওই profile-এ "Login আছে" দেখাচ্ছে কিনা।
5. দ্বিতীয় profile খুলুন — এখানে login চাইবে (প্রথমটার login এখানে আসবে না)।
   অন্য account login করুন।
6. আবার প্রথম profile খুলুন — প্রথম account-টাই login থাকার কথা।
   **এটাই মূল প্রমাণ যে profile আলাদা কাজ করছে।**
7. একটা profile-এ Deep Reset করুন → শুধু সেটার login মুছবে,
   অন্যটা খুলে দেখুন login ঠিক আছে কিনা।
8. Status বদলে দেখুন, Pin/Search/Duplicate চালিয়ে দেখুন।
9. Menu থেকে Export করুন, তারপর Import করে দেখুন list ফিরে আসে কিনা।
10. About খুলে দেখুন — "আলাদা login: চালু আছে" লেখা আছে কিনা।
11. Bulk import: উপরের উদাহরণ list paste করুন — preview-তে ৩টা দেখাচ্ছে কিনা,
    একই list আবার import করলে duplicate বাদ যাচ্ছে কিনা, ৪ column-এর লাইন
    দিলে অতিরিক্ত column বাদ দেওয়ার কথা বলছে কিনা।
12. Queue: "পরের অসম্পন্ন profile খুলুন" প্রথম অসম্পন্নটাই খুলছে কিনা,
    "সম্পন্ন করে পরেরটা" দিলে পরেরটা খোলে আর হিসাব বদলায় কিনা,
    Skip দিলে status না বদলে পরেরটা আসে কিনা, সব সম্পন্ন হলে
    বাটনে চাপ দিলে "সব profile সম্পন্ন" বলে কিনা।
13. Report export (CSV) করে Sheets/Excel-এ খুলে বাংলা ঠিক দেখাচ্ছে কিনা;
    Report copy করে কোথাও paste করে দেখুন।

## সৎ সীমাবদ্ধতা (NOT_DONE)

- **এখানে compile করে দেখা হয়নি** — এই পরিবেশে Java/Gradle নেই।
  GitHub Actions-এর build-ই প্রথম compile পরীক্ষা। Error এলে log-টা পাঠাবেন,
  ঠিক করে দেব।
- **আলাদা login ফোনের WebView-এর উপর নির্ভর করে।** পুরোনো WebView হলে app
  সতর্ক করে দেবে এবং সব profile একই login ভাগ করবে। Play Store থেকে
  Android System WebView / Chrome update দিলে সাধারণত ঠিক হয়ে যায়।
- **Deep Reset best-effort:** cookie, cache, history মোছা হয়; WebView-এর
  site storage (local storage জাতীয়) পুরোপুরি মোছার নিশ্চিত উপায় Android দেয় না,
  তাই কিছু site data থেকে যেতে পারে।
- **সরাসরি Google Sheet sync নেই** — CSV export করে File > Import করতে হয়।
  সরাসরি connect করতে Google OAuth লাগবে, পরে ভাবা যাবে।
- **License system নেই** — ওটা Step 2 (নিজের server + admin panel + Telegram bot)।
- **নাম আর icon চূড়ান্ত না** — "IG Vault" কাজের নাম, পরে বদলানো যাবে।
- এটা debug APK; বিক্রির জন্য পরে release signing লাগবে।
