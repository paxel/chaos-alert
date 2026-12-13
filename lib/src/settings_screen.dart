import 'package:chaos_core/chaos_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'controller.dart';
import 'sounds_screen.dart';

String durationText(AppLocalizations t, Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  return h == 0 ? t.durationM(m) : t.durationHm(h, m);
}

/// Every setting that is not an alarm or a vacation.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final Controller controller;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsTitle)),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final s = controller.settings;
          void save(Settings next) => controller.saveSettings(next);
          Widget duration(
            String key,
            String title,
            Duration value,
            Duration step,
            Duration min,
            Duration max,
            Settings Function(Duration) apply,
          ) => _Stepper(
            keyName: key,
            title: title,
            value: durationText(t, value),
            onLess: value - step >= min
                ? () => save(apply(value - step))
                : null,
            onMore: value + step <= max
                ? () => save(apply(value + step))
                : null,
          );
          Widget volume(
            String key,
            String title,
            double value,
            double min,
            double max,
            Settings Function(double) apply,
          ) {
            final percent = (value * 100).round();
            return _Stepper(
              keyName: key,
              title: title,
              value: t.percent(percent),
              onLess: percent - 5 >= (min * 100).round()
                  ? () => save(apply((percent - 5) / 100))
                  : null,
              onMore: percent + 5 <= (max * 100).round()
                  ? () => save(apply((percent + 5) / 100))
                  : null,
            );
          }

          return ListView(
            children: [
              ListTile(
                key: const ValueKey('sounds'),
                leading: Icon(
                  s.allSoundsOff ? Icons.warning_amber : Icons.music_note,
                ),
                title: Text(t.settingsSounds),
                subtitle: Text(
                  s.allSoundsOff ? t.soundsAllOff : t.settingsSoundsHint,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SoundsScreen(controller: controller),
                  ),
                ),
              ),
              duration(
                'sleep',
                t.settingsSleepLength,
                s.sleepLength,
                const Duration(minutes: 15),
                const Duration(hours: 4),
                const Duration(hours: 12),
                (d) => s.copyWith(sleepLength: d),
              ),
              duration(
                'nagSnooze',
                t.settingsNagSnooze,
                s.nagSnooze,
                const Duration(minutes: 5),
                const Duration(minutes: 5),
                const Duration(minutes: 60),
                (d) => s.copyWith(nagSnooze: d),
              ),
              duration(
                'alarmSnooze',
                t.settingsAlarmSnooze,
                s.alarmSnooze,
                const Duration(minutes: 1),
                const Duration(minutes: 1),
                const Duration(minutes: 30),
                (d) => s.copyWith(alarmSnooze: d),
              ),
              duration(
                'timeout',
                t.settingsAlarmTimeout,
                s.alarmTimeout,
                const Duration(minutes: 1),
                const Duration(minutes: 1),
                const Duration(minutes: 60),
                (d) => s.copyWith(alarmTimeout: d),
              ),
              volume(
                'low',
                t.settingsLowVolume,
                s.lowVolume,
                0.05,
                s.mediumVolume,
                (v) => s.copyWith(lowVolume: v),
              ),
              volume(
                'medium',
                t.settingsMediumVolume,
                s.mediumVolume,
                s.lowVolume,
                1,
                (v) => s.copyWith(mediumVolume: v),
              ),
              SwitchListTile(
                title: Text(t.settingsChime),
                subtitle: Text(t.settingsChimeHint),
                value: s.chime,
                onChanged: (on) => save(s.copyWith(chime: on)),
              ),
              ListTile(title: Text(t.settingsWords)),
              for (final (list, title, hint) in [
                (
                  WordList.simple,
                  t.settingsWordsSimple,
                  t.settingsWordsSimpleHint,
                ),
                (
                  WordList.lessCommon,
                  t.settingsWordsLessCommon,
                  t.settingsWordsLessCommonHint,
                ),
                (
                  WordList.germanSimple,
                  t.settingsWordsGermanSimple,
                  t.settingsWordsGermanSimpleHint,
                ),
                (
                  WordList.germanHard,
                  t.settingsWordsGermanHard,
                  t.settingsWordsGermanHardHint,
                ),
                (
                  WordList.latin,
                  t.settingsWordsLatin,
                  t.settingsWordsLatinHint,
                ),
                (
                  WordList.french,
                  t.settingsWordsFrench,
                  t.settingsWordsFrenchHint,
                ),
              ])
                CheckboxListTile(
                  value: s.words.contains(list),
                  title: Text(title),
                  subtitle: Text(hint),
                  // The last selected list stays: a night needs a word.
                  onChanged: s.words.length == 1 && s.words.contains(list)
                      ? null
                      : (on) => save(
                          s.copyWith(
                            words: on!
                                ? {...s.words, list}
                                : ({...s.words}..remove(list)),
                          ),
                        ),
                ),
              ListTile(title: Text(t.settingsQuiz)),
              RadioGroup<QuizForm>(
                groupValue: s.quiz,
                onChanged: (quiz) => save(s.copyWith(quiz: quiz)),
                child: Column(
                  children: [
                    for (final (quiz, title, hint) in [
                      (
                        QuizForm.word,
                        t.settingsQuizWord,
                        t.settingsQuizWordHint,
                      ),
                      (
                        QuizForm.letters,
                        t.settingsQuizLetters,
                        t.settingsQuizLettersHint,
                      ),
                      (
                        QuizForm.brokenTeeth,
                        t.settingsQuizBrokenTeeth,
                        t.settingsQuizBrokenTeethHint,
                      ),
                      (
                        QuizForm.typing,
                        t.settingsQuizTyping,
                        t.settingsQuizTypingHint,
                      ),
                    ])
                      RadioListTile<QuizForm>(
                        value: quiz,
                        title: Text(title),
                        subtitle: Text(hint),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A setting changed in steps with − and +.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.keyName,
    required this.title,
    required this.value,
    required this.onLess,
    required this.onMore,
  });

  final String keyName;
  final String title;
  final String value;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return ListTile(
      title: Text(title),
      subtitle: Text(value, key: ValueKey('$keyName-value')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: ValueKey('$keyName-less'),
            tooltip: t.less,
            icon: const Icon(Icons.remove),
            onPressed: onLess,
          ),
          IconButton(
            key: ValueKey('$keyName-more'),
            tooltip: t.more,
            icon: const Icon(Icons.add),
            onPressed: onMore,
          ),
        ],
      ),
    );
  }
}
