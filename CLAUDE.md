# Braketly — eSports Management App (Graduation Project)

## Identity & Repo Context
- App / brand name: **Braketly** (exact spelling — without a "c").
- Root widget class name: `BraketlyApp`.
- GitHub repo: `TAKAlyabani/braketly` (monorepo-ready: keep Flutter code at the current root for Phase 1; ASP.NET Core Web API will be added in Phase 2).
- Always check `pubspec.yaml` for the actual Dart package `name:` before writing package imports.

## Goal & Phases
- **Phase 1 (Days 1–3):** Clickable Flutter frontend prototype backed by persistent local mock data (`shared_preferences`).
- **Phase 2 (1 Month):** Swap mock repositories for an ASP.NET Core Web API + EF Core backend with Riot (League of Legends) and Valve (Steam Web API + OpenDota for Dota 2) proxy services and DB caching.

## Strict Stack & Package Rules
- Flutter + Material 3 (dark eSports theme).
- Expected packages in `pubspec.yaml`: `shared_preferences`, `uuid`, `qr_flutter`, `mobile_scanner`. Do NOT install extra packages unless explicitly asked.
- Do NOT add Riverpod, BLoC, Provider, GetX, Freezed, or Hive/Isar during the 3-day prototype.
- Do NOT use `qr_code_scanner` (maintenance mode). Use `mobile_scanner` (`DetectionSpeed.noDuplicates`) and `qr_flutter` (`QrImageView` on a white padded container) on Day 3.
- `mobile_scanner` v7 breaking API: `errorBuilder` is `(context, error)` and `placeholderBuilder` is `(context)` — no extra `Widget` argument. The `MobileScannerErrorBuilder` typedef was removed in v7; don't reference it.
- Pass `AppRepositories` down the widget tree using a lightweight `InheritedWidget` (`RepositoriesScope`) so swapping mock → API later happens in ONE place (`lib/main.dart` / `lib/app.dart`).
- UI files under `lib/features/` must NEVER import `shared_preferences`, `uuid`, or anything in `lib/repositories/mock/`.
- Never call Riot or Steam APIs from Flutter, and never hardcode or commit API keys in this repo (keys live strictly in ASP.NET Core `user-secrets`/env vars in Phase 2).

## Prototype Demo Accounts (for Day 1B / 1C consistency)
- Player: `player@braketly.local` / `Player123!` (`displayName`: `"Zaid_LoL"`, `role`: `player`, `age`: `21`, `country`: `"Jordan"`)
- Organizer: `organizer@braketly.local` / `Org123!` (`displayName`: `"CampusTO"`, `role`: `organizer`, `age`: `24`, `country`: `"Jordan"`)

## JSON Contract Alignment (ASP.NET Core System.Text.Json)
- All `toJson()` / `fromJson()` keys MUST be exact camelCase:
  `token`, `userId`, `displayName`, `email`, `role`, `age`, `country`, `id`, `provider`, `providerAccountId`, `inGameTag`, `avatarUrl`, `rankLabel`, `wins`, `losses`, `isVacBanned`, `lastSyncedAt`, `title`, `game`, `format`, `venue`, `startDate`, `maxPlayers`, `registeredCount`, `organizerId`, `tournamentId`, `tournamentTitle`, `qrToken`, `status`, `registeredAt`, `checkedInAt`, `success`, `message`, `playerDisplayName`.
- Serialize enums using `.name` and parse defensively with a case-insensitive fallback helper.
- Serialize `DateTime` using `.toIso8601String()` and parse via `DateTime.parse(...)`.
- `Tournament.game` is a `String` holding a `GameProvider.name` (`riotLol` / `steamDota2`).

## Day 2 Interface Additions (keep these signatures in sync)
- `enum TournamentFormat { singleElimination, doubleElimination, roundRobin, swiss }` with a `.label` extension ("Single Elimination", "Double Elimination", "Round Robin", "Swiss"). Display-only: NO bracket generation, match trees, standings, or team registration.
- `Tournament.format` (default `singleElimination`); `fromJson` falls back to `singleElimination` when `format` is missing/null/unknown. `Tournament.copyWith` covers all fields.
- `PlayerCardRepository` adds `Future<List<PlayerCard>> searchPlayers({required GameProvider provider, String query = ''})` (empty query → all cards for that provider) and `Future<void> unlinkCard()`.
- `TournamentRepository.createTournament` takes `TournamentFormat format = TournamentFormat.singleElimination`, and the repository adds `updateTournament({required String tournamentId, required String title, required GameProvider game, TournamentFormat format, required String venue, required DateTime startDate, required int maxPlayers})` and `Future<void> deleteTournament(String tournamentId)`.
- Organizer edit/delete is allowed when `tournament.organizerId == session.userId` or `'seed-organizer'`.
- Date display uses the plain-Dart helpers in `lib/core/utils/date_formatter.dart` (`formatDateTime`, `formatRelativeSync`). Do NOT add `intl`.
- Mock storage keys: `braketly_mock_users_v1`, `braketly_mock_session_v1`, `braketly_mock_player_cards_v1`, `braketly_mock_tournaments_v1`, `braketly_mock_registrations_v1`.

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
      mock_seed_data.dart            # Day 2
      mock_auth_repository.dart      # Day 1B
      mock_player_card_repository.dart
      mock_tournament_repository.dart
    api/                             # Phase 2 (ASP.NET Core)
  features/
    auth/
      login_screen.dart              # Day 1C
      signup_screen.dart             # Day 1C
    home/
      main_shell.dart                # Day 1D
    profile/
      profile_screen.dart            # Day 1C
    tournaments/                     # Day 2–3
    player_card/                     # Day 2
    scanner/                         # Day 3

## Verification & Safety Rules
- After EVERY task, run `flutter analyze` and fix every error or warning you introduced before reporting completion.
- Use `if (!mounted) return;` after every `await` inside a `StatefulWidget` before calling `setState` or touching `BuildContext`.
- Only build the exact files requested in the current task prompt—do NOT scaffold future days early.