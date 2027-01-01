#!/bin/bash
# Build UR Updater without Gradle. Run from the project folder: bash build.sh
# Signs with ~/ur_rom.jks (alias ur) - apksigner asks for the keystore password.
set -e
SDK=~/Android/Sdk; BT=$SDK/build-tools/36.0.0; JAR=$SDK/platforms/android-34/android.jar
cd "$(dirname "$0")"; O=build; rm -rf $O; mkdir -p $O/res $O/classes $O/dex
M=app/src/main
sed 's|<manifest |<manifest package="com.ultimaterom.updater" |' $M/AndroidManifest.xml > $O/AndroidManifest.xml
$BT/aapt2 compile --dir $M/res -o $O/res/res.zip
$BT/aapt2 link -o $O/base.apk -I $JAR --manifest $O/AndroidManifest.xml $O/res/res.zip \
  --min-sdk-version 30 --target-sdk-version 34 --version-code 10 --version-name 1.4.4
javac -nowarn -source 11 -target 11 -cp $JAR -d $O/classes $(find $M/java -name '*.java') 2>&1 | grep -v "bootstrap class path" || true
ls $O/classes/com/ultimaterom/updater/MainActivity.class >/dev/null
$BT/d8 --lib $JAR --min-api 30 --output $O/dex $(find $O/classes -name '*.class')
cp $O/base.apk $O/unsigned.apk && (cd $O/dex && zip -q ../unsigned.apk classes.dex)
$BT/zipalign -f 4 $O/unsigned.apk $O/aligned.apk
$BT/apksigner sign --ks ~/ur_rom.jks --ks-key-alias ur --out URUpdater.apk $O/aligned.apk
$BT/apksigner verify URUpdater.apk && ls -l URUpdater.apk
