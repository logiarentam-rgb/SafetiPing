# Google Maps API Key - Complete Setup Guide

## Step 1: Create/Access Google Cloud Project

### 1.1 Go to Google Cloud Console
- Open: https://console.cloud.google.com/
- Sign in with your Google account (create one if needed)

### 1.2 Create a New Project
- Click the **Project Dropdown** (top left, next to "Google Cloud")
- Click **NEW PROJECT**
- Enter project name: `SafetiDing` (or your choice)
- Click **CREATE**
- Wait for project to be created (may take 1-2 minutes)
- Select the new project from dropdown

---

## Step 2: Enable Google Maps APIs

### 2.1 Enable Maps SDK for Android
- Click the **Search** box at top (magnifying glass)
- Type: `Maps SDK for Android`
- Click on **Maps SDK for Android** in results
- Click the **ENABLE** button
- Wait for API to be enabled (should show "API enabled" in blue bar)

### 2.2 Enable Maps SDK for iOS
- In the Search box, type: `Maps SDK for iOS`
- Click on **Maps SDK for iOS** in results
- Click **ENABLE** button
- Wait for confirmation

### 2.3 (Optional) Enable Google Geocoding API
- Type in search: `Geocoding API`
- Click **Geocoding API**
- Click **ENABLE**
- (This is for address lookup - already included in bundle)

---

## Step 3: Create API Keys

### 3.1 Go to Credentials Page
- On left sidebar, click **Credentials**
- Or search for "Credentials" in the search box

### 3.2 Create Android API Key
- Click **+ CREATE CREDENTIALS** button (top left)
- Select **API Key**
- A popup shows your new key - **COPY IT** to notepad
- Click **Close** or **RESTRICT KEY** (see Step 4 below)

**Your Android API Key looks like:** `AIzaSyD...xxxxx...1234567890abcd`

### 3.3 Create iOS API Key
- Click **+ CREATE CREDENTIALS** again
- Select **API Key**
- A popup shows your new key - **COPY IT** to notepad
- Click **Close** or **RESTRICT KEY**

**Your iOS API Key looks like:** `AIzaSyD...yyyyy...abcd1234567890`

---

## Step 4: Restrict Your Keys (IMPORTANT for Security)

### 4.1 Restrict Android Key

**Option A: From the credential created**
- Find your Android key in the Credentials list
- Click on it to open details
- Under **Application restrictions**, select **Android apps**
- Click **Add an item**
- You need your Android **Package Name** and **SHA-1 fingerprint**

**Get Android Package Name & SHA-1:**
```bash
# Run this in your project root:
cd android
./gradlew signingReport
```

Output will show:
```
Variant: debug
Config: debug
Store: /path/to/.android/debug.keystore
Alias: androiddebugkey
MD5: XX:XX:XX:...
SHA1: AA:BB:CC:... (COPY THIS)
SHA-256: ...
```

**Copy the SHA1 value** (looks like: `AA:BB:CC:DD:EE:FF:...`)

In Google Cloud Console:
- **Package name:** `com.example.safetiping_app` (or check in `android/app/build.gradle`)
- **SHA-1 certificate fingerprint:** Paste the SHA1 from gradlew output
- Click **Done**
- **Save** the key

### 4.2 Restrict iOS Key

**Get iOS Bundle ID:**
- Open: `ios/Runner.xcodeproj` (or `ios/Runner/Info.plist`)
- Or search for `Bundle Identifier` in Xcode
- Default is usually: `com.example.safetiping-app` or `com.safetiping.app`

In Google Cloud Console:
- Find your iOS key in Credentials list
- Click to open it
- Under **Application restrictions**, select **iOS apps**
- Click **Add an item**
- **Bundle ID:** Enter your iOS bundle ID (e.g., `com.example.safetiping-app`)
- Click **Done**
- **Save** the key

---

## Step 5: Add Keys to Your Flutter App

### 5.1 Android Setup

**File:** `android/app/src/main/AndroidManifest.xml`

Find this line:
```xml
<uses-permission android:name="android.permission.WAKE_LOCK"/>
```

Add this AFTER the last `<uses-permission>` and BEFORE `<application>`:

```xml
    <application
        android:label="safetiping_app"
        android:name="${applicationName}"
        android:icon="@mipmap/ic_launcher">
        
        <!-- ADD THIS META-DATA -->
        <meta-data
            android:name="com.google.android.geo.API_KEY"
            android:value="YOUR_ANDROID_API_KEY_HERE" />
            
        <activity
            android:name=".MainActivity"
            ...
```

