import 'dart:typed_data';

import '../../../communities/domain/repositories/community_repository.dart';

enum FeedSection {
  recommended('Para ti'),
  friends('Amigos'),
  saved('Guardados');

  const FeedSection(this.label);
  final String label;
}

enum Audience {
  institution('Toda la EPN'),
  friends('Solo amigos'),
  self('Solo yo'),
  community('Comunidad');

  const Audience(this.label);
  final String label;
}

class FeedPost {
  const FeedPost({
    required this.id,
    required this.authorId,
    required this.author,
    required this.body,
    required this.publishedAt,
    this.eventId,
    this.photoPath,
    this.event,
    this.listing,
    this.snapshot,
    this.audience = Audience.institution,
    this.tags = const [],
  });
  final String id;
  final String authorId;
  final String author;
  final String body;
  final DateTime publishedAt;
  final String? snapshot;
  final Audience audience;
  final List<String> tags;
  final String? eventId;
  final CommunityEvent? event;
  final ListingSummary? listing;
  final String? photoPath;
}

typedef CommunityChoice = ({String id, String name});

class PostPhoto {
  PostPhoto._(this.bytes, this.extension);
  final Uint8List bytes;
  final String extension;
  String get mime => extension == 'jpg' ? 'image/jpeg' : 'image/$extension';

  factory PostPhoto(Uint8List bytes) {
    if (bytes.length > 5242880 || bytes.length < 12) {
      throw const FormatException();
    }
    bool starts(List<int> signature, [int offset = 0]) {
      for (var i = 0; i < signature.length; i++) {
        if (signature[i] != bytes[i + offset]) return false;
      }
      return true;
    }

    final ext = starts([255, 216, 255])
        ? 'jpg'
        : starts([137, 80, 78, 71, 13, 10, 26, 10])
        ? 'png'
        : starts('RIFF'.codeUnits) && starts('WEBP'.codeUnits, 8)
        ? 'webp'
        : null;
    if (ext == null) throw const FormatException();
    return PostPhoto._(Uint8List.fromList(bytes).asUnmodifiableView(), ext);
  }
}

class PollDraft {
  PollDraft(List<String> options, this.hours, {String? question})
    : question = question?.trim(),
      options = List.unmodifiable(options.map((s) => s.trim()));
  final List<String> options;
  final int hours;
  final String? question;
  String? get error {
    if (question != null &&
        (question!.isEmpty || question!.runes.length > 300)) {
      return 'Escribe una pregunta de hasta 300 caracteres.';
    }
    if (![24, 72, 168].contains(hours) ||
        options.length < 2 ||
        options.length > 6 ||
        options.any((s) => s.isEmpty || s.runes.length > 100) ||
        options.map((s) => s.toLowerCase()).toSet().length != options.length) {
      return 'Añade de 2 a 6 opciones diferentes, de hasta 100 caracteres.';
    }
    return null;
  }
}

typedef PollOption = ({String id, String label, int votes});

class PostPoll {
  const PostPoll({
    required this.question,
    required this.options,
    required this.closed,
    this.mine,
    this.closesAt,
  });
  final String question;
  final List<PollOption> options;
  final bool closed;
  final String? mine;
  final DateTime? closesAt;
  int get total => options.fold(0, (sum, option) => sum + option.votes);
  bool get isClosed =>
      closed || (closesAt != null && !closesAt!.isAfter(DateTime.now()));
  bool get canVote => !isClosed && mine == null;
}

class Draft {
  Draft(
    this.body,
    this.audience,
    Set<String> tags, {
    this.communityId,
    this.photo,
    this.poll,
    this.listingId,
  }) : tags = Set.unmodifiable(tags);
  final String body;
  final Audience audience;
  final String? communityId;
  final PostPhoto? photo;
  final PollDraft? poll;
  final String? listingId;
  final Set<String> tags;

  String? get error {
    if (poll != null && (poll!.question ?? body).trim().isEmpty) {
      return 'Escribe la pregunta de la encuesta.';
    }
    if (poll?.error case final message?) return message;
    if ((body.trim().isEmpty &&
            photo == null &&
            listingId == null &&
            poll == null) ||
        body.trim().runes.length > 5000) {
      return 'Escribe entre 1 y 5000 caracteres.';
    }
    if (audience == Audience.community && communityId == null) {
      return 'Selecciona una comunidad.';
    }
    return null;
  }
}

enum Reaction {
  like('Me gusta', '👍'),
  love('Me encanta', '❤️'),
  funny('Me divierte', '😂'),
  wow('Me sorprende', '😮'),
  sad('Me entristece', '😢'),
  angry('Me enfada', '😡'),
  celebrate('Celebro', '🎉'),
  support('Apoyo', '🤝');

  const Reaction(this.label, this.emoji);
  final String label;
  final String emoji;
}

enum PostAction { save, reaction, comment, vote }

typedef Comment = ({String author, String text, DateTime createdAt});

class Activity {
  const Activity({
    this.comments = 0,
    this.reactions = 0,
    this.reactionCounts = const {},
    this.mine,
    this.saved = false,
    this.poll,
  });
  final int comments, reactions;
  final Map<Reaction, int> reactionCounts;
  final Reaction? mine;
  final bool saved;
  final PostPoll? poll;
}

abstract interface class FeedRepository {
  Future<Activity> activity(String id);
  Future<List<Comment>> comments(String id, int limit);
  Future<void> interact(String id, PostAction action, String value);
  Future<void> editPost(String id, String body);
  Future<PostPhoto?> choosePhoto();
  Future<List<CommunityChoice>> memberships();
  Future<List<ListingSummary>> shareableListings();
  Future<String> publish(Draft draft);
  Future<List<FeedPost>> rankedFeed({
    int limit = 20,
    int offset = 0,
    String? snapshot,
    FeedSection section = FeedSection.recommended,
  });
  Future<FeedPost?> findPost(String id);
  Future<Uri> privatePhoto(String path);
}
