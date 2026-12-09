# Árvore do projeto

Arquivos versionados, incluindo a configuração nativa e o código Drift gerado.

```text
ciclo_viva/
├── android/
│   ├── app/
│   │   ├── src/
│   │   │   ├── debug/
│   │   │   │   └── AndroidManifest.xml
│   │   │   ├── main/
│   │   │   │   ├── kotlin/
│   │   │   │   │   └── com/
│   │   │   │   │       └── marian4cost/
│   │   │   │   │           └── ciclo_viva/
│   │   │   │   │               └── MainActivity.kt
│   │   │   │   ├── res/
│   │   │   │   │   ├── drawable/
│   │   │   │   │   │   └── launch_background.xml
│   │   │   │   │   ├── drawable-v21/
│   │   │   │   │   │   └── launch_background.xml
│   │   │   │   │   ├── mipmap-hdpi/
│   │   │   │   │   │   └── ic_launcher.png
│   │   │   │   │   ├── mipmap-mdpi/
│   │   │   │   │   │   └── ic_launcher.png
│   │   │   │   │   ├── mipmap-xhdpi/
│   │   │   │   │   │   └── ic_launcher.png
│   │   │   │   │   ├── mipmap-xxhdpi/
│   │   │   │   │   │   └── ic_launcher.png
│   │   │   │   │   ├── mipmap-xxxhdpi/
│   │   │   │   │   │   └── ic_launcher.png
│   │   │   │   │   ├── values/
│   │   │   │   │   │   └── styles.xml
│   │   │   │   │   └── values-night/
│   │   │   │   │       └── styles.xml
│   │   │   │   └── AndroidManifest.xml
│   │   │   └── profile/
│   │   │       └── AndroidManifest.xml
│   │   └── build.gradle.kts
│   ├── gradle/
│   │   └── wrapper/
│   │       └── gradle-wrapper.properties
│   ├── .gitignore
│   ├── build.gradle.kts
│   ├── gradle.properties
│   └── settings.gradle.kts
├── assets/
│   └── fonts/
│       ├── OFL-Outfit.txt
│       └── Outfit.ttf
├── integration_test/
│   └── lume_flow_test.dart
├── ios/
│   ├── Flutter/
│   │   ├── AppFrameworkInfo.plist
│   │   ├── Debug.xcconfig
│   │   └── Release.xcconfig
│   ├── Runner/
│   │   ├── Assets.xcassets/
│   │   │   ├── AppIcon.appiconset/
│   │   │   │   ├── Contents.json
│   │   │   │   ├── Icon-App-1024x1024@1x.png
│   │   │   │   ├── Icon-App-20x20@1x.png
│   │   │   │   ├── Icon-App-20x20@2x.png
│   │   │   │   ├── Icon-App-20x20@3x.png
│   │   │   │   ├── Icon-App-29x29@1x.png
│   │   │   │   ├── Icon-App-29x29@2x.png
│   │   │   │   ├── Icon-App-29x29@3x.png
│   │   │   │   ├── Icon-App-40x40@1x.png
│   │   │   │   ├── Icon-App-40x40@2x.png
│   │   │   │   ├── Icon-App-40x40@3x.png
│   │   │   │   ├── Icon-App-60x60@2x.png
│   │   │   │   ├── Icon-App-60x60@3x.png
│   │   │   │   ├── Icon-App-76x76@1x.png
│   │   │   │   ├── Icon-App-76x76@2x.png
│   │   │   │   └── Icon-App-83.5x83.5@2x.png
│   │   │   └── LaunchImage.imageset/
│   │   │       ├── Contents.json
│   │   │       ├── LaunchImage.png
│   │   │       ├── LaunchImage@2x.png
│   │   │       ├── LaunchImage@3x.png
│   │   │       └── README.md
│   │   ├── Base.lproj/
│   │   │   ├── LaunchScreen.storyboard
│   │   │   └── Main.storyboard
│   │   ├── AppDelegate.swift
│   │   ├── Info.plist
│   │   ├── Runner-Bridging-Header.h
│   │   └── SceneDelegate.swift
│   ├── Runner.xcodeproj/
│   │   ├── project.xcworkspace/
│   │   │   ├── xcshareddata/
│   │   │   │   ├── IDEWorkspaceChecks.plist
│   │   │   │   └── WorkspaceSettings.xcsettings
│   │   │   └── contents.xcworkspacedata
│   │   ├── xcshareddata/
│   │   │   └── xcschemes/
│   │   │       └── Runner.xcscheme
│   │   └── project.pbxproj
│   ├── Runner.xcworkspace/
│   │   ├── xcshareddata/
│   │   │   ├── IDEWorkspaceChecks.plist
│   │   │   └── WorkspaceSettings.xcsettings
│   │   └── contents.xcworkspacedata
│   ├── RunnerTests/
│   │   └── RunnerTests.swift
│   └── .gitignore
├── lib/
│   ├── core/
│   │   ├── theme/
│   │   │   └── app_theme.dart
│   │   └── date_utils.dart
│   ├── data/
│   │   ├── local/
│   │   │   ├── app_database.dart
│   │   │   └── app_database.g.dart
│   │   └── repositories/
│   │       └── local_cycle_repository.dart
│   ├── domain/
│   │   ├── entities/
│   │   │   ├── cycle_entity.dart
│   │   │   ├── cycle_intelligence.dart
│   │   │   ├── daily_log_catalog.dart
│   │   │   ├── daily_log_entity.dart
│   │   │   └── hourly_fertility_point.dart
│   │   └── services/
│   │       ├── cycle_intelligence_engine.dart
│   │       └── cycle_prediction_engine.dart
│   ├── presentation/
│   │   ├── providers/
│   │   │   ├── cycle_providers.dart
│   │   │   └── cycle_view.dart
│   │   ├── screens/
│   │   │   ├── analytics_screen.dart
│   │   │   ├── calendar_screen.dart
│   │   │   ├── daily_log_screen.dart
│   │   │   ├── home_screen.dart
│   │   │   ├── hormone_planning_screen.dart
│   │   │   ├── onboarding_screen.dart
│   │   │   └── settings_screen.dart
│   │   └── widgets/
│   │       ├── fertility_trend.dart
│   │       └── phase_colors.dart
│   └── main.dart
├── test/
│   ├── calendar_year_test.dart
│   ├── cycle_intelligence_engine_test.dart
│   ├── cycle_prediction_engine_test.dart
│   ├── daily_log_extended_test.dart
│   ├── local_repository_test.dart
│   ├── qa_calendar_test.dart
│   ├── qa_daily_log_screen_test.dart
│   ├── qa_storage_test.dart
│   └── ui_layout_test.dart
├── .gitignore
├── .metadata
├── analysis_options.yaml
├── ARVORE.md
├── pubspec.lock
├── pubspec.yaml
├── README.md
└── REFERENCIAS_VISUAIS.md
```
