import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/loading_button.dart';
import '../../core/widgets/repositories_scope.dart';
import '../../models/enums.dart';
import '../../models/tournament.dart';
import '../auth/login_screen.dart' show AuthErrorBanner;

/// Create (existingTournament == null) or edit a tournament.
/// Pops with `true` after a successful save.
class TournamentFormScreen extends StatefulWidget {
  const TournamentFormScreen({super.key, this.existingTournament});

  final Tournament? existingTournament;

  @override
  State<TournamentFormScreen> createState() => _TournamentFormScreenState();
}

class _TournamentFormScreenState extends State<TournamentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _venueController;
  late final TextEditingController _maxPlayersController;

  late GameProvider _game;
  late TournamentFormat _format;
  late DateTime _startDate;
  bool _isSaving = false;
  String? _errorMessage;

  bool get _isEdit => widget.existingTournament != null;

  @override
  void initState() {
    super.initState();
    final t = widget.existingTournament;
    _titleController = TextEditingController(text: t?.title ?? '');
    _venueController = TextEditingController(text: t?.venue ?? '');
    _maxPlayersController =
        TextEditingController(text: (t?.maxPlayers ?? 16).toString());
    _game = (t?.game).toEnumOr(GameProvider.values, GameProvider.riotLol);
    _format = t?.format ?? TournamentFormat.singleElimination;
    if (t != null) {
      _startDate = t.startDate;
    } else {
      final now = DateTime.now();
      _startDate = DateTime(now.year, now.month, now.day + 3, 18);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _venueController.dispose();
    _maxPlayersController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = _startDate.isBefore(today) ? _startDate : today;

    final date = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: firstDate,
      lastDate: today.add(const Duration(days: 730)),
    );
    if (!mounted || date == null) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startDate),
    );
    if (!mounted || time == null) return;

    setState(() {
      _startDate =
          DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final repo = RepositoriesScope.of(context).tournaments;
    final title = _titleController.text.trim();
    final venue = _venueController.text.trim();
    final maxPlayers = int.parse(_maxPlayersController.text.trim());
    try {
      final existing = widget.existingTournament;
      if (existing == null) {
        await repo.createTournament(
          title: title,
          game: _game,
          format: _format,
          venue: venue,
          startDate: _startDate,
          maxPlayers: maxPlayers,
        );
      } else {
        await repo.updateTournament(
          tournamentId: existing.id,
          title: title,
          game: _game,
          format: _format,
          venue: venue,
          startDate: _startDate,
          maxPlayers: maxPlayers,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = e is AppException
            ? e.message
            : 'Could not save tournament. Please try again.';
      });
    }
  }

  String? _validateMinLength(String? value, String field) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return '$field is required.';
    if (v.length < 3) return '$field must be at least 3 characters.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final registered = widget.existingTournament?.registeredCount;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Tournament' : 'New Tournament'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errorMessage != null) ...[
                  AuthErrorBanner(message: _errorMessage!),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _titleController,
                  enabled: !_isSaving,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    prefixIcon: Icon(Icons.emoji_events_outlined),
                  ),
                  validator: (v) => _validateMinLength(v, 'Title'),
                ),
                const SizedBox(height: 20),
                Text(
                  'Game',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<GameProvider>(
                  segments: const [
                    ButtonSegment(
                      value: GameProvider.riotLol,
                      label: Text('League of Legends'),
                    ),
                    ButtonSegment(
                      value: GameProvider.steamDota2,
                      label: Text('Dota 2'),
                    ),
                  ],
                  selected: {_game},
                  showSelectedIcon: false,
                  onSelectionChanged: _isSaving
                      ? null
                      : (s) => setState(() => _game = s.first),
                ),
                const SizedBox(height: 20),
                DropdownButtonFormField<TournamentFormat>(
                  initialValue: _format,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Tournament Format',
                    prefixIcon: Icon(Icons.account_tree_outlined),
                  ),
                  items: [
                    for (final f in TournamentFormat.values)
                      DropdownMenuItem(value: f, child: Text(f.label)),
                  ],
                  onChanged: _isSaving
                      ? null
                      : (f) {
                          if (f != null) setState(() => _format = f);
                        },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _venueController,
                  enabled: !_isSaving,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Venue',
                    prefixIcon: Icon(Icons.place_outlined),
                  ),
                  validator: (v) => _validateMinLength(v, 'Venue'),
                ),
                const SizedBox(height: 16),
                InkWell(
                  onTap: _isSaving ? null : _pickDateTime,
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Date & Time',
                      prefixIcon: Icon(Icons.event),
                      suffixIcon: Icon(Icons.edit_calendar_outlined),
                    ),
                    child: Text(formatDateTime(_startDate)),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _maxPlayersController,
                  enabled: !_isSaving,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Max Players',
                    prefixIcon: const Icon(Icons.groups_outlined),
                    helperText: registered == null
                        ? null
                        : 'Currently registered: $registered',
                  ),
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    if (n == null) return 'Enter a whole number.';
                    if (n < 2) return 'Max players must be at least 2.';
                    return null;
                  },
                ),
                const SizedBox(height: 28),
                LoadingButton(
                  label: _isEdit ? 'Save Changes' : 'Create Tournament',
                  isLoading: _isSaving,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
