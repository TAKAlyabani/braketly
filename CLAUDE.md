# eSports Management App — Graduation Project (Flutter Prototype)

## Goal & Phase
- Phase 1 (Days 1–3): Fully clickable Flutter prototype backed by persistent local mock data (`shared_preferences`).
- Phase 2 (1 Month): Swap mock repositories for ASP.NET Core Web API + EF Core + Riot (LoL) & Steam/OpenDota proxy endpoints.

## Strict Stack & Package Rules
- Flutter + Material 3 (dark eSports theme).
- Installed packages: `shared_preferences`, `uuid`, `qr_flutter`, `mobile_scanner`.
- Do NOT add Riverpod, BLoC, Provider, GetX, Freezed, or Hive/Isar during the 3-day prototype.
- Do NOT use `qr_code_scanner` (maintenance mode). Use `mobile_scanner` on Day 3.
- Pass `AppRepositories` down the widget tree using a lightweight `InheritedWidget` (`RepositoriesScope`) so swapping mock → API later happens in ONE place (`lib/app.dart` / `lib/main.dart`).
- UI files under `lib/features/` must NEVER import `shared_preferences`, `uuid`, or anything in `lib/repositories/mock/`.
- Never call Riot or Steam APIs from Flutter (API keys belong strictly on ASP.NET Core).

## JSON Contract Alignment (ASP.NET Core System.Text.Json)
- All `toJson()` / `fromJson()` keys MUST be exact camelCase (`userId`, `displayName`, `providerAccountId`, `inGameTag`, `rankLabel`, `isVacBanned`, `lastSyncedAt`, `maxPlayers`, `registeredCount`, `organizerId`, `tournamentId`, `tournamentTitle`, `qrToken`, `registeredAt`, `checkedInAt`).
- Serialize enums by `.name` and parse defensively using case-insensitive fallback helper.
- Serialize `DateTime` using `.toIso8601String()` and parse via `DateTime.parse(...)`.

## Folder Structure
lib/
  main.dart
  app.dart
  core/
    config/app_config.dart
    errors/app_exception.dart
    theme/app_theme.dart
    widgets/loading_button.dart
    widgets/status_badge.dart
    widgets/repositories_scope.dart
  models/
    enums.dart
    auth_session.dart
    player_card.dart
    tournament.dart
    registration.dart
    check_in_result.dart
  repositories/
    auth_repository.dart
    player_card_repository.dart
    tournament_repository.dart
    app_repositories.dart
    mock/
      mock_auth_repository.dart
      mock_player_card_repository.dart
      mock_tournament_repository.dart
  features/
    auth/
      login_screen.dart
      signup_screen.dart
    home/
      main_shell.dart
    profile/
      profile_screen.dart

## Verification Rule
- After EVERY task, run `flutter analyze` and fix every error or warning you introduced before reporting completion.
- Use `if (!mounted) return;` after every `await` inside a `StatefulWidget` before calling `setState` or touching `BuildContext`.