# _3q_workflow

A new Flutter project.

## Requirements

Flutter 3.50 stable (Dart 3.14) is the Android build baseline.
Use JDK 17, Android SDK 36, and NDK 28.2.13676358.

The Android build pins Gradle 9.5.0 and Android Gradle Plugin 9.3.1.
The application uses AGP's built-in Kotlin with a JVM 17 target.
`android.newDsl=false` is retained for the existing Firebase plugins;
`android.builtInKotlin=true` enables the Kotlin migration.

## Run on Android

```sh
flutter pub get
flutter run -d emulator-5554
```

Use `flutter devices` to find the device ID on another machine.
VS Code Java auto-import of Gradle projects is disabled in
`.vscode/settings.json` to avoid a second Java extension build competing
with Flutter. Run Android builds through Flutter or Android Studio.
If a previous build leaves a busy daemon, stop that build first, then run
`cd android && ./gradlew --stop` before retrying.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
# 3q_workflow

## Working time and project stages

Task timers use server timestamps and Sri Lanka time (UTC+05:30).
Monday–Friday: 08:00–17:00, excluding 10:00–10:15, 12:30–13:15,
and 15:00–15:15 (7h 45m per day). Saturday: 08:00–13:00, excluding
10:00–10:15 (4h 45m). Sunday is off. Public holidays are not configured.

Start Task starts a persisted session; Pause/Resume preserves earlier sessions.
Starting a different task pauses the previous timer for that employee atomically.
Completing a task stops its timer. Closing the app does not pause the timer;
out-of-hours and scheduled breaks never contribute to the total. Live counters
use the device clock until the closing server timestamp is received.
Old tasks without recorded sessions display “Not tracked”; historical time is
not estimated. Task details and daily/team progress show tracked working time.

Projects are Not Started until their first task starts, Ongoing while work has
begun, and Finished only when every task is completed. Reopening a task returns
the project to Ongoing. Paused tasks remain Ongoing.

The `taskTimers` and `taskTimeEntries` collections require the matching
`firestore.rules` changes before timer controls are used against Firebase.
To publish the reviewed rules: `firebase deploy --only firestore:rules --project workflow-511dc`.
The rules enforce server timestamps, immutable recorded sessions, department
access, and one active timer per employee. No existing records need migrating.

## Automatic daily activity

Today’s Work lists recorded task activity and other unfinished tasks assigned
to the signed-in employee. Start/Pause/Resume/Complete operate on the project
task itself; there is no separate checklist, Add work, or Submit Day step.
Starting another assigned task pauses the previous timer. Department heads
use the same controls for their own assignments.

Team progress shows departments first for the owner, then the head and members
with their tasks and working time for the selected Sri Lanka calendar date.
Department accounts see their own department. Activity includes sessions that
overlap that date, even if they occurred outside working hours and contributed
zero working minutes. Sessions spanning dates contribute time separately to
each date. Completion counts use the task's recorded completion date; they
reflect current task records, so reopening/reassigning/removing a task can
change historical completion counts. Recorded timer sessions are retained.

The retired manual checklist/report flow and its `dailyWork` data are removed.
Firestore rules deny access to that retired collection, preventing old clients
from recreating checklist data. Current task and timer records remain in use.