**Replace:** `YOUR_ANDROID_API_KEY_HERE` with your actual Android API key

Example:
```xml
<meta-data
    android:name="com.google.android.geo.API_KEY"
    android:value="AIzaSyD1234567890abcdefghijklmnopqrstuvwxyz" />
```

### 5.2 iOS Setup

**File:** `ios/Runner/Info.plist`

Find this section (should already exist):
```xml
<key>NSLocationAlwaysUsageDescription</key>
<string>SafetiDing needs your location...</string>
```

Add this AFTER that section, BEFORE the closing `</dict>`:

```xml
        <key>com.google.ios.maps.API_KEY</key>
        <string>YOUR_IOS_API_KEY_HERE</string>
```

**Replace:** `YOUR_IOS_API_KEY_HERE` with your actual iOS API key

Example:
```xml
        <key>com.google.ios.maps.API_KEY</key>
        <string>AIzaSyD9876543210zyxwvutsrqponmlkjihgfedcba</string>
```

Full example of `ios/Runner/Info.plist`:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <!-- ... other keys ... -->
    
    <key>NSLocationAlwaysUsageDescription</key>
    <string>SafetiDing needs your location...</string>
    
    <key>com.google.ios.maps.API_KEY</key>
    <string>AIzaSyD9876543210zyxwvutsrqponmlkjihgfedcba</string>
    
</dict>
</plist>
```

---

## Step 6: Verify Your Setup

### 6.1 Check Android Config
```bash
grep -r "com.google.android.geo.API_KEY" android/
```
Should show your key is present.

### 6.2 Check iOS Config
```bash
grep -r "com.google.ios.maps.API_KEY" ios/
```
Should show your key is present.

### 6.3 Test the App
```bash
flutter clean
flutter pub get
flutter run
```

---

## Troubleshooting

### Maps Not Showing on Android
1. Check that SHA-1 fingerprint is correctly added to Google Cloud
2. Verify API key is in correct location in AndroidManifest.xml
3. Ensure Maps SDK for Android is ENABLED in Google Cloud
4. Try: `flutter clean && flutter run`

### Maps Not Showing on iOS
1. Check Bundle ID matches exactly in Google Cloud
2. Verify API key is in Info.plist (not AndroidManifest.xml)
3. Ensure Maps SDK for iOS is ENABLED in Google Cloud
4. Try: `flutter clean && flutter run`

### "API key restrictions" Error
- Go to Google Cloud Console → Credentials
- Click your key
- Scroll to "API restrictions"
- Select **Maps SDK for Android** and **Maps SDK for iOS**
- Click **Save**

### "Invalid API Key" Error
- Check you didn't add extra spaces or quotes around key
- Verify key is the correct one (Android vs iOS)
- Ensure API is ENABLED in Google Cloud Console

---

## Summary Checklist

✅ Create Google Cloud Project  
✅ Enable Maps SDK for Android  
✅ Enable Maps SDK for iOS  
✅ Create Android API Key  
✅ Create iOS API Key  
✅ Get Android SHA-1 (from `gradlew signingReport`)  
✅ Get iOS Bundle ID (from Info.plist or Xcode)  
✅ Restrict Android Key with SHA-1  
✅ Restrict iOS Key with Bundle ID  
✅ Add Android key to `AndroidManifest.xml`  
✅ Add iOS key to `ios/Runner/Info.plist`  
✅ Run `flutter clean && flutter run`  
✅ Test maps on device  

---

## Quick Reference

**Where to add Android key:**
```
android/app/src/main/AndroidManifest.xml
(inside <application> tag, as <meta-data>)
```

**Where to add iOS key:**
```
ios/Runner/Info.plist
(inside <dict> tag, as <key>com.google.ios.maps.API_KEY</key>)
```

**Google Cloud Console:**
- Project creation: https://console.cloud.google.com/
- Credentials: https://console.cloud.google.com/credentials
- Search for APIs: Use the search bar at top

---

## Your API Keys (Keep Safe!)

Once you generate them, save them here for reference:

**Android API Key:**
```
[PASTE YOUR ANDROID KEY HERE]
```

**iOS API Key:**
```
[PASTE YOUR IOS KEY HERE]
```

⚠️ **NEVER commit API keys to version control!**  
Add to `.gitignore` if storing locally.
