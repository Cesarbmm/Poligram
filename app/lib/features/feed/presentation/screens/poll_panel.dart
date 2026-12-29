import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../app/theme/poligram_theme.dart';
import '../../domain/repositories/feed_repository.dart';

class PollPanel extends StatelessWidget {
  const PollPanel({
    required this.poll,
    required this.busy,
    required this.onVote,
    this.showQuestion = true,
    super.key,
  });
  final PostPoll poll;
  final bool busy;
  final bool showQuestion;
  final ValueChanged<String> onVote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final date = poll.closesAt;
    final closing = date == null
        ? null
        : tz.TZDateTime.from(date, tz.getLocation('America/Guayaquil'));
    final showResults = !poll.canVote;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: Space.md),
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(FeedStyle.innerRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.poll_outlined, color: c.primary),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text('Encuesta', style: theme.textTheme.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: Space.sm),
          if (showQuestion) ...[
            Text(poll.question, style: theme.textTheme.titleMedium),
            const SizedBox(height: Space.sm),
          ],
          if (poll.isClosed)
            const Text('Encuesta cerrada')
          else if (closing != null)
            Text(
              'Hasta ${MaterialLocalizations.of(context).formatShortDate(closing)} · ${TimeOfDay.fromDateTime(closing).format(context)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: c.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: Space.sm),
          for (final option in poll.options)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.sm),
              child: showResults
                  ? Container(
                      decoration: BoxDecoration(
                        color: poll.mine == option.id
                            ? c.primaryContainer
                            : c.surface,
                        borderRadius: BorderRadius.circular(
                          FeedStyle.innerRadius,
                        ),
                      ),
                      padding: const EdgeInsets.all(Space.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (poll.mine == option.id) ...[
                                Icon(
                                  Icons.check_circle_outline,
                                  color: c.primary,
                                ),
                                const SizedBox(width: Space.sm),
                              ],
                              Expanded(child: Text(option.label)),
                              const SizedBox(width: Space.sm),
                              Text(
                                '${poll.total == 0 ? 0 : (option.votes * 100 / poll.total).round()}%',
                                style: theme.textTheme.labelLarge,
                              ),
                            ],
                          ),
                          const SizedBox(height: Space.sm),
                          LinearProgressIndicator(
                            borderRadius: BorderRadius.circular(8),
                            minHeight: 7,
                            value: poll.total == 0
                                ? 0
                                : option.votes / poll.total,
                            semanticsLabel: option.label,
                            semanticsValue:
                                '${poll.total == 0 ? 0 : (option.votes * 100 / poll.total).round()}',
                          ),
                        ],
                      ),
                    )
                  : SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: c.surface,
                          foregroundColor: c.onSurface,
                          side: BorderSide(color: c.outlineVariant),
                        ),
                        onPressed: busy ? null : () => onVote(option.id),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: Space.sm,
                          ),
                          child: Text(
                            option.label,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
            ),
          Text(
            '${poll.total} ${poll.total == 1 ? "voto" : "votos"}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: c.onSurfaceVariant,
            ),
          ),
          if (poll.mine != null) const Text('Tu voto está registrado.'),
        ],
      ),
    );
  }
}
